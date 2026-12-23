# 设计变量

唯一取值来源为 client/ui/design/theme/colors.gd。以下是本次日间界面的复核基准。

|用途|变量|色值|
|---|---|---|
|页面与卡片|PAPER、CARD|#f6f1e7、#fffcf5|
|正文与次要信息|INK、SOFT_BROWN|#35463f、#58655d|
|主操作与焦点|PRIMARY、FOCUS|#8bcfc7、#286357|
|输入槽与错误|WELL、ERROR|#ede8dc、#a13932|
|木棋托与阳光|WOOD、SUNLIGHT|#c9a27c、#ffe2a8|

按 sRGB 相对亮度计算，INK 在 CARD、PAPER、PRIMARY 上的对比度分别为 9.76、8.89、5.64。SOFT_BROWN 在 PRIMARY 上只有 3.45，主操作正文使用 INK。错误色在 PAPER 上为 5.93。

间隔优先使用 4、8、12、16、24、32 逻辑像素。独立点击目标至少 44 × 44，焦点环 2 像素，细边框 1 像素，常规圆角不超过 7 像素，按下用填色变化表示。动效应能中断且遵守减少动态效果设置。
