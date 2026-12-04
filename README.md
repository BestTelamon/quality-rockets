# quality-rockets
Adds rockets of increasingly higher quality (and therefor lift capacity) to Factorio versions 2.1 and later

While this mod should integrate seamlessly to existing saves, any existing rocket silos will have their auto-fulfill status reset.

Requires Space Age and Quality. Place a rocket silo, open its recipe picker, and
choose rocket parts at the desired quality using the standard recipe quality
picker. The unconfigured silo stays idle until a recipe is
selected, then becomes a working rocket silo with the matching lift capacity.
The recipe requires the selected tier's exact ingredient quality, displayed with
the game's standard quality badges. Its tooltip shows the corresponding lift capacity.

Use the native **Change recipe** button beside the recipe name, above the crafting
progress bar, to choose another rocket quality. Factorio handles ingredient returns
just as it does for assembling machines.
Changing tiers deletes any built rocket and resets rocket parts, crafting progress,
and fractional productivity progress to zero. 
Passengers must disembark and active deliveries must finish before changing quality.
Clearing the recipe returns the silo to an idle selector until you choose a quality.

| Rocket parts / ingredient quality | Lift capacity |
| --- | --- |
| Normal | 1,000 kg |
| Uncommon | 1,300 kg |
| Rare | 1,600 kg |
| Epic | 1,900 kg |
| Legendary | 2,500 kg |

The quality of the silo has no effect on the lift capacity, only the crafting and animation speeds.