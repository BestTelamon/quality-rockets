# quality-rockets
Adds rockets of increasingly higher quality (and therefor lift capacity) to Factorio versions 2.1 and later

Requires Space Age and Quality. Place a rocket silo, open its recipe picker, and
choose rocket parts at the desired quality using the standard recipe quality
picker. The unconfigured silo stays idle until a recipe is
selected, then becomes a working rocket silo with the matching lift capacity.
The recipe requires the selected tier's exact ingredient quality, displayed with
the game's standard quality badges. Its tooltip shows the corresponding lift capacity.

Use the native **Change recipe** button beside the recipe name, above the crafting
progress bar, to choose another rocket quality. Factorio handles ingredient returns
just as it does for assembling machines, including overflow and remote-view trash.
Changing tiers deletes any built rocket and resets rocket parts, crafting progress,
and fractional productivity progress to zero. Construction starts again at the new
tier's lift capacity. Modules, building quality, circuit connections, and silo
settings are preserved. Unlaunched cargo returns to the selecting player's
inventory, with overflow and remote-view returns kept in the silo's trash.
Passengers must disembark and active deliveries must finish before the change.
Clearing the recipe returns the silo to an idle selector until you choose a quality.

| Rocket parts / ingredient quality | Lift capacity |
| --- | --- |
| Normal | 1,000 kg |
| Uncommon | 1,300 kg |
| Rare | 1,600 kg |
| Epic | 1,900 kg |
| Legendary | 2,500 kg |

The silo building's quality keeps its ordinary benefits independently of the
rocket tier. For example, a legendary silo building normal rockets still lifts
1,000 kg. Each recipe requires rocket-silo research and its quality unlock.
Mining and placing a silo again allows a fresh choice; working-silo blueprints
preserve an explicit tier.

The [headless runtime tests](tests/run-factorio.sh) run the production mod in
Factorio 2.1 with isolated temporary mods and data. Run
`bash tests/run-factorio.sh /path/to/factorio` to check initial selection,
reconfiguration, built-rocket deletion, cargo recovery, and recipe clearing.
