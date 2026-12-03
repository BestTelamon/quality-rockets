local config = require("shared")
local util = require("util")
local selectors = {}
local tiers_by_recipe = {}
local tiers_by_silo = {}
local tiers_by_quality = {}

for _, tier in ipairs(config.tiers) do
    tiers_by_recipe[tier.recipe] = tier
    tiers_by_silo[tier.silo] = tier
    tiers_by_quality[tier.quality] = tier
end

local function unlocked(force, tier)
    local technology = force.technologies["rocket-silo"]
    return technology and technology.researched
        and (tier.quality == "normal" or force.is_quality_unlocked(tier.quality))
end

local function copy_inventory(source, target)
    if not source or source.is_empty() then
        return
    end
    assert(target, "The silo has no compatible inventory")
    for index = 1, #source do
        local stack = source[index]
        if stack.valid_for_read then
            -- Passing LuaItemStack preserves quality, spoilage and item metadata.
            -- Copy first: the selector remains the rollback copy until commit.
            local inserted = target.insert(stack)
            -- Native insertion refuses crafting-machine trash while no recipe
            -- is selected. Its reserved slots are still writable: copy into an
            -- empty slot so clearing a recipe can preserve its refund items.
            assert(inserted == stack.count, string.format("Could not copy %d/%d %s from inventory %s (%d slots) to %s (%d slots)",
                inserted, stack.count, stack.name, tostring(source.index), #source, tostring(target.index), #target))
        end
    end
end

local function copy_wires(source, target)
    for id, connector in pairs(source.get_wire_connectors(false)) do
        local replacement = target.get_wire_connector(id, true)
        for _, connection in pairs(connector.connections) do
            assert(replacement, "The silo has no compatible wire connector")
            local other = connection.target
            if other.owner == source then
                other = target.get_wire_connector(other.wire_connector_id, true)
            end
            assert(other, "The silo has no compatible wire connector")
            if not replacement.is_connected_to(other, connection.origin) then
                assert(replacement.connect_to(other, false, connection.origin), "Could not reconnect a wire")
            end
        end
    end
end

local function copy_control_behavior(source, target)
    local behavior = source.get_control_behavior()
    if not behavior then
        return
    end
    -- Rocket silos support reading inventory, but have no assembler recipe or
    -- enable/disable circuit modes. Refuse to silently discard those settings.
    assert(not (behavior.circuit_set_recipe or behavior.circuit_enable_disable
        or behavior.connect_to_logistic_network or behavior.circuit_read_ingredients
        or behavior.circuit_read_recipe_finished or behavior.circuit_read_working),
        "Remove assembler-only circuit settings before choosing a rocket quality")
    if behavior.circuit_read_contents then
        target.get_or_create_control_behavior().read_mode =
            defines.control_behavior.rocket_silo.read_mode.logistic_inventory
    end
end

local function copy_entity_state(source, target)
    target.health = source.health
    target.energy = source.energy
    target.destructible = source.destructible
    target.operable = source.operable
    target.minable_flag = source.minable_flag
    target.rotatable = source.rotatable
    target.products_finished = source.products_finished
    if source.last_user then
        target.last_user = source.last_user
    end
end

local function copy_proxy(source, target)
    local proxy = source.item_request_proxy
    if not (proxy and proxy.valid) then
        return
    end
    return assert(source.surface.create_entity({
        name = "item-request-proxy",
        position = source.position,
        force = source.force,
        target = target,
        modules = proxy.insert_plan,
        removal_plan = proxy.removal_plan,
    }), "Could not preserve construction requests")
end

local function viewers_of(entity)
    local viewers = {}
    for _, player in pairs(game.players) do
        if player.opened == entity then
            viewers[#viewers + 1] = player
        end
    end
    return viewers
end


local function status(entity, key)
    entity.custom_status = {diode = defines.entity_status_diode.yellow, label = {"quality-rockets." .. key}}
end

local function selected_tier(entity)
    local recipe, quality = entity.get_recipe()
    if not recipe then return nil, "none" end
    local tier = tiers_by_recipe[recipe.name]
    if recipe.name == config.tiers[1].recipe then
        tier = quality and tiers_by_quality[quality.name]
    end
    local quality_name = quality and quality.name or "normal"
    return tier, recipe.name .. "/" .. quality_name, tier and quality_name == tier.quality
end

local function move_saved_state(old_unit_number, target, state)
    storage.silo_states = storage.silo_states or {}
    storage.silo_states[old_unit_number] = nil
    storage.silo_states[target.unit_number] = state
    storage.silo_state_registrations = storage.silo_state_registrations or {}
    local registration = script.register_on_object_destroyed(target)
    storage.silo_state_registrations[registration] = target.unit_number
end

function selectors.on_object_destroyed(event)
    local registrations = storage.silo_state_registrations or {}
    local unit_number = registrations[event.registration_number]
    if unit_number then
        storage.silo_states[unit_number] = nil
        registrations[event.registration_number] = nil
    end
end

function selectors.register(entity, built)
    if not (entity and entity.valid) then return end
    local tier = tiers_by_silo[entity.name]
    if tier and entity.type == "rocket-silo" then
        -- A working-variant blueprint explicitly records its tier even if an
        -- older blueprint predates editable recipes. Ordinary items place the
        -- unconfigured selector and never use this fallback.
        if built and not entity.get_recipe() then
            entity.set_recipe(config.tiers[1].recipe, tier.quality)
        end
        storage.working_silos = storage.working_silos or {}
        local entry = storage.working_silos[entity.unit_number] or {entity = entity}
        storage.working_silos[entity.unit_number] = entry
        local selected, _, exact_quality = selected_tier(entity)
        local allowed = selected == tier and exact_quality and unlocked(entity.force, tier)
        entity.disabled_by_script = not allowed
        if not allowed then status(entity, selected and "research-required" or "choose-quality") end
    elseif entity.name == config.selector and entity.type == "assembling-machine" then
        entity.disabled_by_script = true
        status(entity, "choose-quality")
        storage.selectors = storage.selectors or {}
        storage.selectors[entity.unit_number] = {entity = entity}
    end
end

function selectors.on_cloned(event)
    local source, target = event.source, event.destination
    local state = source and source.valid and (storage.silo_states or {})[source.unit_number]
    if state and target and target.valid then
        move_saved_state(target.unit_number, target, util.table.deepcopy(state))
    end
    selectors.register(target)
end

local function save_silo_state(source)
    local state = util.table.deepcopy((storage.silo_states or {})[source.unit_number] or {})
    state.credits = nil -- Retire progress retained by earlier versions.
    local old_tier = tiers_by_silo[source.name]
    if old_tier then
        state.use_transitional_requests = source.use_transitional_requests
        state.send_to_orbit_automatically = source.send_to_orbit_automatically
        local behavior = source.get_control_behavior()
        state.control_behavior = nil
        if behavior then
            state.control_behavior = {
                read_mode = behavior.read_mode,
                read_launched = behavior.read_launched,
                launched_signal = behavior.launched_signal,
                input_networks = behavior.input_networks,
                output_networks = behavior.output_networks,
            }
        end
    end
    return state
end

local function restore_silo_state(target, state)
    target.bonus_progress = 0
    target.crafting_progress = 0
    target.rocket_parts = 0
    if state.use_transitional_requests ~= nil then
        target.use_transitional_requests = state.use_transitional_requests
        target.send_to_orbit_automatically = state.send_to_orbit_automatically
    end
    if state.control_behavior then
        local behavior = target.get_or_create_control_behavior()
        for key, value in pairs(state.control_behavior) do behavior[key] = value end
    end
end

local function blocked_delivery(source)
    for _, point in pairs(source.get_logistic_point() or {}) do
        if next(point.targeted_items_deliver) or next(point.targeted_items_pickup) then
            return "change-quality-delivery"
        end
    end
    local rocket = source.rocket
    if rocket and rocket.valid then
        local pod = rocket.attached_cargo_pod
        if pod and pod.valid then
            if pod.get_passenger() then return "change-quality-passenger" end
            if pod.cargo_pod_state ~= "awaiting_launch" then return "change-quality-delivery" end
        end
    end
end

local function copy_cargo(source, rocket, pod, target)
    local copied = {}
    -- Attached-pod inventories can also be exposed through the silo. Compare
    -- inventories explicitly to avoid refunding the same cargo twice.
    for _, id in ipairs({defines.inventory.crafter_input, defines.inventory.crafter_modules,
        defines.inventory.crafter_trash}) do
        local inventory = source.get_inventory(id)
        if inventory then copied[#copied + 1] = inventory end
    end
    for _, owner in ipairs({source, rocket, pod}) do
        if owner and owner.valid then
            for id = 1, owner.get_max_inventory_index() do
                -- This silo inventory is a proxy for the pod's cargo. Its Lua
                -- wrapper need not compare equal to the pod-owned inventory.
                local pod_proxy = owner == source and pod and pod.valid
                    and id == defines.inventory.rocket_silo_attached_cargo_unit
                local inventory = not pod_proxy and owner.get_inventory(id)
                if inventory then
                    local seen = false
                    for _, previous in ipairs(copied) do
                        if inventory == previous then seen = true; break end
                    end
                    if not seen then
                        copy_inventory(inventory, target.get_inventory(defines.inventory.crafter_trash))
                        copied[#copied + 1] = inventory
                    end
                end
            end
        end
    end
end

local function return_inventory(inventory, player)
    -- Remote recipe changes leave real items in the machine's trash for
    -- robots, just like native ingredient refunds.
    if not (player and player.valid) or player.controller_type == defines.controllers.remote then return end
    local target = player.get_main_inventory()
    if not target then return end
    for index = 1, #inventory do
        local stack = inventory[index]
        if stack.valid_for_read then
            local inserted = target.insert(stack)
            if inserted == stack.count then
                stack.clear()
            elseif inserted > 0 then
                stack.count = stack.count - inserted
            end
        end
    end
end

local function replace(entry, tier)
    local source = entry.entity
    local old_unit_number = source.unit_number
    local viewers = viewers_of(source)
    -- Native recipe changes update last_user. Prefer that player when several
    -- players have the silo open, and retain the recipient across replacement.
    local player = source.last_user or viewers[1]
    local target, proxy, state, source_proxy, rocket, pod
    -- All API reads and writes that can fail belong to the transaction. The
    -- original inventories remain the rollback copy until source.destroy().
    local ok, err = pcall(function()
        if source.type == "assembling-machine" then
            assert(not source.is_crafting(), "The selector already has a craft in progress")
        end
        state = save_silo_state(source)
        if source.type == "rocket-silo" then
            rocket = source.rocket
            if rocket and rocket.valid then
                pod = rocket.attached_cargo_pod
                assert(rocket.can_be_destroyed(), "Could not discard the old rocket")
                assert(not (pod and pod.valid) or pod.can_be_destroyed(), "Could not unload the old rocket")
            end
        end
        source_proxy = source.item_request_proxy
        target = assert(source.surface.create_entity({
            name = tier and tier.silo or config.selector,
            position = source.position,
            direction = source.direction,
            mirror = source.mirroring,
            force = source.force,
            quality = source.quality.name,
            create_build_effect_smoke = false,
        }), "Could not create the reconfigured rocket silo")
        target.disabled_by_script = true
        copy_entity_state(source, target)
        if tier then
            assert(#target.set_recipe(config.tiers[1].recipe, tier.quality) == 0,
                "The new silo unexpectedly ejected items")
            assert(selected_tier(target) == tier, "The silo has the wrong rocket quality")
            restore_silo_state(target, state)
        else
            assert(not target.get_recipe(), "The selector must require an explicit choice")
            -- Factorio won't accept items into an assembler's crafting trash
            -- while no recipe is selected. Provision the disabled selector
            -- with its old recipe for transfer, then clear it before commit.
            local old_tier = assert(tiers_by_silo[source.name])
            assert(#target.set_recipe(config.tiers[1].recipe, old_tier.quality) == 0)
        end
        for _, id in ipairs({defines.inventory.crafter_input, defines.inventory.crafter_modules,
            defines.inventory.crafter_trash}) do
            copy_inventory(source.get_inventory(id), target.get_inventory(id))
        end
        if source.type == "assembling-machine" then
            copy_inventory(source.get_inventory(defines.inventory.crafter_output),
                target.get_inventory(defines.inventory.crafter_trash))
            if tier then copy_control_behavior(source, target) end
        else
            copy_cargo(source, rocket, pod, target)
        end
        if not tier then
            assert(#target.set_recipe(nil) == 0, "Clearing the selector unexpectedly ejected items")
            assert(not target.get_recipe(), "The selector must require an explicit choice")
        end
        copy_wires(source, target)
        proxy = copy_proxy(source, target)
        assert(source.destroy(), "Could not remove the old silo")
    end)
    if not ok then
        if proxy and proxy.valid then proxy.destroy() end
        if target and target.valid then
            if storage.selectors then storage.selectors[target.unit_number] = nil end
            target.destroy()
        end
        status(source, "transfer-failed")
        log("Quality Rockets: " .. tostring(err))
        return false
    end
    -- Destroy any attached entities the engine did not remove with the silo.
    -- A built rocket never survives the switch to retain its former capacity.
    if pod and pod.valid then pod.destroy() end
    if rocket and rocket.valid then rocket.destroy() end
    if source_proxy and source_proxy.valid then source_proxy.destroy() end
    if storage.selectors then storage.selectors[old_unit_number] = nil end
    if storage.working_silos then storage.working_silos[old_unit_number] = nil end
    move_saved_state(old_unit_number, target, state)
    selectors.register(target)
    for _, player in ipairs(viewers) do player.opened = target end
    -- Trash is only the transaction's staging area. Return cargo after commit
    -- so a failed replacement cannot duplicate items into a player's inventory.
    -- Full inventories and remote changes retain the native trash fallback.
    local refunded, refund_err = pcall(return_inventory, target.get_inventory(defines.inventory.crafter_trash), player)
    if not refunded then log("Quality Rockets: Could not return items: " .. tostring(refund_err)) end
    return true
end

function selectors.activate(entry)
    local source = entry.entity
    if not source.valid then return true end
    source.disabled_by_script = true
    local tier, selection = selected_tier(source)
    if not tier then status(source, "choose-quality"); return false end
    if not unlocked(source.force, tier) then status(source, "research-required"); return false end
    if entry.failed_recipe == selection then return false end
    if replace(entry, tier) then return true end
    entry.failed_recipe = selection
    return false
end

function selectors.retry(entity)
    if not (entity and entity.valid) then return end
    local entry = (storage.selectors or {})[entity.unit_number]
        or (storage.working_silos or {})[entity.unit_number]
    if entry then entry.failed_recipe = nil end
end

local function check_working(entry)
    local source = entry.entity
    local tier, selection, exact_quality = selected_tier(source)
    if tier == tiers_by_silo[source.name] and exact_quality then
        local allowed = unlocked(source.force, tier)
        source.disabled_by_script = not allowed
        if allowed then
            source.custom_status = nil
            entry.failed_recipe = nil
            entry.notified_selection = nil
        else
            status(source, "research-required")
        end
        return
    end
    source.disabled_by_script = true
    if tier and not unlocked(source.force, tier) then status(source, "research-required"); return end
    if not tier and selection ~= "none" then status(source, "choose-quality"); return end
    local blocked = blocked_delivery(source)
    if blocked then
        status(source, blocked)
        if entry.notified_selection ~= selection then
            for _, player in ipairs(viewers_of(source)) do player.print({"quality-rockets." .. blocked}) end
            entry.notified_selection = selection
        end
        return
    end
    if entry.failed_recipe ~= selection then return true, tier, selection end
end

function selectors.poll_working()
    local changes = {}
    for unit_number, entry in pairs(storage.working_silos or {}) do
        if not entry.entity.valid then
            storage.working_silos[unit_number] = nil
        else
            local ok, change, tier, selection = pcall(check_working, entry)
            if not ok then
                entry.entity.disabled_by_script = true
                status(entry.entity, "transfer-failed")
                if entry.last_error ~= tostring(change) then log("Quality Rockets: " .. tostring(change)) end
                entry.last_error = tostring(change)
            elseif change then
                changes[#changes + 1] = {entry = entry, tier = tier, selection = selection}
            end
        end
    end
    -- Replacing a silo registers its successor. Do this after iteration so
    -- adding a new key cannot invalidate Lua's next() traversal.
    for _, change in ipairs(changes) do
        if not replace(change.entry, change.tier) then change.entry.failed_recipe = change.selection end
    end
end

function selectors.poll()
    for unit_number, entry in pairs(storage.selectors or {}) do
        if selectors.activate(entry) then storage.selectors[unit_number] = nil end
    end
end

function selectors.update_recipes(force)
    for _, tier in ipairs(config.tiers) do force.recipes[tier.recipe].enabled = not not unlocked(force, tier) end
end

function selectors.initialize()
    storage.selectors = {}
    local migrating_fixed_recipes = storage.working_silos == nil
    storage.working_silos = storage.working_silos or {}
    storage.pending_silos = nil -- registrations from the former fixed-recipe implementation
    for _, force in pairs(game.forces) do selectors.update_recipes(force) end
    for _, surface in pairs(game.surfaces) do
        for _, entity in pairs(surface.find_entities_filtered({name = config.selector, type = "assembling-machine"})) do
            selectors.register(entity)
        end
        local silo_names = {}
        for _, tier in ipairs(config.tiers) do silo_names[#silo_names + 1] = tier.silo end
        for _, entity in pairs(surface.find_entities_filtered({name = silo_names, type = "rocket-silo"})) do
            -- Removing fixed_recipe can leave a formerly configured silo with
            -- no editable recipe. Restore its explicitly recorded old tier on
            -- first migration without replacing it or discarding its rocket.
            selectors.register(entity, migrating_fixed_recipes)
        end
    end
    -- Remove the old custom side panel from existing saves. The native recipe
    -- control needs no GUI elements or custom on_gui_click handler.
    for _, player in pairs(game.players) do
        local old_frame = player.gui.relative["quality-rockets-reconfigure"]
        if old_frame then old_frame.destroy() end
    end
end

return selectors
