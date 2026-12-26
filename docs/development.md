# Development environment

## Nix (Linux and macOS)

The default workflow uses the pinned Nix development shell:

```sh
nix develop
just list
tools/client test
```

## mise (Windows)

Windows developers can use [mise](https://mise.jdx.dev/) instead of Nix. Install
mise in PowerShell, then open a new terminal:

```powershell
irm https://mise.run/powershell | iex
cd path\to\pawmate
mise trust
mise install
mise run import
```

`mise.toml` declares the same major toolchain as the Nix shell: Go 1.26,
Python 3.14, Godot 4.7.2, uv, just, formatters and linters. The Python tools
(`gdtoolkit`, `clang-format`) are installed into isolated environments by uv.

Common tasks are available without Bash:

```powershell
mise run import       # godot --headless --path client --import --quit
mise run server       # go -C server run ./cmd/pawmate-server
mise run server-test  # go -C server test ./...
mise run smoke        # headless Godot smoke test
```

Notes for Windows:

- `mise.toml` manages tools only; `justfile` and `tools/client` are Bash
  scripts. Run those through Git Bash or WSL when you need their full
  format/lint/export commands.
- Blender asset generation, Android builds, desktop exports and native
  realtime bridge builds still need their platform SDKs installed separately.
- `mise exec -- <command>` works in shells where activation has not been set up.
