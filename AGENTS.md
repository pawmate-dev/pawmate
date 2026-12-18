# Pawmate Godot Client Guidelines

These guidelines define the visual language and implementation constraints for
the Pawmate Godot client. Pawmate is a private two-person digital home. Its
interface should feel like a shared hand-made journal: warm, personal, and
slightly imperfect while remaining predictable, readable, accessible, and easy
to operate.

The Flutter client was removed after the Godot migration. The active client
lives under `client/` and uses GDScript, Blender-authored 3D assets, and the Go
server in `server/`.

## Visual language

Use the following design direction for new screens and reusable components:

```text
Pawmate Hand-drawn Home Journal
warm / intimate / doodled / paper-based / calm / lightly imperfect
```

The hand-drawn character comes from paper surfaces, ink outlines, restrained
crayon accents, stickers, and stable organic geometry. Do not make the UI look
random or unfinished. Decoration must support navigation and emotional tone,
never obscure content or actions.

## Island art direction

The island is a hand-sculpted clay diorama viewed through a portrait
orthographic camera. Pair the dimensional world with the hand-drawn paper
controls described above. Keep silhouettes readable at walking distance
and at the widest island view.

- Use smooth normals, rounded edges, matte surfaces and soft warm bounce
  light. Reserve crisp seams for construction details such as floorboards,
  roof tiles and window frames. Avoid glossy plastic and visible triangle
  facets on characters and plants.
- Keep daylight colors light and slightly desaturated for phone displays.
  Use meadow grass `#b0bd72`, sage `#80a575`, teal pine `#599486`, honey
  maple `#ebbb58`, ochre paths `#ce9360` and terracotta tiles `#cb7059`.
  Keep darker accents for hair, eyes and small details. Preserve the paper
  UI palette independently of world lighting.
- Give each companion a large rounded head, simple expressive eyes, short
  limbs and one recognizable accessory. Animate the head, shoulders and
  hips from actual travel. Use a soft contact shadow anchored to the feet.
- Sculpt each tree crown as a single flowing, asymmetric surface. Vary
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

Centralize these values in the Godot design system (`client/ui/journal.gd`,
`client/ui/crayon.gd`). Do not scatter equivalent color or spacing literals
through feature scripts.

### Color tokens

```gdscript
const PAPER = Color("#fff8e7")
const INK = Color("#3c3530")
const BROWN = Color("#8b7666")
const ROSE = Color("#e98b8b")
const LAVENDER = Color("#a99bd6")
const MINT = Color("#9bc7b0")
const SUN = Color("#f3c969")
const SKY = Color("#9dc6d8")
const CARD = Color("#fffcf3")
```

- Use `PAPER` as the primary application surface and `INK` instead of pure
  black for primary text and line work.
- Use one or two accent colors per screen. Feature colors are semantic accents,
  not replacement themes.
- Use low-saturation semantic colors for success, warning, and error states.
- Maintain WCAG AA contrast for body text, controls, and error messages.
- Never use an accent color as the only indication of state.

### Geometry and elevation tokens

- Standard outline width: `2.0`; emphasis outline width: `3.0` logical pixels.
- Use organic rounded rectangles with small, bounded radius variation rather
  than unrelated shapes per widget.
- Use short, low-opacity, slightly offset shadows instead of heavy elevation.
  Shadows should suggest paper separation, not depth-heavy cards.
- Use a consistent spacing scale (for example 4, 8, 12, 16, 24, 32 logical
  pixels) and preserve a minimum 44x44 logical-pixel touch target.

## Client architecture

```text
client/
  main.gd            root controller, navigation, modals, lifecycle
  core/              API transport, session/outbox state, encrypted vault
  ui/                design-system helpers, crayon/painter components, chat
  world/             3D room, characters, joystick, custom GLB loading
  tests/             headless smoke and loopback integration drivers
tools/
  client             development/export/format/test command wrapper
assets/
  clay.py            Blender source for replaceable island models
```

- Keep networking, credentials, message delivery, and session state in
  `client/core/`; UI scripts compose helpers from `client/ui/` and must not
  reach into transport details directly.
- Business UI stays native Godot Control nodes. Text, controls, chat bubbles,
  and errors must never be baked into images or 3D meshes.
- Reuse the shared paper/card/button/field/icon factories in
  `client/ui/journal.gd`; avoid one-off cards, buttons, fields, or borders.
- Components must expose accessible labels/tooltips, keyboard/focus behavior,
  and minimum touch targets.
- The house is true 3D rendered with an orthographic camera. Interactions open
  native paper modals over the paused room; keep the bottom navigation bar
  removed and keep top-right quick actions.

## Stable hand-drawn rendering

### Crayon and oil-pastel icon language

This is a core Pawmate visual requirement: icon strokes should have visible
pigment grain, bounded hand-drawn jitter or irregular pressure overdraw, with
slightly rough or intermittently broken edges. Simulate crayon or oil pastel
catching on paper for a casual, warm, handmade feel. Do not substitute clean
uniform vector outlines or blurry noise for this texture. Silhouettes must
remain recognizable and actions must retain readable native text labels.

- Implement line icons and paper details with `client/ui/crayon.gd` and Godot
  `_draw()` painters. Keep the fixed-seed stroke algorithm deterministic across
  rebuilds, screenshots, and tests.
- Never generate a new random shape or seed in `_draw`/`_process` from frame
  state; derive seeds from widget identity or symbol order.
- Do not commit generated PNG/WebP renders to GitHub. Default 3D models and
  artwork are generated from scripts or description; `tools/**/*.py` and
  generated `client/world/*.glb` files stay ignored.
- Keep decorative geometry lightweight and prefer procedural low-contrast
  paper detail over full-screen high-resolution textures.
- Material/Godot primitives may provide behavior, but their visual styling must
  be adapted through the Pawmate theme and hand-drawn components.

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
content: primary paper/card surface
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

Motion may suggest paper unfolding, a button settling, a sticker wobbling, or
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
- [ ] Hand-drawn geometry is stable across rebuilds and fixed-seed redraws.
- [ ] Decorative elements do not reduce readability or touch targets.
- [ ] Loading, empty, error, and success states are designed.
- [ ] Text remains readable with larger accessibility sizes and the Android
      soft keyboard.
- [ ] Icons and controls have semantic labels.
- [ ] `tools/client format`, `tools/client lint`, `tools/client test` and
      `tools/client integration` pass.
- [ ] Before/after screenshots or a short recording are included for meaningful
      visual changes.
