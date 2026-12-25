# Interface QA and Component Examples

The home interface and game table sections of the [offline gallery](../../build/screenshots/archipelago/index.html) present shared components in native pages. See [screenshot steps](visual-qa.md) for how to run it.

|Flow|Screenshots|Result|
|---|---|---|
|Building and settings|phone, build, settings, pairing|Top-right actions are preserved, time and weather choices are visible, and the pairing form scrolls independently|
|Sessions|chat, messages|The blank page shows an input hint, long Chinese messages wrap inside bubbles, and the send control is disabled when empty|
|Invitation|invitation, waiting, unavailable|Shows avatars, difficulty, join or cancel, separate from board errors. Invitation and waiting use local samples|
|Game flow|games, tutorial, board, result|Kings is reproducible from tutorial to moves and result; the board fits fully in the phone viewport|
|Other games|shikaku, pipes, atoms|All three boards share the wooden tray and turn info, while numbers and lines keep independent cues|

Provisional score against the refactor document: 87/100. Consistency 23/25, typography 18/20, materials and icons 13/15, interaction feedback 13/15, two-player experience 8/10, mobile 7/10, reuse 5/5. The 90-point target has not yet been confirmed. Gaps include large-text and aspect-ratio coverage on real devices, real two-device waiting and disconnect recovery, and board input latency across devices. The gallery shows only existing pages; the current client has no separate album or diary pages.
