# Art
new thumbnail

# Technical
- [x] change recipe/quality of an existing silo, returning the previous recipe's ingredients to the player's inventory as with other assembling machines (Factorio 2.1.25 headless runtime coverage added; manual UI and delivery validation remain)
- unlock t4 and t5 with appropriate researches

# Polish
- silo recipe icons are all the same and should show the quality symbols

# Silo Behavior
- [x] Keep error messages short when changing qualities in a silo.
- [x] Changing quality discards rocket progress and the lift capacity of the currently built rocket.
- [x] If a rocket is built, changing quality deletes it and resets construction from the ground up at the new tier's lift capacity.

## Required behavior

- A newly placed rocket silo must remain idle until the player explicitly selects a rocket quality, including normal quality. Never infer rocket quality from the silo item's quality or select normal automatically.
- Use one additional hidden `assembling-machine` prototype as the unconfigured silo. It looks like an idle rocket silo and provides the native recipe picker.
- Show "Choose rocket quality" while unconfigured, with recipe descriptions displaying the required ingredient quality and lift capacity.
- Give the selector a dedicated `quality-rockets-building` recipe category with the ordinary rocket-part recipe and its native quality picker. Keep the four old tier recipes hidden for existing saves and blueprints. Use the same category on the working silo variants.
- After a valid selection, replace the selector with the matching hidden `rocket-silo` variant. Each working variant has a fixed lift capacity and an editable recipe; it continues building rockets of that tier until explicitly reconfigured with the native recipe-change control beside the recipe name, above crafting progress.
- Silo entity quality retains its ordinary effects independently of the selected rocket quality.
- Changing rocket quality deletes any built rocket and resets rocket parts, crafting progress, and fractional productivity progress to zero. The next rocket is built from scratch at the new tier's lift capacity. Return ingredients normally and keep unlaunched cargo as items; a built rocket itself never blocks reconfiguration.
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
   - Preserve ingredient quantities, crafting time, productivity support, and disabled recycling. Clear ingredient quality overrides and set `can_set_quality = true` so the native recipe quality defines exact ingredient quality and its standard display.
   - Leave `fixed_recipe` and `fixed_quality` unset on working silos so the engine displays the native recipe-change control. Set the ordinary rocket-part recipe and selected quality at runtime, and use the tier's `lift_weight`. The selector maps the ordinary recipe's selected quality to the rocket tier; legacy recipe names still identify their original tier.
   - Recipe quality constrains ingredient quality only. Preserve the original silo's building quality explicitly in every replacement's `create_entity` quality argument, and retain vanilla silo quality modifiers on every working prototype. Building quality must not multiply the selected rocket tier's lift capacity.
   - Keep the existing rocket-part result and flying rocket/cargo-pod entities. Silos count completed crafts, including productivity bonuses, rather than recipe products; lift capacity belongs to the silo prototype.
   - Preserve item weights and the global default rocket capacity. Apply the approved multipliers to the baseline silo lift capacity.
3. Implement placement and activation.
   - Point the ordinary rocket-silo item's `place_result` at the selector. All six implementation variants use the ordinary item for mining and `placeable_by`; no new silo items are needed.
   - Disable and register selectors on player, robot, clone, and supported script creation paths. Reconcile existing registrations when configuration changes.
   - Poll registered selectors for a chosen recipe. Native working-silo recipe changes have no dedicated event, so check registered working silos each tick, disabling mismatched tiers and replacing them after iteration, outside GUI callbacks. Check both rocket research and the selected quality's unlock before activation.
   - Transfer position, surface, force, direction, silo quality, health, energy, ingredient/module stacks with their qualities and metadata, and compatible circuit settings/connections. Explicitly map any settings that differ between assembler and silo types.
   - Keep both sides disabled during transfer. Activate the working silo only after transfer and validation succeed. Preserve or restore the selector and its contents if activation fails.
   - Rebind open GUIs and entity registrations to the new entity. Never duplicate the mined silo item or lose contents during replacement.
4. Support deliberate reconfiguration and saved selections.
   - Use the native recipe-change control to select another rocket tier, deleting the built rocket and resetting all construction progress. Clearing the recipe returns a working silo to the selector. Return unlaunched cargo to the selecting player's inventory, keeping overflow and remote-view returns in the replacement's trash inventory. Only passengers and active deliveries require waiting; explain with a short message.
   - Let Factorio return the previous recipe's ingredients, in parity with other assembling machines; never destroy them. Preserve stack qualities and metadata, including native overflow/remote-view trash, and do not lose items if replacement fails.
   - Discard fractional productivity credit on reconfiguration, including credit saved by older versions. Selecting a previous tier starts from zero too.
   - Returning to the selector clears the recipe and requires another explicit choice. Closing the picker without a choice leaves it idle.
   - A blueprint may preserve an explicitly selected recipe; construction must pass through validation before activation. A blueprint without a recipe stays idle. Mining and ordinary replacement require a new choice.
   - Preserve existing save progress and cargo during migration. Legacy silos require an explicit normal-quality acknowledgement before resuming; selecting another tier may discard progress only at the player's explicit request. Do not replace a loaded legacy silo with an assembler.
5. Integrate research, compatibility, and documentation.
   - Gate each recipe on rocket-silo research and its quality unlock, including existing saves, research resets/reversals, and force merges.
   - Extend technology productivity effects targeting `rocket-part` to the four cloned recipes.
   - Keep hidden implementation variants out of player-facing prototype lists, while retaining normal interaction, pipetting, blueprints, and robot construction.
   - Keep the first release scoped to the five standard qualities and vanilla silo family.
   - Update locale, README, changelog, and the minimum tested Factorio dependency after the feasibility test.
6. Validate in Factorio.
   - Automated headless scenario now covers all 25 initial tier/building-quality combinations, partial-progress resets, built-rocket deletion, new capacities, module transfers, exact cargo recovery, and clearing the recipe. Run `bash tests/run-factorio.sh /path/to/factorio`; it uses isolated temporary mods and data.
   - Keep the runtime model separate from data-stage helpers: control code must import `util` explicitly rather than assume `table.deepcopy` exists. Reserve actual refund slots, and test native inventory insertion rules and attached-pod inventory aliases against the engine.
   - Test all five tiers for exact ingredient-quality requirements, capacity boundaries, mixed cargo, manual loading, and automatic platform supply.
   - Cover all 25 rocket-tier/building-quality combinations and all five selector qualities, including activation, reconfiguration, mining, blueprints, and quality upgrades. Verify normal building-quality benefits independently from rocket capacity (for example, a legendary silo building a normal rocket still lifts 1,000 kg).
   - Confirm that ordinary placement never activates a normal rocket implicitly and that a selector never crafts a physical rocket-part item.
   - Test blueprint selections, simultaneous multiplayer selections, save/load while unconfigured, destruction, cancellation, and failed replacement without item loss or duplication.
   - Test silo qualities, productivity modules/research, deletion of built rockets and complete progress reset at every construction stage, new-tier lift capacity, inventory refunds (including full inventories), cargo recovery without duplication, passenger/delivery guards, and migration of loaded legacy silos.

## API references

- [Assembling-machine recipes and fixed recipes](https://lua-api.factorio.com/latest/prototypes/AssemblingMachinePrototype.html#fixed_recipe)
- [Crafting-machine categories and graphics](https://lua-api.factorio.com/latest/prototypes/CraftingMachinePrototype.html#crafting_categories)
- [Exact ingredient quality constraints](https://lua-api.factorio.com/latest/types/ItemIngredientPrototype.html#quality_min)
- [Recipe quality selection](https://lua-api.factorio.com/latest/prototypes/RecipePrototype.html#can_set_quality)
- [Silo lift capacity and craft counting](https://lua-api.factorio.com/latest/prototypes/RocketSiloPrototype.html#lift_weight)
- [Runtime disabling](https://lua-api.factorio.com/latest/classes/LuaEntity.html#disabled_by_script)
- [Entity creation and fast replacement](https://lua-api.factorio.com/latest/classes/LuaSurface.html#create_entity)
- [Pipetting and blueprint placement items](https://lua-api.factorio.com/latest/prototypes/EntityPrototype.html#placeable_by)
