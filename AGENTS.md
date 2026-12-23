# Pawmate Godot Client Guidelines

These guidelines define the visual language and implementation constraints for
the Pawmate Godot client. Pawmate is a private two-person digital home. Its
interface should feel like part of the shared island, warm, personal, and
slightly imperfect while remaining predictable, readable, accessible, and easy
to operate.

The Flutter client was removed after the Godot migration. The active client
lives under `client/` and uses GDScript, Blender-authored 3D assets, and the Go
server in `server/`.

## Visual language

Use the approved Japanese coastal animation direction in
`docs/art/art-direction.md` and the native component rules in
`docs/art/ui-design-system.md`. Keep the legacy Clay class and package names
compatible. Use porcelain surfaces, linen backgrounds, deep green ink and
sea-glass actions. Give fields recessed wells and keyboard focus a visible
ring. Keep text, controls and status feedback native.

## Island art direction

Use a portrait orthographic camera. Keep silhouettes readable at walking
distance and at the widest island view. Check `docs/art/environment.md` and
`docs/art/materials.md` before changing the terrain or surface conventions.

- Separate sun and shade with controlled bands and cool, soft contact shadows.
  Use blue-grey roof tiles, pale siding and restrained timber detail. Keep
  plaster matte and reserve fine highlights for glass, metal and water.
- Place sheltered beaches and hard rocky capes at different heights. Sample
  walkable ground from the rendered relief. Preserve the starting landing,
  footprint and shared tide datum. Check low and high water.
- Give each companion a large rounded head, simple expressive eyes, short
  limbs and one recognizable accessory. Animate the head, shoulders and
  hips from actual travel. Use a soft contact shadow anchored to the feet.
- Build the crown from tapered boughs and layered leaf fans. Vary
  silhouette, proportions and orientation with a stable per-tree seed.
  Keep variation separate from terrain placement and physics. Both devices
  must see the same grove even after a model replacement. Keep seasonal
  color changes separate from shape variation.
- Derive roofs from the editable footprint. Show the complete house outside
  and reveal the player inside. Lower only foreground visuals. Keep wall
  shadows at full height and collision shapes fixed across the threshold,
  camera rotation and editing. Manual framing takes priority over follow
  until walking resumes. Check near and far zoom for camera stepping.
- Maintain the Blender source in `assets/clay.py` and generate the GLBs and
  archive with `tools/client assets`. Keep generated binaries under `build/`.
  Debug Android exports bundle the archive for offline previews. Self-hosted
  servers can point `PAWMATE_WORLD` at the generated `build/clay/` directory.
  Preserve the slot names, metre scale, pivots and the linear vertex colors.
  Batch repeated scenery with MultiMesh and verify front-door views from
  both sides along with a wide shot of the island.

## Design tokens

Keep colors and surface styles in `client/ui/design/theme/colors.gd`.
Use the shared theme and spacing helpers across screens.

### Color tokens

Follow `docs/art/design-tokens.md`. Use PAPER and CARD for reading surfaces,
INK for text, PRIMARY for actions and ERROR with a label for failures. Keep
the UI palette independent of the world lighting. Maintain WCAG AA contrast
and never use an accent color as the only indication of state.

### Geometry and elevation tokens

- Use flat paper surfaces, a thin outline and a 2px keyboard focus ring.
  Use ink icons and a fill change on press. Avoid raised rims and sculpted buttons.
- Use a consistent spacing scale (for example 4, 8, 12, 16, 24, 32 logical
  pixels) and preserve a minimum 44x44 logical-pixel touch target.

## Client architecture

```text
client/
  main.gd            root controller, navigation, modals, lifecycle
  core/              API transport, session/outbox state, encrypted vault
  ui/                design-system helpers, native components, chat
  world/             3D room, characters, joystick, custom GLB loading
  tests/             headless smoke and loopback integration drivers
tools/
  client             development/export/format/test command wrapper
assets/
  icons.py           Blender source for UI miniatures
  clay.py            Blender source for replaceable island models
```

- Keep networking, credentials, message delivery, and session state in
  `client/core/`; UI scripts compose helpers from `client/ui/` and must not
  reach into transport details directly.
- Business UI stays native Godot Control nodes. Text, controls, chat bubbles,
  and errors must never be baked into images or 3D meshes.
- Reuse the shared card/button/field/icon factories in
  `client/ui/design/`; avoid one-off cards, buttons, fields, or borders.
- Components must expose accessible labels/tooltips, keyboard/focus behavior,
  and minimum touch targets.
- The house is true 3D rendered with an orthographic camera. Interactions open
  native modals over the paused room; keep the bottom navigation bar
  removed and keep top-right quick actions.

## World interactions and artwork

- Start on the island with or without a session. The mailbox opens pairing,
  recovery and device access in the existing modal stack.
- Register object actions in `client/world/interactions.gd`. Activate single
  actions directly. For multiple actions, place a vertical native menu over
  the camera-facing anchor, follow zoom and recheck distance on selection.
- Draw native UI symbols in `client/ui/design/icons/clay_icon.gd`. Generate world assets with `tools/client assets`. Keep source scripts under
  `assets/` and generated PNG, GLB and preview archives out of Git.
- Keep all artwork deterministic across redraws. Give icon buttons accessible
  names, localized tooltips and at least a 44px target.

## GDScript standards

- Format every `.gd` file with `gdformat` and keep `gdlint` clean. Run
  `tools/client format` and `tools/client lint` inside `nix develop`.
- Write detailed comments: document the purpose of each script, grouped state,
  and each non-trivial function at the declaration with `##` doc comments.
  Explain invariants, failure modes, and offline/security reasoning, not just
  restate the code.
- Keep secrets and private content out of logs. Validate server URLs before
  requests, normalize self-hosted addresses, and keep tokens in platform
  secure storage via `client/core/vault.gd`.
- Treat custom GLB rooms as untrusted input: verify size, digest, GLB 2.0
  header/chunks, node count, and reject external URI references in
  `client/world/assets.gd`.
- Offline behavior matters: preserve draft/outbox/partner position, allow
  local game and movement, and verify against a loopback server with an
  isolated temporary database/port.

## Typography

Use two type roles:

- Display role: an appropriately licensed hand-written or rounded font for
  titles, empty states, and short sticker labels.
- Reading role: a clear Chinese-capable sans-serif font for chat, recipes,
  learning content, form labels, errors, and all substantial body text.
  The default Godot theme uses a system font fallback list covering Latin and
  Simplified Chinese.

Use a monospace face for server URLs, invitation codes, and other technical
values when it improves copying and scanning. Never use a decorative font as the
only presentation of an important instruction or error.

## Page composition

Pages should feel like rooms in one shared home while retaining conventional
information architecture:

```text
header: title + optional small illustration or couple status
content: primary reading surface
navigation: stable, labeled, easy to reach
decoration: restrained stickers, tape, doodles, or notes
```

Suggested thematic metaphors are optional and must not replace labels:

```text
chat            living room / message wall
recipes         kitchen notes
language        shared desk / flash cards
games           play corner
backup          storage box / folder
```

## Motion and interaction

Use Godot tween/animation primitives for short, purposeful feedback:

- micro-interaction: 120–180 ms;
- page transition: 220–300 ms;
- celebratory pairing or milestone animation: 600–900 ms.

Motion may suggest a button settling, a miniature wobbling, or
two pieces joining. Keep animations subtle, interruptible, and non-blocking.
Provide an equivalent static state when animations are reduced. Do not use
motion as the only way to communicate success, failure, or progress.

## Onboarding and private data

The server URL, invitation code, access token, chat content, media, exports, and
backups are sensitive in different ways:

- validate and normalize server URLs before requests;
- never log authorization headers, invitation links, or private content;
- keep technical values selectable and easy to copy;
- show clear loading, unreachable-server, incompatible-version, invalid-input,
  expired-invitation, and success states;
- store authentication tokens only in platform secure storage;
- do not enable production cleartext HTTP merely to simplify local development.

## Accessibility and localization

- Every icon-only control needs a semantic label and tooltip where appropriate.
- Preserve logical reading order and support text scaling without clipping.
- Do not encode meaning with color alone; pair color with text, iconography, or
  shape.
- Keep body text readable at large accessibility text scales.
- Route all user-facing Godot copy, validation feedback, accessibility names,
  and tooltips through `client/ui/en.json` and `client/ui/zh.json`. Chinese
  sentence endings must not use terminal Chinese punctuation such as `。`,
  `！`, or `？`; keep UI copy concise and natural.
- Never hard-code user-facing text into painters, image assets, or 3D models.

## Review checklist

For a visual Godot change, reviewers should check:

- [ ] The screen uses shared Pawmate components and design tokens.
- [ ] Island geometry is stable across rebuilds and fixed-seed redraws.
- [ ] Decorative elements do not reduce readability or touch targets.
- [ ] Loading, empty, error, and success states are designed.
- [ ] Text remains readable with larger accessibility sizes and the Android
      soft keyboard.
- [ ] Icons and controls have semantic labels.
- [ ] `tools/client format`, `tools/client lint`, `tools/client test` and
      `tools/client integration` pass.
- [ ] Run `tools/client review` for the world and UI gallery in a graphical session.
- [ ] Before/after screenshots or a short recording are included for meaningful
      visual changes.

## Git commits

- Commit each complete, independently reviewable change as soon as it is
  verified. Keep commits small and exclude unrelated worktree changes.
- Before committing, check that the subject follows `type(scope): description`.
  Always include a lowercase scope naming the affected module. Use a concise
  English imperative starting with a lowercase verb and no trailing period.
- Choose the type by purpose, for example `feat(games): import puzzle boards`,
  `fix(forest): preserve tree height` or `test(sync): verify shared rounds`.
