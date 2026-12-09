-- Keep the Space Age silo as the template before replacing it with the selector.
local config = require("shared")
local base_silo = data.raw["rocket-silo"]["rocket-silo"]
-- A crafting trash inventory defaults to zero slots. Runtime transfers cannot
-- grow it, so reserve room for native recipe refunds and recovered cargo.
local refund_inventory_size = math.max(base_silo.trash_inventory_size or 0,
    base_silo.logistic_trash_inventory_size or 0, 20)
local base_lift_weight = base_silo.lift_weight
    or data.raw["utility-constants"]["default"].default_rocket_lift_weight
    or 1000000

local working_silos = {}
for _, tier in ipairs(config.tiers) do
    -- Copy all launch behavior, graphics, and building-quality modifiers.
    local silo = table.deepcopy(base_silo)
    silo.name = tier.silo
    -- Factorio adds the building's quality to this name; keep the rocket tier in the recipe.
    silo.localised_name = {"entity-name.rocket-silo"}
    silo.localised_description = {"entity-description.rocket-silo"}
    silo.hidden = true
    silo.hidden_in_factoriopedia = true 
    silo.minable.result = "rocket-silo"
    silo.placeable_by = {item = "rocket-silo", count = 1}
    silo.crafting_categories = {config.category}
    -- Let Factorio show its native change-recipe control beside the recipe
    -- name, above crafting progress. Runtime assigns and validates the tier.
    silo.fixed_recipe = nil
    silo.fixed_quality = nil
    silo.gui_title_key = "quality-rockets.choose-quality"
    silo.disabled_when_recipe_not_researched = false
    silo.trash_inventory_size = refund_inventory_size
    -- Entity quality affects the inherited silo behavior, not this tier's capacity.
    silo.lift_weight = base_lift_weight * tier.multiplier
    working_silos[#working_silos + 1] = silo
end

data:extend(working_silos)

local selector_graphics_set = table.deepcopy(base_silo.graphics_set)
local selector_layers = {}
local function add_selector_layer(sprite)
    if sprite.layers then
        for _, layer in ipairs(sprite.layers) do
            layer = table.deepcopy(layer)
            layer.frame_count = 1
            layer.line_length = 1
            selector_layers[#selector_layers + 1] = layer
        end
    else
        sprite.frame_count = 1
        sprite.line_length = 1
        selector_layers[#selector_layers + 1] = sprite
    end
end
local selector_robot_door = table.deepcopy(base_silo.robot_door.animation)
local selector_engine_visualisation
local selector_crafting_visualisation
for _, visualisation in ipairs(base_silo.graphics_set.working_visualisations or {}) do
    if visualisation.animation then
        if visualisation.animation.filename == "__base__/graphics/entity/rocket-silo/engine.png" then
            selector_engine_visualisation = table.deepcopy(visualisation)
        elseif visualisation.animation.filename == "__base__/graphics/entity/rocket-silo/crafting.png" then
            selector_crafting_visualisation = table.deepcopy(visualisation)
        end
    end
end
assert(selector_engine_visualisation, "Base rocket silo engine visualisation was not found")
assert(selector_crafting_visualisation, "Base rocket silo crafting visualisation was not found")
local selector_crafting_animation = selector_crafting_visualisation.animation
selector_crafting_animation.frame_count = 1
selector_crafting_animation.line_length = 1
local selector_engine_animation = selector_engine_visualisation.animation
selector_engine_animation.frame_count = 1
selector_engine_animation.line_length = 1
selector_engine_animation.priority = "medium"
local selector_back_arm = table.deepcopy(base_silo.arm_01_back_animation)
selector_back_arm.frame_count = 1
selector_back_arm.line_length = 1
selector_engine_visualisation.animation = {
    layers = {selector_engine_animation, selector_back_arm},
}
for _, field in ipairs({
    "shadow_sprite",
    "hole_sprite",
    "hole_light_sprite",
    "door_back_sprite",
    "red_lights_back_sprites",
    "door_front_sprite",
    "base_day_sprite",
}) do
    -- Freeze all silo artwork on its first frame for the selector.
    add_selector_layer(table.deepcopy(base_silo[field]))
end
add_selector_layer(selector_robot_door)
for _, field in ipairs({
    "arm_02_right_animation",
    "base_front_sprite",
    "arm_03_front_animation",
    "red_lights_front_sprites",
    "satellite_animation",
}) do
    add_selector_layer(table.deepcopy(base_silo[field]))
end
selector_graphics_set.animation = {layers = selector_layers}
selector_graphics_set.idle_animation = table.deepcopy(selector_graphics_set.animation)
selector_graphics_set.always_draw_idle_animation = true
selector_graphics_set.working_visualisations = {
    selector_crafting_visualisation,
    selector_engine_visualisation,
}
local selector_working_sound = table.deepcopy(base_silo.working_sound)
selector_working_sound.sound_accents = nil

data:extend({
  -- "Rocket silo" assembly machine
  {
    type = "assembling-machine",
    name = config.selector,
    localised_name = {"entity-name.rocket-silo"},
    localised_description = {"entity-description.rocket-silo"},
    gui_title_key = "quality-rockets.choose-quality",
    hidden = false, --[[Setting this to "false" fixed the "Made in" display bug for rocket parts, 
    supposedly without creating any new script or menu bugs. Somehow.]]
    hidden_in_factoriopedia = false,
    icon = "__base__/graphics/icons/rocket-silo.png",
    icon_size = 64, icon_mipmaps = 4,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 1, result = "rocket-silo"},
    max_health = base_silo.max_health,
    corpse = base_silo.corpse,
    dying_explosion = base_silo.dying_explosion,
    damaged_trigger_effect = table.deepcopy(base_silo.damaged_trigger_effect),
    resistances = table.deepcopy(base_silo.resistances),
    collision_box = table.deepcopy(base_silo.collision_box),
    selection_box = table.deepcopy(base_silo.selection_box),
    icon_draw_specification = table.deepcopy(base_silo.icon_draw_specification),
    icons_positioning = table.deepcopy(base_silo.icons_positioning),
    module_slots = base_silo.module_slots,
    quality_affects_module_slots = base_silo.quality_affects_module_slots,
    module_slots_quality_bonus = table.deepcopy(base_silo.module_slots_quality_bonus),
    allowed_effects = {"consumption", "speed", "productivity", "pollution"},
    crafting_categories = {config.category},
    crafting_speed = 1,
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      drain = "8.33kW"
    },
    energy_usage = "3990kW",
    ingredient_count = 10,
    trash_inventory_size = refund_inventory_size,
    circuit_connector = table.deepcopy(base_silo.circuit_connector),
    circuit_wire_max_distance = base_silo.circuit_wire_max_distance,
    surface_conditions = table.deepcopy(base_silo.surface_conditions),
    heating_energy = base_silo.heating_energy,
    -- This also catches script placement that doesn't raise a build event.
    created_effect = {
      type = "direct",
      action_delivery = {
        type = "instant",
        target_effects = {type = "script", effect_id = config.selector_created_effect},
      },
    },
    graphics_set = selector_graphics_set,
    impact_category = base_silo.impact_category,
    working_sound = selector_working_sound,
    open_sound = table.deepcopy(base_silo.open_sound),
    close_sound = table.deepcopy(base_silo.close_sound),
  },
})
