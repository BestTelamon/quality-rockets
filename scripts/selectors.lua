local config = require("shared")
local selectors = {}
local tiers_by_recipe = {}
local tiers_by_silo = {}

for _, tier in ipairs(config.tiers) do
    tiers_by_recipe[tier.recipe] = tier
    tiers_by_silo[tier.silo] = tier
end

local function unlocked(force, tier)
    local technology = force.technologies["rocket-silo"]
    return technology and technology.researched
        and (tier.quality == "normal" or force.is_quality_unlocked(tier.quality))
end

function selectors.update_recipes(force)
    for _, tier in ipairs(config.tiers) do
        force.recipes[tier.recipe].enabled = not not unlocked(force, tier)
    end
    for unit_number, entity in pairs(storage.pending_silos or {}) do
        if not entity.valid then
            storage.pending_silos[unit_number] = nil
        elseif entity.force == force and unlocked(force, tiers_by_silo[entity.name]) then
            entity.disabled_by_script = false
            entity.custom_status = nil
            storage.pending_silos[unit_number] = nil
        end
    end
end

local function status(entity, key)
    entity.custom_status = {
        diode = defines.entity_status_diode.yellow,
        label = {"quality-rockets." .. key},
    }
end

function selectors.register(entity)
    if entity and entity.valid and tiers_by_silo[entity.name] then
        -- A working-silo blueprint already records an explicit rocket tier.
        -- Validate its unlocks before allowing the newly constructed silo to run.
        local allowed = unlocked(entity.force, tiers_by_silo[entity.name])
        entity.disabled_by_script = not allowed
        if not allowed then
            status(entity, "research-required")
            storage.pending_silos = storage.pending_silos or {}
            storage.pending_silos[entity.unit_number] = entity
        end
        return
    end
    if not (entity and entity.valid and entity.name == config.selector
        and entity.type == "assembling-machine") then
        return
    end
    entity.disabled_by_script = true
    status(entity, "choose-quality")
    storage.selectors = storage.selectors or {}
    storage.selectors[entity.unit_number] = {entity = entity}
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
            assert(target.insert(stack) == stack.count, "The silo inventory cannot hold all items")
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

function selectors.activate(entry)
    local source = entry.entity
    if not source.valid then
        return true
    end
    source.disabled_by_script = true
    local recipe, recipe_quality = source.get_recipe()
    local tier = recipe and tiers_by_recipe[recipe.name]
    if not tier then
        status(source, "choose-quality")
        return false
    end
    if not unlocked(source.force, tier) then
        status(source, "research-required")
        return false
    end
    if entry.failed_recipe == recipe.name then
        return false
    end

    local target, proxy
    local source_proxy = source.item_request_proxy
    local viewers = {}
    for _, player in pairs(game.players) do
        if player.opened == source then
            viewers[#viewers + 1] = player
        end
    end

    local ok, err = pcall(function()
        assert(not source.is_crafting(), "The selector already has a craft in progress")
        assert(not recipe_quality or recipe_quality.name == "normal", "Select the recipe at normal recipe quality")
        -- Script creation permits overlap. Keep the source and its complete
        -- contents intact until the new silo is ready; never use fast_replace.
        target = source.surface.create_entity({
            name = tier.silo,
            position = source.position,
            direction = source.direction,
            mirror = source.mirroring,
            force = source.force,
            quality = source.quality.name,
            create_build_effect_smoke = false,
        })
        assert(target, "Could not create the working rocket silo")
        target.disabled_by_script = true
        target.health = source.health
        target.energy = source.energy
        target.destructible = source.destructible
        target.operable = source.operable
        if source.last_user then
            target.last_user = source.last_user
        end
        local target_recipe, target_quality = target.get_recipe()
        assert(target_recipe and target_recipe.name == tier.recipe
            and target_quality.name == "normal", "The silo has the wrong fixed recipe")

        local inventory = defines.inventory
        for _, id in ipairs({inventory.crafter_input, inventory.crafter_modules, inventory.crafter_trash}) do
            copy_inventory(source.get_inventory(id), target.get_inventory(id))
        end
        -- Old selectors may have crafted physical parts before runtime control
        -- was added. Preserve them as items rather than granting rocket progress.
        for _, id in ipairs({inventory.crafter_output, inventory.assembling_machine_dump}) do
            copy_inventory(source.get_inventory(id), target.get_inventory(inventory.rocket_silo_trash))
        end
        copy_control_behavior(source, target)
        copy_wires(source, target)
        if source_proxy and source_proxy.valid then
            proxy = source.surface.create_entity({
                name = "item-request-proxy",
                position = source.position,
                force = source.force,
                target = target,
                modules = source_proxy.insert_plan,
                removal_plan = source_proxy.removal_plan,
            })
            assert(proxy, "Could not preserve construction requests")
        end
        assert(source.destroy(), "Could not remove the selector")
    end)

    if not ok then
        if proxy and proxy.valid then
            proxy.destroy()
        end
        if target and target.valid then
            target.destroy()
        end
        entry.failed_recipe = recipe.name
        status(source, "transfer-failed")
        log("Quality Rockets: " .. tostring(err))
        return false
    end

    if source_proxy and source_proxy.valid then
        source_proxy.destroy()
    end
    target.disabled_by_script = false
    for _, player in ipairs(viewers) do
        player.opened = target
    end
    return true
end

function selectors.poll()
    for unit_number, entry in pairs(storage.selectors or {}) do
        if selectors.activate(entry) then
            storage.selectors[unit_number] = nil
        end
    end
end

function selectors.initialize()
    storage.selectors = {}
    storage.pending_silos = {}
    for _, force in pairs(game.forces) do
        selectors.update_recipes(force)
    end
    for _, surface in pairs(game.surfaces) do
        for _, entity in pairs(surface.find_entities_filtered({name = config.selector, type = "assembling-machine"})) do
            selectors.register(entity)
        end
        local silo_names = {}
        for _, tier in ipairs(config.tiers) do
            silo_names[#silo_names + 1] = tier.silo
        end
        for _, entity in pairs(surface.find_entities_filtered({name = silo_names, type = "rocket-silo"})) do
            selectors.register(entity)
        end
    end
end

return selectors
