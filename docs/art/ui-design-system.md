# 组件与迁移清单

以 client/ui/design/ 的共享工厂和主题为入口。保留现有 Clay 类名使调用方兼容。新增内容先选用已有组件，只有视觉状态需要独立复用时才新增类型。

|层级|实现|截图示例|
|---|---|---|
|页面与弹窗|ClayScaffold、ClayPopup|pairing、settings|
|卡片、主次按钮、图标|ClayCard、ClayButton、ClayIconButton|games、invitation、phone|
|输入与会话|ClayTextField、ChatComposer、ChatMessageBubble|chat、messages|
|游戏状态|game_status.gd、CoupleHeaderAvatars|waiting、unavailable、result|
|教学与棋盘|puzzle_tutorial.gd、difficulty_slider.gd、puzzle_board.gd|tutorial、board、pipes|

通过 tools/client review 生成的本地图集查看组件在实际页面中的组合。状态数据由 core 提供，UI 不直接读写传输层。页面切换应恢复焦点和暂停状态。长消息、离线状态与小游戏结算需要保留清晰的退出路径。
