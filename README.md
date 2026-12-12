# Frontier Bastion

一款轻量的 2D 塔防 / 基地建造 / 资源采集游戏，面向 macOS（Apple Silicon），使用 Godot 4.7 构建。

## MVP 范围

- 一张手工地图，一个总部，一个哨站。
- 玩家移动，点击资源节点采集木材 / 石头 / 金属。
- 两级墙体与三种防御塔。
- 三种敌人（步行者、快速兵、破墙者）。
- 昼夜阶段切换，带倒计时与暂停。
- 胜利条件：守住 5 波；总部被摧毁则失败。
- 六项科技升级。
- 带版本号的 JSON 存档（v2；v1 存档会迁移哨站位置）。保存玩家位置、波次、暂停状态与节点余量。
- 即时反馈：浮动文字、粒子、音效、屏幕震动。

## 操作

- `WASD` / 方向键：移动角色。
- 左键：采集资源节点、放置已选建筑、修复受损建筑，或让角色移动到该点。
- 选中建筑后按住左键拖动：连续绘制墙体 / 防御塔。
- 右键：取消放置。
- `1`–`6`：选择 移动 / 木墙 / 石墙 / 箭塔 / 炮塔 / 减速塔。
- 右侧边栏放置建造栏与升级面板，不覆盖地图；点击侧栏标签切换“建造 / 升级”。
- 点击升级面板购买六项升级；按 `U` 隐藏/显示升级面板，按 `B` 隐藏/显示建造栏。
- 哨站 3 格范围内的防御塔共享有限塔位：`2 + 哨站容量` 等级。
- `R`：修复最近的受损建筑。
- `Space`：暂停。`Esc`：保存并退出。`F5`：保存。`F9`：读取。

## 运行

```bash
godot --path .
```

纹理在运行时从 `assets/generated/*.png` 加载，因此项目不依赖导入资源。

## 测试

```bash
godot --headless --path . --script res://tests/smoke.gd
```

## 打包 macOS

先安装 Godot 4.7.2 导出模板，然后：

```bash
godot --headless --path . --export-release "macOS" build/FrontierBastion.app
```

`export_presets.cfg` 已包含 macOS 预设；`build/` 已加入 `.gitignore`。已实际导出 `build/FrontierBastion.app`，并用 `--headless --quit-after 300` 验证通过。

## CI

`.github/workflows/smoke.yml` 会在 push / PR 时下载 Godot 4.7.2，并运行 smoke 测试与 300 帧 headless 检查。

## 状态

可玩的 MVP：镜头跟随玩家、昼夜波次、流场战斗、六项升级、哨站塔位、生成的音效、粒子、屏幕震动，以及运行时 PNG 美术。界面为中文，怪物统一从左侧来袭；守住 5 波后进入胜利结算，总部被摧毁则进入失败结算。
