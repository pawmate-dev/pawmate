# Materials and Lighting

|Source|Implementation|Checkpoint|
|---|---|---|
|Blender vertex colors|assets.gd and clay.gdshader|Imported colors are interpreted as linear, and the Compatibility renderer converts only once. Keep custom materials with textures|
|Procedural meshes|Finish enum in sculpt.gd|UV2.x identifies wood, paving, cloth, metal, lamps, shore rock, grass, and drips. When adding categories, also check the IDs in shaders|
|Furniture and characters|finish_slot|Tables, soft furnishings, planters, characters, and stones are handled separately; their IDs are independent of Finish|
|Ground and plants|meadow and plant|Blend rock color by slope; close-up brushwork fades with pixel footprint. Wind moves only canopies and twigs|
|Windows|pane.gdshader|Separate translucent layer, keeping transparent glass out of whole-wall shadows|
|Water|water.gd and water.gdshader|Depth, glints, foam, and reflections share the shoreline; check the pier at high tide and reefs at low tide|

Keep layered shadow and sunlit faces, separating neighboring objects with eave shadows, window-frame seams, and rim colors. Night lighting brightens locally and avoids tinting the whole island yellow. Check the same camera position in sunny weather, sunshowers, and at night.
