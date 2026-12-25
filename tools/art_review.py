"""Package only the allowlisted, offline demo captures into a portable review."""

from base64 import b64encode
from pathlib import Path

root = Path("build/screenshots/archipelago")
groups = {
    "山与海": "town 海边小镇 street 沿街店铺 facade0 潮见食堂 facade1 海风超市 facade2 海岬健身房 facade3 港口事务所 interior0 食堂内景 interior1 超市内景 interior2 健身房内景 interior3 事务所内景 reserve 保护林 trail 林中小路 high_water 涨潮 low_water 退潮 island 全岛俯瞰 bay 南湾谷地 cliff 海崖与礁石 lake 湖心岛",
    "小港一日": "port 上午十点半 dusk 日落前 harbor_night 夜航灯 coast 浅水与木栈桥",
    "两个人的家": "house 蓝瓦屋 garden 庭院 inside 进门剖切 living 客厅 pair 双人近景 night 门廊灯 rain 太阳雨 winter 雪天",
    "家园界面": "phone 家园 build 建造 settings 调试设置 pairing 配对 chat 空白会话 messages 长消息 restaurant 食堂 market 超市 gym 健身房 office 事务所 relocate 搬迁 dragged 拖动预览",
    "游戏桌": "games 游戏入口 tutorial 玩法 invitation 收到邀请 waiting 等待加入 board 王冠 result 结算 unavailable 离线 shikaku 数方 arrows 箭头 pipes 水管 snap 连线 atoms 原子 mambo 曼波 mosaic 马赛克",
}
baseline = root.parent / "anime-before/home.png"
if baseline.exists():
    groups["前后对照"] = "../anime-before/home 迁移前 home 本次构建"
else:
    groups["默认视角"] = "home 启动视角"

if (root.parent / "before-shop/games.png").exists():
    groups["本轮对照"] = " ".join(
        f"../before-shop/{name} {label}·改前 {name} {label}·改后"
        for name, label in [("phone", "住宅"), ("street", "街道"), ("island", "林地"), ("trail", "林中视野"), ("games", "小游戏")]
        if (root.parent / f"before-shop/{name}.png").exists()
    )

html = """<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Pawmate · 海岛手记</title>
<style>
body{margin:auto;max-width:1140px;background:#f6f1e7;color:#35463f;padding:4vw;font:16px/1.6 system-ui}
header{color:#286357;letter-spacing:.18em}h1{font:600 clamp(36px,6vw,68px) serif;margin:16px 0}
h2{border-top:1px solid #c8cec3;padding-top:24px;margin-top:52px}
a{display:inline-block;color:#286357;padding:12px 20px 12px 0}
section{display:grid;grid-template-columns:repeat(2,1fr);gap:24px}
.ui{grid-template-columns:repeat(auto-fit,minmax(min(232px,100%),1fr))}
figure{margin:0}figcaption{margin-top:6px}img{width:100%;display:block;border-radius:10px;cursor:zoom-in}
dialog{border:0;padding:0;background:transparent}dialog::backdrop{background:#0c252ae8}
dialog img{width:auto;max-width:90vw;max-height:90vh;cursor:zoom-out}
@media(max-width:650px){section{grid-template-columns:1fr}}
</style><header>PAWMATE　/　海岛手记</header><h1>从山脊到小港</h1>
<p>Godot 离线演示画面　·　选择图片可放大，按 Esc 或点按可返回</p><nav>"""
for i, name in enumerate(groups):
    html += f'<a href="#s{i}">{name}</a>'
html += "</nav>"
for i, (name, items) in enumerate(groups.items()):
    html += f'<h2 id="s{i}">{name}</h2>'
    if i == 3:
        html += "<p>390 × 844 逻辑视口。消息为测试样本</p>"
    if i == 4:
        html += "<p>邀请与等待使用本地测试状态，单人结算由实际落子触发</p>"
    html += '<section class="ui">' if i in (3, 4) else "<section>"
    parts = items.split()
    for path, label in zip(parts[::2], parts[1::2], strict=True):
        data = b64encode((root / f"{path}.png").read_bytes()).decode()
        html += f'<figure><img tabindex="0" role="button" loading="lazy" alt="{label}" src="data:image/png;base64,{data}"><figcaption>{label}</figcaption></figure>'
    html += "</section>"
html += """<dialog aria-label="大图"><img alt=""></dialog><script>
const d=document.querySelector('dialog')
for(const p of document.querySelectorAll('figure img')){
 p.onclick=()=>{d.firstChild.src=p.src;d.firstChild.alt=p.alt;d.showModal()}
 p.onkeydown=e=>{if(['Enter',' '].includes(e.key)){e.preventDefault();p.click()}}
}
d.onclick=()=>d.close()
</script></html>"""
(root / "index.html").write_text(html, encoding="utf-8")
