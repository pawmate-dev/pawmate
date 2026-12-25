# Design Tokens

The single source of values is client/ui/design/theme/colors.gd. The table below is the review baseline for the current daytime interface.

|Use|Token|Value|
|---|---|---|
|Pages and cards|PAPER, CARD|#f6f1e7, #fffcf5|
|Body text and secondary information|INK, SOFT_BROWN|#35463f, #58655d|
|Primary actions and focus|PRIMARY, FOCUS|#8bcfc7, #286357|
|Input wells and errors|WELL, ERROR|#ede8dc, #a13932|
|Wooden boards and sunlight|WOOD, SUNLIGHT|#c9a27c, #ffe2a8|

Using sRGB relative luminance, INK has contrast ratios of 9.76, 8.89, and 5.64 on CARD, PAPER, and PRIMARY respectively. SOFT_BROWN reaches only 3.45 on PRIMARY, so primary action text uses INK. ERROR reaches 5.93 on PAPER.

Prefer spacing steps of 4, 8, 12, 16, 24, and 32 logical pixels. Standalone tap targets must be at least 44 × 44, focus rings are 2 pixels, fine borders are 1 pixel, standard corner radii do not exceed 7 pixels, and press states are shown with a fill change. Motion should be interruptible and respect reduced-motion settings.
