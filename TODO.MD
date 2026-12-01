# Art
new thumbnail

# Technical
- change recipe/quality of an existing silo
- unlock t4 and 5t with appropriate researches

# Polish
- silo names become `Rocket Silo (Quality) (Quality)` where one is the recipe, the other is the silo. only silo building quality should remain
- silo recipes have a weird way of displaying the quality of input ingredients
- silo recipe icons are all the same and should show the quality symbols

## Required behavior

- A newly placed rocket silo must remain idle until the player explicitly selects a rocket quality, including normal quality. Never infer rocket quality from the silo item's quality or select normal automatically.
- Use one additional hidden `assembling-machine` prototype as the unconfigured silo. It looks like an idle rocket silo and provides the native recipe picker.
- Show "Choose rocket quality" while unconfigured, with recipe descriptions displaying the required ingredient quality and lift capacity.
- Give the selector a dedicated `quality-rockets-building` recipe category containing only the five quality-specific rocket-part recipes. Use the same category on the working silo variants.
- After a valid selection, replace the selector with the matching hidden `rocket-silo` variant. Each working variant has a fixed recipe and lift capacity; it continues building rockets of that tier until explicitly reconfigured.
- Silo entity quality retains its ordinary effects independently of the selected rocket quality.
- Define six implementation prototypes, each supporting all five building qualities through Factorio's entity quality: 25 working combinations (five rocket tiers times five building qualities) plus five unconfigured selector combinations, for 30 combinations in total. Separate prototypes for each building quality are unnecessary.

| Rocket quality | Ingredient quality | Capacity multiplier | Vanilla lift capacity |
| --- | --- | --- | --- |
| Normal | Normal | 1.0 | 1,000 kg |
| Uncommon | Uncommon | 1.3 | 1,300 kg |
| Rare | Rare | 1.6 | 1,600 kg |
| Epic | Epic | 1.9 | 1,900 kg |
| Legendary | Legendary | 2.5 | 2,500 kg |

## Implementation sequence

1. Prove the selector-to-silo transition with normal and legendary tiers before expanding it.
   - Build a valid assembling-machine prototype using supported fields and existing silo graphics; do not simply change the type of a complete rocket-silo prototype. The silo's full idle appearance uses silo-specific graphics fields that need adapting.
   - Confirm that the native recipe picker works while `disabled_by_script = true`, and that the selector cannot consume ingredients or complete a craft, even with power, inserters, modules, beacons, or a blueprint-provided recipe.
   - Verify replacement across the two entity types. Do not assume fast replacement preserves inventories, wires, or settings. Use explicit snapshot/restore and a failure recovery path for anything the engine does not preserve.
   - Verify actual manual and automatic platform deliveries above 1,000 kg with the legendary variant.
2. Define the five recipes and five working silo variants.
   - Reuse `rocket-part` for normal quality and clone the Space Age recipe for the other four tiers after dependency changes have loaded.
   - Add the dedicated category to the normal recipe, retaining its existing category for legacy silos. Give the four new recipes only the dedicated category.
   - Preserve ingredient quantities, crafting time, productivity support, and disabled recycling. Set each item ingredient's `quality_min` and `quality_max` to the selected tier, and set `can_set_quality = false`.
   - Configure each working silo with `fixed_recipe`, normal recipe quality, and its tier's `lift_weight`. Recipe identity defines the rocket tier; fixed ingredient constraints define the required material quality.
   - `fixed_quality = "normal"` constrains recipe quality only. Preserve the original silo's building quality explicitly in every replacement's `create_entity` quality argument, and retain vanilla silo quality modifiers on every working prototype. Building quality must not multiply the selected rocket tier's lift capacity.
   - Keep the existing rocket-part result and flying rocket/cargo-pod entities. Silos count completed crafts, including productivity bonuses, rather than recipe products; lift capacity belongs to the silo prototype.
   - Preserve item weights and the global default rocket capacity. Apply the approved multipliers to the baseline silo lift capacity.
3. Implement placement and activation.
   - Point the ordinary rocket-silo item's `place_result` at the selector. All six implementation variants use the ordinary item for mining and `placeable_by`; no new silo items are needed.
   - Disable and register selectors on player, robot, clone, and supported script creation paths. Reconcile existing registrations when configuration changes.
   - Poll only registered selectors for a chosen recipe; no active-silo recipe polling is needed. Check both rocket research and the selected quality's unlock before activation.
   - Transfer position, surface, force, direction, silo quality, health, energy, ingredient/module stacks with their qualities and metadata, and compatible circuit settings/connections. Explicitly map any settings that differ between assembler and silo types.
   - Keep both sides disabled during transfer. Activate the working silo only after transfer and validation succeed. Preserve or restore the selector and its contents if activation fails.
   - Rebind open GUIs and entity registrations to the new entity. Never duplicate the mined silo item or lose contents during replacement.
4. Support deliberate reconfiguration and saved selections.
   - Provide a "Change rocket quality" action that returns a working silo to the selector only when it has no active craft, partial/buffered rocket parts, rocket, cargo, or outstanding cargo delivery that could be lost. Otherwise explain why it is busy.
   - Store fractional productivity credit per tier for each placed silo, restoring it only when that same tier is selected again. Never transfer that credit to a different tier.
   - Returning to the selector clears the recipe and requires another explicit choice. Closing the picker without a choice leaves it idle.
   - A blueprint may preserve an explicitly selected recipe; construction must pass through validation before activation. A blueprint without a recipe stays idle. Mining and ordinary replacement require a new choice.
   - Preserve existing save progress and cargo. Legacy silos require an explicit normal-quality acknowledgement before resuming; selecting another tier requires a safe idle transition. Do not replace a loaded legacy silo with an assembler.
5. Integrate research, compatibility, and documentation.
   - Gate each recipe on rocket-silo research and its quality unlock, including existing saves, research resets/reversals, and force merges.
   - Extend technology productivity effects targeting `rocket-part` to the four cloned recipes.
   - Keep hidden implementation variants out of player-facing prototype lists, while retaining normal interaction, pipetting, blueprints, and robot construction.
   - Keep the first release scoped to the five standard qualities and vanilla silo family.
   - Update locale, README, changelog, and the minimum tested Factorio dependency after the feasibility test.
6. Validate in Factorio.
   - Test all five tiers for exact ingredient-quality requirements, capacity boundaries, mixed cargo, manual loading, and automatic platform supply.
   - Cover all 25 rocket-tier/building-quality combinations and all five selector qualities, including activation, reconfiguration, mining, blueprints, and quality upgrades. Verify normal building-quality benefits independently from rocket capacity (for example, a legendary silo building a normal rocket still lifts 1,000 kg).
   - Confirm that ordinary placement never activates a normal rocket implicitly and that a selector never crafts a physical rocket-part item.
   - Test blueprint selections, simultaneous multiplayer selections, save/load while unconfigured, destruction, cancellation, and failed replacement without item loss or duplication.
   - Test silo qualities, productivity modules/research, reconfiguration attempts during every construction/launch stage, and migration of loaded legacy silos.

## API references

- [Assembling-machine recipes and fixed recipes](https://lua-api.factorio.com/latest/prototypes/AssemblingMachinePrototype.html#fixed_recipe)
- [Crafting-machine categories and graphics](https://lua-api.factorio.com/latest/prototypes/CraftingMachinePrototype.html#crafting_categories)
- [Exact ingredient quality constraints](https://lua-api.factorio.com/latest/types/ItemIngredientPrototype.html#quality_min)
- [Recipe quality selection](https://lua-api.factorio.com/latest/prototypes/RecipePrototype.html#can_set_quality)
- [Silo lift capacity and craft counting](https://lua-api.factorio.com/latest/prototypes/RocketSiloPrototype.html#lift_weight)
- [Runtime disabling](https://lua-api.factorio.com/latest/classes/LuaEntity.html#disabled_by_script)
- [Entity creation and fast replacement](https://lua-api.factorio.com/latest/classes/LuaSurface.html#create_entity)
- [Pipetting and blueprint placement items](https://lua-api.factorio.com/latest/prototypes/EntityPrototype.html#placeable_by)
