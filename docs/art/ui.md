# Interface on the Island

Keep Godot Control nodes, top-right quick actions, modals over a paused scene, and the existing back stack. Pages should feel like an open, pale notebook. Leave visual focus to the partner, messages, board, and current action.

- Titles use rounded display lettering; body text uses a system sans-serif font with Chinese fallback. Server addresses and codes must be selectable and copyable.
- Tool icons and default avatars are drawn by clay_icon.gd inside native controls, using flat line art, pale fills, and thin borders. User photos take priority over default avatars. Text, badge counts, errors, and action hints are rendered separately. Icon buttons provide localized semantic names.
- Maintain all product copy in both client/ui/en.json and zh.json. Simplified Chinese omits terminal punctuation. When font size increases, prefer wrapping and vertical scrolling.
- Chat messages are distinguished by left/right position, pale bubbles, and receipts. Game state is expressed with participant avatars, mode, difficulty, status text, and available actions.

[Component table](ui-design-system.md) · [Colors and sizes](design-tokens.md) · [Games](game-art-direction.md) · [Screenshot QA](ui-visual-qa.md)
