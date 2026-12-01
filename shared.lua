local tiers = {
    {quality = "normal", multiplier = 1.0, recipe = "rocket-part"},
    {quality = "uncommon", multiplier = 1.3, recipe = "quality-rockets-rocket-part-uncommon"},
    {quality = "rare", multiplier = 1.6, recipe = "quality-rockets-rocket-part-rare"},
    {quality = "epic", multiplier = 1.9, recipe = "quality-rockets-rocket-part-epic"},
    {quality = "legendary", multiplier = 2.5, recipe = "quality-rockets-rocket-part-legendary"},
}

for _, tier in ipairs(tiers) do
    tier.silo = "quality-rockets-silo-" .. tier.quality
end

return {
    tiers = tiers,
    selector = "rocket-silo",
    category = "quality-rockets-building",
    selector_created_effect = "quality-rockets-selector-created",
}
