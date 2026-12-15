# 《明日欠收》的立体场景

交互地图采用 37° 正交斜俯视。点「全景」看整章，点「观景」收起界面。拖动空地、按住中键拖动或用方向键平移，滚轮缩放，空格定位。点击冒汽的齿轮或发光的钟塔会触发局部声效。新远征有 30 关，已有 14 关和 22 关存档继续原路线。

## 重建模型

提交到 [game/assets/sculta](../game/assets/sculta/) 的 GLB 已含几何体与动作，直接用 Godot 4.7.2 导入即可。需要改模型时，在仓库根目录使用 Node.js 24 和 [Sculta 0.4.6](https://github.com/wrong-nebula/sculta/tree/ad920b892b0e4db71b7876c4367418a1d02ffeca)。首次准备工具可执行下列命令。已有其他检出目录也可以设置环境变量 `SCULTA_DIR` 指向它。

```powershell
git clone https://github.com/wrong-nebula/sculta.git .local-tools/sculta
git -C .local-tools/sculta checkout --detach ad920b892b0e4db71b7876c4367418a1d02ffeca
```

按顺序执行以下命令。构建只用上游仓库自带的 Rust WebAssembly 模块和 Node.js 标准库。无需安装 npm 包或 Rust 编译器。

```powershell
node tools/build_sculta.mjs
node tools/atlas_sculta.mjs
node tools/outposts_sculta.mjs
node tools/district_sculta.mjs
node tools/animate_sculta.mjs
godot_console --headless --path game --import
godot_console --path game --resolution 512x512 --audio-driver Dummy --script ../tools/render_patrols.gd
godot_console --headless --path game --import
```

- [build_sculta.mjs](../tools/build_sculta.mjs) 用 Sculta 的实体、截面、旋转面、管道和齿轮构建模型。模型的上方为 +Z，朝前为 −Y。每个可动部件围绕自己的局部原点建模。
- [sculta_mesh.mjs](../tools/sculta_mesh.mjs) 通过上游 `exportMesh` 编译模型，逐件核对封闭性，再把同种表面合并。颜色保存在顶点上，漆面、金属和灯光共用三种材质。中间部件及可单独查看的 `.sculta` 文件保存在 `test-results/sculta/`。
- [animate_sculta.mjs](../tools/animate_sculta.mjs) 用 Sculta 的 `inst` 生成每个关节在 17 个采样时刻的局部姿势。根据[上游格式说明](https://github.com/wrong-nebula/sculta/blob/ad920b892b0e4db71b7876c4367418a1d02ffeca/docs/reference/language-and-formats.md#L198)，Sculta 不会直接导出动画时间轴。脚本读取实例位移与四元数，组装父子关系、共享网格和 glTF 动画轨道。改动刚体铰链时要同时检查部件原点和关节偏移。
- 九类角色各有 `idle`、`walk`、`strike`、`hurt` 四段动作。帆船、齿轮、天平、钟针和盖章机各有一段循环动作。海水、瀑布、熔岩、云层和降水由 Godot 材质和天气层驱动。
- 行旅版增加八个模型。旧滑翼 `skiff` 保留在素材库中，章节地图已停用。牌匣由 `dispenser` 和带 `feed` 动作的棘轮组成。铜边牌 `folio` 有 `deal`、`spread` 和 `unseal` 三段翻转。其余四件是角饰、链条与冷暖两款灯柱。连同初版模型共 49 个 GLB。
- [atlas_sculta.mjs](../tools/atlas_sculta.mjs) 与主脚本共用 [sculta_shapes.mjs](../tools/sculta_shapes.mjs) 里的基础形体，另建 33 个 GLB，合计 82 个。可在脚本后加模型名做局部重建，如 `node tools/atlas_sculta.mjs whale_lock hull_market`。模型原点与朝向应与地图中的落脚点、转轴或缆索对齐。

- [outposts_sculta.mjs](../tools/outposts_sculta.mjs) 为八个新站点增加 9 个地标部件。水轮坊的楼体和转轮分别导出。子午环绕独立支点旋转。
- [district_sculta.mjs](../tools/district_sculta.mjs) 为 12 名巡卫建模，沿用三类关节结构和四个动作。[render_patrols.gd](../tools/render_patrols.gd) 从实战模型渲染头像。至此素材库共有 103 个 GLB。

## 从原画到场景

四幅 [章节原画](../game/assets/atlas/) 用于对话和地图远景。旧路线沿用 1672 × 941 的地图，新路线为 3344 × 1882。新路线中每个原画像素对应两个地图单位，道路、邮差与镜头按每米 48 个地图单位换算。地面材质和 [atlas_wash.gdshader](../game/scripts/presentation/atlas_wash.gdshader) 使用同一正交投影。地标从画里取局部色调，前景主体和道路使用实体网格。滚轮缩放、拖动时，模型、插画和站牌随同一台相机移动。

| 章节 | 实体结构 | 运动 |
| --- | --- | --- |
| 退潮船坞 | 铆钉鲸口闸、配重与齿列、船壳夜市、泵房、绞盘、锚链 | 水面反光、转轮、帆船 |
| 悬瀑疗城 | 两座穹顶、肋架与铜管、棕榈藤蔓、山亭和悬索桥 | 两辆缆车沿不同缆索往返，瀑布水雾叠在远崖前 |
| 悬秤矿都 | 环形柱廊、房屋与金锭秤盘、天车、拱顶炉房、钢轨 | 天平摆动，矿车沿可见的轨道行驶 |
| 云上钟心 | 红印、铆接支架、星纹黄铜环、金属栏杆和云桥 | 压印机构、星盘和长短针分别运动 |

模型由 Sculta 生成，缆车、列车、秤梁、盖章和星盘的运动由 Godot 按场景时间或路线弧长更新。开启「减少动效」会固定这些机关的姿态。

## 对齐、播放与验证

在 Godot 编辑器里打开 [preview.tscn](../game/tests/preview.tscn) 按 F6。上排切换四章，连续点「点机关」可轮看三处地标。下排播放入战、命中及收尾，点「翻牌」可重置一排五种品质的牌。这个场景直接引用游戏组件，没有存档对象。主场景仍使用 F5。

地图、到站选择与棋盘的 3D 子视口各自启用 4× MSAA。章节日光、轮廓光和窗口局部光由 [atlas_lighting.gd](../game/scripts/presentation/atlas_lighting.gd) 设置。[atlas_architecture.gd](../game/scripts/presentation/atlas_architecture.gd) 合批补上屋檐、栏杆和窗格。[atlas_particles.gd](../game/scripts/presentation/atlas_particles.gd) 以原画坐标放置雨、雾、余烬和星尘。反复点机关时复用同一个短促粒子发射器，隐藏场景和减少动效时停止发射。

换色只覆盖当前角色实例的表面材质。原始衣色编号 0、1、2 依次映射到烟灰、玄黑和茶褐。若局部重建邮差，先执行 `node tools/build_sculta.mjs courier`，再执行 `node tools/animate_sculta.mjs courier` 并重新导入。

[atlas_diorama.gd](../game/scripts/presentation/atlas_diorama.gd) 将道路按海拔反投影到三维空间。[atlas_road.gd](../game/scripts/presentation/atlas_road.gd) 沿曲线生成连续路面和加宽的站台。驿旗的点击区域随三维旗面投影移动，路面中心留给步行。

[atlas_trail.gd](../game/scripts/presentation/atlas_trail.gd) 用路段编号和弧长记录位置，步态和脚步声共用同一周期。单击路面设定落点，长按沿路跟随鼠标，松手停步。两条岔路共用出发点，仅相连的端点允许换路。试走不结算，点可达驿旗或「前往」才确认进站。减少动效时保留沿路步行，关闭镜头追踪和闸门动画。

[chess_diorama.gd](../game/scripts/presentation/chess_diorama.gd) 按战斗窗口的实际纵横比计算列宽。原有按钮仍接收输入。攻击和移动特效在每次更新时同步棋子、浮动数字与落点。行动结算后以战斗数据重新对齐。开启「减少动效」时停止环境和棋子循环，沿用简化的移动流程。

[card_table.gd](../game/scripts/presentation/card_table.gd) 在透明正交视口中播放铜边牌的旋转。正面用单帧视口印上原画、牌名和费用，背面用灯笼纹样。战斗抽牌时，游戏逐帧读取牌匣和手牌的实际位置，计算空中的弧线和入手角度。落位后由可交互的手牌接管。开场卡包、试抽和商店翻牌共用同一套模型、材质和动效。试抽使用独立的随机数生成器。

```powershell
python tools/run_checks.py --visual
godot_console --path game --resolution 1280x800 --audio-driver Dummy --script res://tests/visual_capture.gd -- --maps-only
```

专项测试覆盖行前准备、四章全景、分路、路外点击、步行中途改道、过闸、关节动作、空中抽牌及两种窗口尺寸的棋盘投影。完整回归还会检查开包、试抽、卡组筛选与存档。截图默认写入 `test-results/harvest-visuals/`。
