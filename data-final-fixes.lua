-- Clone the rocket-part recipe after dependencies have finished adjusting it.
local config = require("shared")
local normal = data.raw.recipe["rocket-part"]
local template = table.deepcopy(normal)
local base_lift_weight = data.raw["rocket-silo"][config.tiers[1].silo].lift_weight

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
    recipe.hidden = false
    recipe.hide_from_player_crafting = true
    recipe.can_set_quality = false
    recipe.auto_recycle = false
    recipe.localised_name = {"quality-rockets.rocket-parts", {"quality-name." .. tier.quality}}
    recipe.localised_description = {
        "quality-rockets.recipe-description",
        {"quality-name." .. tier.quality},
        tostring(base_lift_weight * tier.multiplier / 1000),
    }
    recipe.order = (template.order or "") .. "-quality-rockets-" .. index
    for _, ingredient in ipairs(recipe.ingredients) do
        if ingredient.type == "item" then
            ingredient.quality_min = tier.quality
            ingredient.quality_max = tier.quality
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
