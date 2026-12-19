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
    cd server && exec go run ./cmd/pawmate-server

# Generate the default Blender house, then launch the Godot client.
run:
    tools/client run

# Launch the Godot client directly into the offline demo room.
demo:
    tools/client demo

# Build the debug Android ARM64 APK at build/pawmate-debug.apk.
apk:
    tools/client android

# Build a Linux desktop export (override preset/output with arguments).
desktop preset="Linux" output="pawmate.x86_64":
    tools/client desktop "{{preset}}" "{{output}}"

# Format GDScript with gdformat.
format:
    tools/client format

# Verify GDScript formatting and lint rules.
lint:
    tools/client lint

# Run the headless Godot smoke test.
test:
    tools/client test

# Run the Godot client against a temporary loopback Go server.
integration:
    tools/client integration

# Run every client check in sequence.
check: lint test integration
