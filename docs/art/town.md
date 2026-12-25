# South Bay Town

Walk along the cross street in front of your house to within two metres of a shop door, then tap the floating shop button. When entering a shop interior, only the current shop's roof lifts. Building rules for the residence stay unchanged.

|Place|Purpose|Default position|
|---|---|---|
|Shiomi Diner|Choose a meal for two; ingredients merge into the shared list|West 17 metres|
|Sea Breeze Market|Add ingredients; tap items to mark them bought|East 17 metres|
|Cape Gym|One-minute training timer|West 27 metres|
|Harbor Office|25-minute focus timer|East 27 metres|

Timers persist across modals during the current run of the app and reset after the app closes. The list records bought state for six ingredients, without quantities or payment.

## Furnishing and Relocation

Choose "Arrange Shop Interior" at a shop and use existing tools to place, replace, rotate, or erase furniture on both sides. The central aisle, doors, windows, and exterior walls are fixed. The editor supports undo, cancel, and save. After choosing "Relocate Building", select an empty lot and confirm; the original lot is cleared. Six planned lots sit on both the east and west sides of the residence; the outermost two are 37 metres from the origin.

Old saves prefer to keep existing floors and roads, and occupied lots are skipped. When fewer than four lots are available, only as many shops as fit are generated; regenerate after freeing lots. Default lots are based on the current asset package's coastal flats, so verify foundations and entrances when replacing terrain.

## Two-Player Updates

The server and both clients should be updated together and use the same island assets. Reuse the home version number and offline conflict handling. town is four distinct lot IDs, town:shop:cell indexes interior furniture, and groceries is six binary characters. Older servers cannot accept these new fields. Tests cover invalid positions, duplicate occupancy, blocked aisles, avoidance of old buildings, two-player sync, and offline conflicts.
