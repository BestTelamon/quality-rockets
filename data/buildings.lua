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

-- Sound accents reference named working visualisations (including "crafting").
-- Keep those together, then adapt the silo-only sprites into the assembler's body.
local selector_graphics_set = table.deepcopy(base_silo.graphics_set)
local selector_layers = {}
for _, field in ipairs({
    "shadow_sprite",
    "hole_sprite",
    "hole_light_sprite",
    "door_back_sprite",
    "red_lights_back_sprites",
    "door_front_sprite",
    "base_day_sprite",
    "arm_01_back_animation",
    "arm_02_right_animation",
    "arm_03_front_animation",
    "red_lights_front_sprites",
    "base_front_sprite",
    "satellite_animation",
}) do
    local layer = table.deepcopy(base_silo[field])
    -- Doors and arms stay in their closed, idle positions on the selector.
    layer.frame_count = 1
    layer.line_length = 1
    selector_layers[#selector_layers + 1] = layer
end
selector_graphics_set.animation = {layers = selector_layers}

data:extend({
    -- "rocket silo" assembly machine
    {
    type = "assembling-machine",
    name = config.selector,
    localised_name = {"entity-name.rocket-silo"},
    localised_description = {"quality-rockets.choose-quality"},
    gui_title_key = "quality-rockets.choose-quality",
    hidden = true,
    hidden_in_factoriopedia = true,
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
      emissions_per_minute = {pollution = 10},
    },
    energy_usage = "1MW",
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
    working_sound = table.deepcopy(base_silo.working_sound),
    open_sound = table.deepcopy(base_silo.open_sound),
    close_sound = table.deepcopy(base_silo.close_sound),
  },
})
