# Island Visual QA

Run `nix develop -c tools/client review` from the repository root and open the [local gallery](../../build/screenshots/archipelago/index.html). Screenshots come from client/tests/art_preview.gd. The gallery and PNGs are generated locally and are not committed to version control. The clock is frozen for screenshots, using the demo home with continuous animations off. Actual window size depends on the desktop window manager; phone pages are additionally rendered at a 390 × 844 viewport.

|Area|Screenshot names|Observations this round|
|---|---|---|
|Landforms|island, cliff, bay, lake|Ridges and valley floor read separately, outer steep slopes descend to reefs, and lowlands remain on the south side. The lake island outline has been adjusted, though a regular radial pattern remains near the shore|
|Home|home, phone, garden, house, inside, living, pair|The front-door awning direction is corrected; cutaways reveal two-person bedding, cups, and rugs. The default phone view centers on the residence|
|Sea|port, coast, dusk, harbor_night|Glints weaken with the day-night cycle; breakwaters and the lighthouse silhouette remain legible. Distant sea color patches are fairly even|
|Weather|rain, night, winter|Sunshowers keep bright surfaces, the porch has localized warm light at night, and winter switches to snow cover and leafless trees|
|Interaction|build, pairing, settings, chat, etc.|See [interface QA](ui-visual-qa.md)|

## Engineering Verification

Run assets, format, lint, test, integration, review, and android in the Nix environment. Godot 4.7.2, desktop OpenGL Compatibility, Intel Iris Xe. Loopback tests use an isolated database and port, covering legacy, catalog, and QUIC. Terrain tests cover triangles on both sides of the main-island mesh, angular seams, shore seabed, summits, lake island, and walking constraints. Weather tests cover automatic restoration, sunshowers, and low-end heavy rain.

## Self-Assessment and Limitations

Using the weights in the refactor document, the desktop visuals score a provisional 86/100: composition 9/10, models 21/25, materials 13/15, light and color 14/15, water and environment 13/15, characters 7/8, interface 6/7, engineering 3/5. Scores are a development self-assessment. Priorities for improvement are the ground transition from mountain foot to harbor, indoor furnishing density, and mobile performance verification.

Frame rate, heat, soft keyboard, and cross-version two-device save migration have not been tested on Android hardware. Loopback tests cover test data only. Before rebuilding a shared island, keep the old package and saves and check that existing buildings land correctly on new slopes.
