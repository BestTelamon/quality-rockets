-- Clone the rocket-part recipe after dependencies have finished adjusting it.
local config = require("shared")
local normal = data.raw.recipe["rocket-part"]
local template = table.deepcopy(normal)
local base_lift_weight = data.raw["rocket-silo"][config.tiers[1].silo].lift_weight
local capacity_by_quality = {}
for _, tier in ipairs(config.tiers) do
    capacity_by_quality[tier.quality] = {"quality-rockets.lift-capacity-value",
        tostring(base_lift_weight * tier.multiplier / 1000)}
end

for index, tier in ipairs(config.tiers) do
    local recipe = index == 1 and normal or table.deepcopy(template)
    recipe.name = tier.recipe
    if index == 1 then
        recipe.categories = table.deepcopy(template.categories or {"rocket-building"})
        recipe.categories[#recipe.categories + 1] = config.category
    else
        recipe.categories = {config.category}
    end
    recipe.enabled = false
    -- Only the ordinary recipe is selectable. Its native quality picker supplies
    -- ingredient badges and names; retain the old recipes for saved silos/blueprints.
    recipe.hidden = index > 1
    recipe.hidden_in_factoriopedia = index > 1
    recipe.hide_from_player_crafting = true
    recipe.can_set_quality = true
    recipe.auto_recycle = false
    recipe.localised_name = {"item-name.rocket-part"}
    recipe.localised_description = {"quality-rockets.recipe-description"}
    recipe.custom_tooltip_fields = table.deepcopy(template.custom_tooltip_fields or {})
    recipe.custom_tooltip_fields[#recipe.custom_tooltip_fields + 1] = {
        name = {"quality-rockets.lift-capacity"},
        value = capacity_by_quality.normal,
        quality_values = capacity_by_quality,
    }
    recipe.order = (template.order or "") .. "-quality-rockets-" .. index
    for _, ingredient in ipairs(recipe.ingredients) do
        if ingredient.type == "item" then
            ingredient.quality_min = nil
            ingredient.quality_max = nil
            ingredient.quality_change = nil
        end
    end
    if index > 1 then
        data:extend({recipe})
    end
end

-- Research which improves vanilla rocket parts must improve every tier.
for _, technology in pairs(data.raw.technology) do
    local extra_effects = {}
    for _, effect in ipairs(technology.effects or {}) do
        if effect.type == "change-recipe-productivity" and effect.recipe == "rocket-part" then
            for index = 2, #config.tiers do
                local copy = table.deepcopy(effect)
                copy.recipe = config.tiers[index].recipe
                extra_effects[#extra_effects + 1] = copy
            end
        end
    end
    for _, effect in ipairs(extra_effects) do
        technology.effects[#technology.effects + 1] = effect
    end
end

-- Keep the vanilla prototype available through dependency update stages.
data.raw["rocket-silo"]["rocket-silo"] = nil
