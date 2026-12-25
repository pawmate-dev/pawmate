# Terrain, Water Level, and Weather

The landforms reference [the Japanese Ministry of the Environment's description of the Ise-Shima coast](https://www.env.go.jp/nature/nationalparks/list/ise-shima/feature/), alternating open rocky shores, low bays, and mountain ridges within a short distance. The island shape is original procedural terrain, preserving the inland lake, lake island, southern residence, and pier from the old map. No Japanese survey data was imported, and no geological evolution is simulated.

## Generated values for this version

Read from 512 rays in the default world.pwi, each with inner and outer radii and 97 heights. Summing triangle area differences between adjacent rays and excluding the inland lake gives a main-island horizontal projection of about 0.325 square kilometers, not counting the lake island, intertidal zone, or built structures.

|Location|Metric parameter|
|---|---|
|Residence|Keep flat ground within 22 metres of the origin, blending into hills out to 81 metres|
|South pier|The shoreline crosses z = 15; the seabed drops 0.38 metres per metre near the pier|
|Main island|Six oblique mountain groups are layered with gullies, low hills, and coastal slopes; the highest sampled point is 111.41 metres|
|Outer shore|Grassland edges sample from 0 to 3.67 metres, and steep seaside slopes rise further inward|
|Sea surface|Average height −0.66 metres, four tidal amplitudes summing to 0.32 metres, plus short-period waves|

Heights use the game datum, and surface vertices sit 8 centimetres below standing height. The main island's radial mesh is selected by actual shoreline chord length, and foot height is found by intersecting rendered triangles. The lake island uses the same analytic function to sample its mesh and walking height, retaining an activity radius of 24.6 metres, with the projecting sandbar treated as shore scenery. Old and new terrain heights differ, so both players in an online session should load the same asset package.

## Environment state

climate.gd handles weather and humidity; daylight.gd handles sunlight, sky, and lighting. Shared shading parameters live in atmosphere.gdshaderinc. Humidity decays gradually after rain stops. When zooming out, tree models switch at factors 0.14 and 0.18 to avoid repeated switching. Reduced-motion mode freezes the shared animation clock.

Debug builds can set the hour and weather separately in Settings under "Home Preview · Debug"; choosing "Follow System" restores them. A debug time selection produces a second offset relative to system time, shared by lighting, weather, and tide. The ocean tide updates every second on the UTC timeline, at the same rate as reality. Choosing follow-system clears the offset. Previews are not written to shared saves. The screenshot tool uses a fixed tide, with separate low- and high-tide comparisons from the same camera position. The lake is independent of ocean tide. Harbor reflections use a local texture; water and rain patterns are visual approximations.

On sunny spring and summer days, courtyard butterflies appear in close views; summer nights switch to seven batched fireflies. They hide while editing, indoors, during rain, and in long views. On mobile devices with 6 GiB of memory or less, unknown memory information, or no more than 4 logical cores, particle counts drop to 55% of normal, and tree-switch thresholds become 0.21 and 0.27. These thresholds are initial settings and still need on-device measurement.

## Beaches and Native Forest

[Page 2 of the Japan Port Association beach design material](https://www.phaj.or.jp/book/20240415/1/07/p1430-1431.pdf#page=2) shows foreshore slope data for Miyazaki, Niigata, Kanazawa, and Sakata mostly between 0.06 and 0.15. Ordinary sandy shores use 0.066 to 0.102, varying by bearing, with the outermost profile row extending to 18 metres. When the still-water level changes by 0.6 metres, a straight sandy shoreline shifts horizontally by about 5.9 to 9.1 metres. That value is derived from the profile; the game has no real-time sediment transport. Walking range is fixed at 0.60 metres below the relative shore edge, allowing shallow wading at high tide while avoiding wave-by-wave collision jitter.

[The Kyushu Regional Forest Office's description of the Aya Town lucidophyllous forest](https://www.rinya.maff.go.jp/kyusyu/aya/syouyoujyurin.html) describes a mixed forest dominated by deep-green evergreen broadleaf trees about 20 to 30 metres tall. The island keeps trees of varied ages and understory, spaced at six metres with stable offsets, forming an oval reserve of about 1.74 hectares. Canopies are modeled as clusters of branches; species and heights are artistic approximations. Leave a planting buffer of about 2.4 metres on each side of paths. While walking, foreground canopies clear the sight line while trunk collision stays unchanged. The reserve restricts new construction through build tools; existing saves are not forcibly cleared.
