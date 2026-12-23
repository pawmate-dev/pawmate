# 构建与更新

在仓库根目录运行以下命令。需要 Nix 项目环境，截图需要可用的图形会话。

```sh
nix develop -c tools/client assets
nix develop -c tools/client demo
nix develop -c tools/client review
nix develop -c tools/client android
```

1. 修改 assets/clay.py 中的模型或 landscape，图标由 assets/icons.py 渲染。保留米制单位、原点、槽位名称与线性顶点色。几何变化使用独立的随机种子，避免改变树木与障碍物位置。
2. assets 生成 build/clay/ 的 GLB、world.pwi、manifest.json 和 build/clay.zip。生成文件留在本地。客户端继续验证摘要、大小、GLB 块、节点和外部 URI。
3. demo 加载本地包。review 使用隔离的测试目录，生成 build/screenshots/archipelago/index.html。历史截图仅在本机存在时加入对照。
4. Android 调试导出内嵌离线包。自托管部署应将整个生成目录作为同一版本发布，PAWMATE_WORLD 指向该目录。先备份旧目录，回退时连同清单一并恢复。验证双方进入同一地形后再使用存档建造。
