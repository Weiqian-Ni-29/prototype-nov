# 《明日欠收》的立体场景

交互地图采用 37° 正交斜俯视。点「全景」可以看整章，拖动或用方向键平移，滚轮缩放，空格回到邮差身边。点击冒汽的齿轮或发光的钟塔会触发局部声效。剧情按原有十四段旅途推进，到站后仍用手绘插画讲故事。

## 重建模型

提交到 [game/assets/sculta](../game/assets/sculta/) 的 GLB 已含几何体与动作，直接用 Godot 4.7.2 导入即可。需要改模型时，在仓库根目录使用 Node.js 24 和 [Sculta 0.4.6](https://github.com/wrong-nebula/sculta/tree/ad920b892b0e4db71b7876c4367418a1d02ffeca)。首次准备工具可执行下列命令。已有其他检出目录也可以设置环境变量 `SCULTA_DIR` 指向它。

```powershell
git clone https://github.com/wrong-nebula/sculta.git .local-tools/sculta
git -C .local-tools/sculta checkout --detach ad920b892b0e4db71b7876c4367418a1d02ffeca
```

按顺序执行以下命令。构建只用上游仓库自带的 Rust WebAssembly 模块和 Node.js 标准库。无需安装 npm 包或 Rust 编译器。

```powershell
node tools/build_sculta.mjs
node tools/animate_sculta.mjs
godot_console --headless --path game --import
```

- [build_sculta.mjs](../tools/build_sculta.mjs) 用 Sculta 的实体、截面、旋转面、管道和齿轮构建模型。模型的上方为 +Z，朝前为 −Y。每个可动部件围绕自己的局部原点建模。
- [sculta_mesh.mjs](../tools/sculta_mesh.mjs) 通过上游 `exportMesh` 编译模型，逐件核对封闭性，再把同种表面合并。颜色保存在顶点上，漆面、金属和灯光共用三种材质。中间部件及可单独查看的 `.sculta` 文件保存在 `test-results/sculta/`。
- [animate_sculta.mjs](../tools/animate_sculta.mjs) 用 Sculta 的 `inst` 生成每个关节在 17 个采样时刻的局部姿势。根据[上游格式说明](https://github.com/wrong-nebula/sculta/blob/ad920b892b0e4db71b7876c4367418a1d02ffeca/docs/reference/language-and-formats.md#L198)，Sculta 不会直接导出动画时间轴。脚本读取实例位移与四元数，组装父子关系、共享网格和 glTF 动画轨道。改动刚体铰链时要同时检查部件原点和关节偏移。
- 九类角色各有 `idle`、`walk`、`strike`、`hurt` 四段动作。帆船、齿轮、天平、钟针和盖章机各有一段循环动作。海水、瀑布、熔岩、云层和降水由 Godot 材质和天气层驱动。
- 行旅版增加八个模型。滑翼 `skiff` 用 `glide` 控制左右翼。牌匣由 `dispenser` 和带 `feed` 动作的棘轮组成。铜边牌 `folio` 有 `deal`、`spread` 和 `unseal` 三段翻转。其余四件是角饰、链条与冷暖两款灯柱。生成时先构建所有零件，随后打包动画，共得到 49 个 GLB。

## 对齐、播放与验证

[atlas_diorama.gd](../game/scripts/presentation/atlas_diorama.gd) 以原来的地图像素为基准，将每条路径按海拔反投影到三维空间。人物步态读取曲线弧长，栈桥、按钮与位置音效跟随同一镜头。大量重复的栈桥、桥柱和树木由 MultiMesh 合批绘制。

[atlas_trail.gd](../game/scripts/presentation/atlas_trail.gd) 将点击坐标吸附到附近的可见栈桥。起点和终点都在同一条曲线上时，邮差可以沿弧长正向或反向行走。跨越路段或离开栈桥时展开滑翼。重新点击会立即更新目标。自由移动只改变地图中的位置，站点和存档依然由旅途流程控制。

[chess_diorama.gd](../game/scripts/presentation/chess_diorama.gd) 按战斗窗口的实际纵横比计算列宽。原有按钮仍接收输入。攻击和移动特效在每次更新时同步棋子、浮动数字与落点。行动结算后以战斗数据重新对齐。开启「减少动效」时停止环境和棋子循环，沿用简化的移动流程。

[card_table.gd](../game/scripts/presentation/card_table.gd) 在透明正交视口中播放铜边牌的旋转。正面用单帧视口印上原画、牌名和费用，背面用灯笼纹样。战斗抽牌时，游戏逐帧读取牌匣和手牌的实际位置，计算空中的弧线和入手角度。落位后由可交互的手牌接管。开场卡包、试抽和商店翻牌共用同一套模型、材质和动效。试抽使用独立的随机数生成器。

```powershell
python tools/run_checks.py --visual
godot_console --path game --resolution 1280x800 --audio-driver Dummy --script res://tests/visual_capture.gd -- --maps-only
```

专项测试覆盖行前准备、四章全景、分路、自由移动和中途改道、过闸、关节动作、空中抽牌及两种窗口尺寸的棋盘投影。完整回归还会检查开包、试抽、卡组筛选与存档。截图默认写入 `test-results/harvest-visuals/`。
