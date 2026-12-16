# Modding notes

What we have learned about how Going Medieval loads JSON mods, and the problems these tools guard against. Last checked against game version 1.2.24 (daylight: 1.2.26).

## Where things are

| What | Where |
|---|---|
| Vanilla data | `<Steam>\steamapps\common\Going Medieval\Going Medieval_Data\StreamingAssets\` (in subfolders such as `Constructables`, `Resources`, `Settings`) |
| Game version | `Going Medieval_Data\globalgamemanagers`: the first `x.y.z` in the first 64 KB (`Get-GameVersion` in `Settings.ps1`) |
| Installed mods | `Documents\Foxy Voxel\Going Medieval\Mods\<Mod>\` |
| Game log | `%USERPROFILE%\AppData\LocalLow\Foxy Voxel\Going Medieval\Player.log` |
| Official guide | <https://foxyvoxel.io/2025/03/13/modding-guide-policy/> |

A mod folder holds `ModInfo.json`, `Preview.png` (640×360 or 1280×720, under 1 MB), and `Data\Models\*.json`. A mod JSON file has the **same file name** as the vanilla file it changes, whichever subfolder the vanilla file is in. `WorkshopId.json` is written by the game when you upload. Keep it so later uploads update the same Workshop item.

## How the game merges mod files

Read from the game's own merge code (`NSEipix.ObjectMapper.MultipleJsonPreprocessors` in `Assembly-CSharp.dll`, 1.2.24). The official guide says lists replace the vanilla list; for lists of objects that is not what the game does.

- **Objects merge field by field**, at every depth: fields you write replace vanilla's, fields you leave out keep vanilla values. This holds for a repository entry and for any object inside it (a weapon mode, `appearance`...), so write only the fields you change.
- **Lists of objects merge item by item.** Each item is matched to a vanilla item by its `id`, or, when it has no `id`, by the **value of its first field** (`"name": "spring"`, `"level": 1`, `"groupName": "weapon"`). A matched item merges field by field; an unmatched item is **added**. Vanilla items you leave out are **kept**, so leaving an item out does not remove it, and a changed first value adds a new item instead of changing the old one.
- **Keep the matching field first.** An item written as `{ "caravanTravelDurationMultiplier": 0.01, "name": "spring" }` is matched on `0.01`.
- **Duplicate first values match the first one only.** Archer presets have two item groups with `"groupName": "weapon"` (shields, then bows); anything written for the second lands on the first. Use `#REMOVE` / `#APPEND` for such lists.
- **Lists of plain values** (strings, numbers) are replaced as a whole.
- **`#REMOVE`** removes the vanilla items equal to the ones written, comparing every field. **`#APPEND`** adds items unless an identical one is already there. Both work at any depth, for example `"unlocks#APPEND": [ { "unlockId": "cold_shelf" } ]`. To replace an item that has no unique first value, remove the exact vanilla item and append the new one.
- **New `id`:** the model is added as written, so it **must be complete**. When the game later adds a required field, every new model without it breaks (often a `NullReferenceException` on load). This is why new models should use `"#template"` (source recipes) or clone the vanilla model inside the `Build-` function (script recipes).
- Files without a `repository` array (most of `Settings\`) follow the same rules from the top level down.

## Own build-menu group for a set of buildings
The build menu groups buildings by `buildingSubCategoryUI`, a fixed list in the game's code (`NSMedieval.Types.BuildingSubCategoryUI`); a mod cannot add new values. The list has three spare values the game never uses: `NotInUse1`, `NotInUse2`, and `NotInUse3`. Giving a mod's buildings one of these puts them in a group of their own (tested on 1.2.17: the Cold Floor got its own button under Base and saves with the floor already built loaded normally). The group is always listed last under Base, whichever spare value is used (NotInUse1 and NotInUse3 both tested): mod buildings load after the game's own, and the menu lists groups in load order.

## Daylight underground (Glass)
Read from the game's code and its `TemperatureComputeShader` (1.2.26).
- `lightTransmission` in `ThermalModels.json` sets how much daylight passes through a building: 0 (the default) none, 1 = 70%, 2 = 100%, 3 = 120%. Natural soil always blocks it.
- Layers multiply, up to a cap, so stacked glass strengthens the light. A wall counts twice per level (its side and its top), a floor once.
- Light reaches a cell along rays 8 cells long that must end above ground, so a shaft has to widen towards the top.
- Trees also check the cell directly above them for anything built, glass included: leave a hole there.
- The highest level (15) takes a floor, not a wall, and level 0 is granite, where trees do not grow.

## Pitfalls found so far

### Mods that change GOAP/Job.json stop the game loading (game bug, 1.2.17; still present in 1.2.20)
Adding a mod's `Job.json` makes the game run `JobRepository.Deserialize()` again. That method rebuilds `jobsByType`, but adds to `jobsByPriority` (keyed by the job-priority profiles in `GOAP/JobPriority.json`, the first being `worker`) without clearing it, so the second run throws `ArgumentException: An item with the same key has already been added. Key: worker`. Enabled from the Mods menu, the change still applies; enabled at startup, the exception stops the mod loading sequence and the game hangs on the loading screen. Data mods cannot avoid it (the body/haul goals exist only in `Job.json`), so a mod that moves body hauling to Urgent Haul is not possible on 1.2.17. Reported to Foxy Voxel; until it is fixed, keep Job.json mods disabled. If the game is stuck: end it in Task Manager and set the mod's entry to `"enabled": false` under `globalSettings.modSaveSettings` in `%USERPROFILE%\AppData\LocalLow\Foxy Voxel\Going Medieval\global.config`.

### Mods that left a list item out did not remove it (fixed in 1.2.24)
Built on the guide's "lists replace" rule, three mods wrote whole lists, and the game merged them instead. Heavy Crossbow Sniper's archers lost their shields and kept the heavy crossbow (both weapon groups matched the shield group). Brokerastered kept the four preferences it meant to remove. Mushroom Cropfield's young mushrooms got a second yield range next to the vanilla one. Each now writes only its changes and uses `#REMOVE` for what has to go.

### "Until you have" counts the resource named like the recipe's `id`
The production menu's "Until you have" stops when the settlement holds the target amount of the resource whose `id` (or `groupIdentifier`) equals the **recipe's** `id`, not of what the recipe produces. A recipe such as `trout_fish_veg` (which produces `trout_fish`) counts 0 and never stops. Give such recipes `"ignoreProductionModeUI": [2]`, as the game does for burning bodies, repairs, and training: the menu then offers only "Amount" and "Forever".

### One ingredient slot for items with no category in common
A recipe ingredient given as a number matches items that have **every** flag in it (`Enum.HasFlag`), so one slot cannot mean "dung or vegetables or animal feed". The number must also be one of the game's **named** categories: the ingredient lookup is a table built from the category names compiled into the game (`Enum.GetValues`), so an unnamed flag (for example the unused top bit, `-2147483648`) crashes the game with `KeyNotFoundException` when the order is added, and a data mod cannot add a name.

So pick a named category that nothing else reads and add it (`-bor`) to the items that may fill the slot, keeping their other flags. Most categories have side effects (Edible: settlers eat it; Fodder: it goes to animal feeders; Structure: trading treats it as a building; PresMat: it becomes a pickling preservative; Waste and Seeds: storage). Fish_Farming uses **Meat (16)**: in 1.2.24 no recipe, storage filter, diet, or game code tests it. Items already in the category that must not fill the slot lose the flag (`-band -bnot`), so the category is exactly the allowed items: an order's ingredient filter (and `forbiddenOnStart`) applies to **every** ingredient line of the recipe, so unticking trout to keep it out of the feed slot also stops the trout the recipe needs. The filter lists the items (grouped by `sortingGroup`); with several ticked, a batch may mix them.

### ModInfo.json tags must be a flat list of known tags (mod missing from the menu)
The game reads `ModInfo.json` into `NSMedieval.Modding.ModModel` with `string[] tags` mapped to the `ModTag` enum: `General`, `Localization`, `Scenario`, `Character`, `Map`. A nested list (`[["General","Combat"]]`, an old MakeMod bug) stops the mod loading and it disappears from the Mods menu; tags such as `Combat` or `Food` are not game tags. `Test-Mods.ps1` checks both; MakeMod drops unknown tags with a warning.

### Shelves need one display slot per pile (Cold, 1.2.x)
`ShelfComponentRepository.json` lists display slots in `multipleTransformSettingsArray`, grouped by an `id` that must equal a storage id in `storageIDs`. Each group needs exactly as many slots as that storage's `maxPileCount` in `UniversalStorage.json`. Every vanilla shelf follows this. Hidden storage such as chests and barrels has no slots at all. Cold's shelf cloned `shelf_storage`, so it kept 3 slots filed under `general_storage` for a 10-pile `cold_storage`. In 1.2 that crashed loading with a `NullReferenceException`, and stocked shelves turned into empty racks. `Test-Mods.ps1` checks this rule.

### Fields added in the Diplomacy update (1.2.x)
Buildings and resources gained `marketCap` and `inflationCurve`, and floors gained `upgradeToFlag`. New models copied from 1.0.x lacked them.

### Game ids are not always spelled right
Some vanilla ids contain typos, such as `feermnting_alcohol` and `fermneting_wine` in `DecayModifiers.json`. Reference them exactly as the game spells them.

### Templates can carry flags you don't want
A template copies **every** field. For example, `cabbage_cropfield` has `"isDefault": true`, so a cropfield templated on it would skip its research unlock. Only template when you want the whole model. Otherwise write the full model and let `Test-Mods.ps1` warn about missing fields.

## Reference values

`Resources\Resource Categories.txt` in StreamingAssets explains the resource category bit flags. `Stockpile\ResourceGroups.json` lists the valid `storableResourceGroups`. `Map\VoxelTypes.json` lists the terrain ids used by `growsOn`.
