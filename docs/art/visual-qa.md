# 岛屿视觉验收

在仓库根目录执行 `nix develop -c tools/client review`，打开 [本地图集](../../build/screenshots/archipelago/index.html)。截图源为 client/tests/art_preview.gd。图集与 PNG 由本机生成，不提交到版本库。截图时冻结时钟，使用演示家园并关闭持续动画。实际窗口尺寸受桌面窗口管理器影响，手机页面另以 390 × 844 视口渲染。

|检查区域|截图名|本轮观察|
|---|---|---|
|地貌|island、cliff、bay、lake|山脊与谷底分开，外海陡坡落到礁石，南侧保留低地。湖心岛轮廓已调整，近岸仍有规则的径向分布|
|家园|home、phone、garden、house、inside、living、pair|前门雨棚方向已修正，剖切后可见双人寝具、杯子与地毯。手机默认视角以住宅为主|
|海水|port、coast、dusk、harbor_night|碎光随昼夜减弱，堤岸与灯塔轮廓可辨。远海色块较均匀|
|天气|rain、night、winter|太阳雨保留亮面，夜晚门廊有局部暖光，冬季切换积雪与落叶树|
|交互|build、pairing、settings、chat 等|见 [界面验收](ui-visual-qa.md)|

## 工程核验

在 Nix 环境运行 assets、format、lint、test、integration、review 和 android。Godot 4.7.2，桌面 OpenGL Compatibility，Intel Iris Xe。回环测试使用隔离数据库与端口，覆盖 legacy、catalog 和 QUIC。地形测试覆盖主岛网格两侧三角形、角度接缝、岸边海床、山顶、湖心岛和步行约束。天气测试覆盖自动恢复、太阳雨和低配暴雨。

## 自评与限制

按重构文档的权重，桌面画面暂评 86/100。构图 9/10，模型 21/25，材质 13/15，光色 14/15，水与环境 13/15，角色 7/8，界面 6/7，工程 3/5。分数为开发自评。进一步提升重点是山脚到港湾的地表过渡、室内陈设密度与移动端性能验证。

当前未测安卓真机帧率、发热、软键盘和跨版本双机存档迁移。回环测试仅覆盖测试数据。重建共享岛屿前须保留旧包和存档，核对已有建筑在新坡面上的落点。
