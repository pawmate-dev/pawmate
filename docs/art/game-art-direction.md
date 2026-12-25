# One Shared Game Table

Home interactions are registered by world/interactions.gd, and minigame entries lead to play_page.gd. Reuse the same modal layer so that entering a match never loses the way back. Keep mode and difficulty above the board, show the result and elapsed time at the end, and add avatars to the two-player status.

|Game|Focal point|Secondary cues|
|---|---|---|
|Kings|Crown-shaped pieces with glazed rims|Region borders, crown shapes, and marks|
|Shikaku|Numbers inside regions|Closed borders and area|
|Pipes|Waterways inside grooves|Pipe opening directions and connectivity|
|Atoms|Nodes labeled with counts|Single and double lines|

Use Kings as the complete example: check difficulty selection, invitation, waiting, play, result, and play again in order. Co-op and race follow the existing simultaneous-play rules. A current disconnect transitions to an unavailable state without showing fake reconnection progress. Both clients need matching game rules and invitation formats; mixed-version matches have not been verified.
