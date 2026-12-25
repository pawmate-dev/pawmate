# Local development entry points for Pawmate.
# Run inside `nix develop`, or prefix with `nix develop --command just ...`.
# Environment overrides (for example PAWMATE_PORT / PAWMATE_DATABASE_PATH)
# are passed through to the server unchanged.

set shell := ["bash", "-euo", "pipefail", "-c"]

# List all available recipes.
default:
    @just --list

# Start the local Go server on :8080 with the development database.
server:
    if [[ -z "${PAWMATE_WORLD:-}" && ! -f build/clay/world.pwi ]]; then tools/client assets; fi
    export PAWMATE_WORLD="${PAWMATE_WORLD:-$PWD/build/clay}" && cd server && exec go run ./cmd/pawmate-server

# Generate the default Blender house, then launch the Godot client.
run:
    tools/client run

# Launch the Godot client directly into the offline demo room.
demo:
    tools/client demo

# Build the debug Android ARM64 APK at build/pawmate-debug.apk.
apk:
    tools/client android

# Build a Linux desktop release (override preset/output with arguments).
desktop preset="Linux" output="pawmate.x86_64":
    tools/client desktop "{{preset}}" "{{output}}"

# Build the offline Linux debug client with time and weather controls.
desktop-debug:
    tools/client desktop-debug

# Format all maintained source languages in place.
format: format-shell format-gdscript format-shader format-go format-python

# Check source formatting and static analysis without rewriting files.
lint: lint-shell lint-gdscript lint-shader lint-go lint-python

# Run all linters, syntax checks, server tests and Godot tests.
check: lint check-shell check-python check-go check-gdscript

# Discover shell scripts under tools, including extensionless Bash entry points.
format-shell:
    shfmt -i 2 -ci -w tools

lint-shell:
    shfmt -i 2 -ci -d tools
    shfmt -f=0 tools | xargs -0 shellcheck

check-shell: lint-shell
    shfmt -f=0 tools | xargs -0 -n 1 bash -n

format-gdscript:
    tools/client format

lint-gdscript:
    tools/client lint

format-shader:
    find client -type f \( -name '*.gdshader' -o -name '*.gdshaderinc' \) -print0 | xargs -0 clang-format -i

lint-shader:
    find client -type f \( -name '*.gdshader' -o -name '*.gdshaderinc' \) -print0 | xargs -0 clang-format --dry-run --Werror

check-gdscript: lint-gdscript test integration

format-go:
    gofmt -w server

lint-go:
    files="$(gofmt -l server)"; if [[ -n "$files" ]]; then printf '%s\n' "$files"; exit 1; fi
    tools/realtime lint

check-go: lint-go
    go -C server test ./...

format-python:
    ruff check --select I --fix assets
    ruff format assets

lint-python:
    ruff format --check assets
    ruff check assets

# Compile without importing Blender modules or writing into assets/.
check-python: lint-python
    python3 -X pycache_prefix=build/pycache -m compileall -q assets

# Run the headless Godot smoke test.
test:
    tools/client test

# Run the Godot client against a temporary loopback Go server.
integration:
    tools/client integration
