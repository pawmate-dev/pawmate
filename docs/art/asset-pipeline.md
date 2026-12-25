# Build and Update

Run the following commands from the repository root. You need the Nix project environment; screenshots require a working graphical session.

```sh
nix develop -c tools/client assets
nix develop -c tools/client demo
nix develop -c tools/client review
nix develop -c tools/client android
```

1. Edit models or the landscape in assets/clay.py; icons are rendered by assets/icons.py. Preserve metre units, origins, slot names, and linear vertex colors. Use independent random seeds for geometry changes so tree and obstacle positions do not move.
2. assets generates the GLBs, world.pwi, manifest.json, and build/clay.zip under build/clay/. Generated files stay local. The client keeps verifying digests, sizes, GLB chunks, nodes, and external URIs.
3. demo loads the local package. review uses an isolated test directory and generates build/screenshots/archipelago/index.html. Historical screenshots are included for comparison only when they exist locally.
4. Android debug exports embed the offline package. A self-hosted deployment should publish the entire generated directory as one version and point PAWMATE_WORLD at that directory. Back up the old directory first, and restore it together with the manifest when rolling back. Verify that both sides enter the same terrain before building from a save.
