# AvatarStar 角色、背包与地图练习

基于 `C:\Game\Remake-Game\game-source` 中解包出的 AvatarStar 素材，在 Godot 4.7 中重制角色页面、背包大厅和可操作的第三人称地图练习，使用 SQLite 保存玩家数据。

## 运行

用 Godot 4.7 打开 `project.godot` 并运行，或直接运行：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --path .
```

## 已实现

- 启动时读取 SQLite：没有角色显示职业选择；已有角色直接显示角色选择，并恢复上次选择。创建成功后进入角色选择，点击“进入游戏”打开背包大厅。
- 角色选择支持五个存档位，按保存的职业、性别和外观显示实时待机模型；可以继续创建或删除角色，删除前显示确认框。最后一个角色删除后返回职业选择。
- 职业选择页移除左下角的“返回”按钮。已有角色时，从职业选择按 Esc 可取消新增并回到角色选择。
- 职业选择、角色创建、角色选择、背包、浮岛、练习赛列表、房间及战斗分别使用不同的原版背景音乐和页面提示音，返回页面时恢复对应曲目；同页筛选及修改房间设置不会重播音乐。“设置 → 音效调整”中的音乐、音效、环境音开关与音量分别生效。
- 背包默认拥有原始可用玩家武器的全部 484 个款式，包含 12 类基础武器、盾牌及特殊近战款式，每款都有原版图标、模型及对应动作。
- 背包每页 24 格，支持武器类型筛选、名称/编号搜索和翻页；点击武器播放拿取动作及对应类型的原版切换音效，双击或点击“装备”保存到指定快捷栏槽位，按 1～3 切换装备预览。战斗中数字键、滚轮切武器同样播放音效，并接入可用的原版换弹音和各地图环境音；暂停时停止切换音并暂停换弹、环境音。
- 背包大厅使用原版顶栏、角色属性、武器格、快捷栏和窗口边框；左侧可以旋转、重置角色，底部“角色选择”可以切回角色页。
- 右上角“开始游戏”进入原版“凌云要塞”浮岛地图；点击练习赛浮岛或文字进入房间列表，显示原版插画、七种模式筛选、八行空房间和底部按钮。“返回”或 Esc 返回地图，顶栏“角色”返回背包。
- 练习赛的“创建房间”打开原版弹窗，可设置名称、密码、2～16 人、人数平衡、六种模式和对应地图，支持地图翻页与随机地图。默认“团战 / 钟楼小镇 / 16 人”，确认后进入红蓝队伍房间，显示当前存档角色、房主标记、地图预览和房间资料；可以换队、发送本地聊天、修改房间设置，返回或 Esc 离开房间。取消及空名称校验不会创建房间。
- 房间底部“开始游戏”加载所选原版地图的真实建筑、地形、材质与碰撞网格，显示进入地图的加载画面。默认钟楼小镇可以直接行走；共转换37张地图，共用场景按原版脚本引用复用。角色保留保存的职业、性别、外观、原始比例和三格装备。
- WASD移动、鼠标转视角、空格跳跃，带重力、落地、墙体阻挡、台阶处理和第三人称相机避障；右键瞄准、左键攻击、R换弹、1～3或滚轮切武器。41套原版动作提供持枪待机、前后左右跑动、跳跃、射击及可用的换弹动作，盾牌继续使用左右手配对挂接。
- 子弹采用相机瞄准与枪口遮挡两次碰撞查询，攻击会被墙体挡住；近战有距离限制，火箭、手雷和榴弹使用可碰撞弹道及范围伤害。地图不生成练习靶和命中计数；血量、弹药、准星、小地图、计时与三格武器栏使用原版HUD素材。
- 战斗HUD采用等比缩放，适配4:3和宽屏；左下血量与右下弹药圆球对准原素材圆心，两侧底框边距、数字字号与基线保持一致，血量数字避开素材自带的HP标记。中间底栏按参考图显示12个槽位（1～0、-、=），整组随窗口水平居中，显示三把装备和存档中的职业技能快捷配置；空槽淡显，当前武器上移并显示金框，切枪同步更新高亮，前三格标签跟随自定义按键。
- Esc打开参考原版的“设置”菜单：视频、声音、按键设置、踢人和举报、显示设置、返回大厅、返回游戏。使用原版棕色按钮、米色面板和关闭图标，按参考图保留中间留白，并在4:3和宽屏下等比居中。菜单中再按Esc、点击关闭或“返回游戏”恢复操作；子页面按Esc先回主菜单。“返回大厅”退出地图并打开背包大厅，保留SQLite装备数据。切出窗口自动暂停并释放鼠标。
- 局内视频、声音复用现有分辨率与音量设置；按键页可修改移动、跳跃、换弹及三格武器快捷键，重复按键交换绑定，支持恢复默认、确认与取消，以及鼠标灵敏度和纵向反转。显示页可开关小地图、准星和操作提示，操作提示随绑定更新。设置保存到同一CFG并保留其他设置；踢人和举报页显示当前玩家，本地练习没有其他可操作玩家。
- SQLite 保存角色名称、职业、性别、外观、等级/经验、账户货币、背包所有权、三格武器装备及上次选择。旧版单角色 CFG 在首次启动时自动迁入，原文件保留。
- 原版 1600x1200 背景、窗口边框、职业横幅、职业立绘、侧栏职业卡与属性图标。
- Guardian、Assassin、Gunner、Biochemist 四个职业切换，并同步更新角色配色、发型与整套装备。
- 角色创建页使用实时 3D 模型，不再由静态立绘遮挡。
- 参考原版创建页布局，使用解包出的创建面板、黄色标题条、性别按钮及左右箭头完整状态图。
- 四个职业各有男女两套实时模型；I 为男性、II 为女性，切换时更新服装、发型和面部资源。
- 头饰、眼睛、嘴巴、配饰按模型实际资源数量循环切换；生化专家的眼睛、嘴巴显示 0，并禁用箭头。
- 修正原始模型 UV 及 RGB 颜色通道；服装贴图合成为一个表面，避免多层模型互相穿插。
- 八套角色均保留原版 68 根骨骼和顶点权重，播放原版待机动作，头饰、面部和配饰随骨骼运动。
- 12 种武器使用解包游戏中的完整网格、贴图和部件骨架，按原版武器 Lua 配置组装。
- 点击武器播放对应的原版拿取动作，完成后自动衔接该武器的循环持握待机；武器跟随原版手部挂点，与手臂动作同步。
- 全部 36 款盾牌使用左右手成对动作：盾牌跟随左手、近战武器跟随右手。修正原版双手绝对位姿被再次叠加右手挂点的问题，补齐旧款盾牌的菜单待机与拿取动作，并保留链条、齿轮的原版动画。
- 基础武器共用 25 段角色动作，并扩展原版各武器款式使用的动作集，按原版客户端的 96 FPS 转换；同一预览内切换武器时角色大小保持一致。
- 按钮文字使用居中对齐；创建提示直接显示在名称输入区域，不使用 toast。
- 入场动画：标题落位、横幅展开、3D 角色入场、信息栏显现、侧栏卡片错峰进入。
- 动态效果：职业切换交叉淡入、横幅扫光、3D 待机呼吸、职业光环、粒子爆发、按钮悬停/按压。
- 大厅Esc设置菜单按参考图显示六项：视频、声音、按键设置、返回角色选择、退出游戏、返回游戏；使用原版棕色按钮、米色面板与红色关闭图标，保留底部留白，按钮文字直接居中，4:3与宽屏等比居中。子页Esc返回主菜单，关闭或“返回游戏”回到大厅；“返回角色选择”沿用技能未保存时的保存/放弃确认。大厅和局内共享按键、鼠标灵敏度与纵向反转配置，确认后进入地图生效。角色创建和选择页保留原有四项设置菜单。
- 分辨率下拉：1024x768、1280x800、1280x1024、1600x1000、1600x1200、1680x1050、1920x1080、1920x1200、2048x1536、2560x1600。
- 音效设置：音乐、音效、环境音三类开关与音量滑杆，错误提示音开关，恢复默认、确认与取消。
- 设置保存到 `user://avatarstar_settings.cfg`。
- 背包14种表情使用解包的原版骨骼动作（招手、敬礼、舞蹈等），单击或右键“查看表情”播放。播放期间临时隐藏预览武器，结束后恢复原武器的持握待机；重复点击重新播放，切换表情、武器或分类可中断，四职业男女模型共用原版68根骨骼，不改变角色大小或存档装备。
- 视频设置确认后修改实际游戏窗口尺寸；职业选择、角色创建、角色选择、大厅和设置弹窗随窗口等比缩放并居中，保留宽屏留边，避免小窗口裁切或比例变形。拖动窗口边缘同样即时适配；正常启动恢复上次确认的分辨率，取消不应用。地图、加载页和局内HUD继续随窗口适配。

大厅中的公会、任务、商城、造型屋、拍卖行、排行榜和宠物尚未接入玩法，当前禁用并显示提示。地图中目前为本地练习，尚未实现联网对战、AI对手、各房间模式的胜负规则与结算；多人房间服务、邀请及快速匹配仍禁用。原资源缺少level6、level9、level1004、level1005的场景脚本，这4张地图的开始按钮显示缺失提示并禁用。房间和聊天保留于本次房间会话，离开房间时清理；列表不添加虚构的在线房间。

局内ESC菜单检查（实际鼠标交互、子页面确认/取消、按键绑定与保存、暂停/恢复、返回大厅，以及4:3/宽屏截图）：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --path . --log-file artifacts/verify-battle-pause.log --script tools/verify_battle_pause.gd -- --capture
```

检查使用`artifacts/verify-battle-pause.sqlite3`与`artifacts/verify-battle-pause.cfg`，不会写入正式存档或设置。截图输出为`docs/screenshots/flow-battle-escape-menu.png`、`flow-battle-escape-menu-wide.png`及对应声音、按键和显示页面。

大厅Esc菜单检查（真实点击、按键编辑与进入地图生效、技能未保存确认、角色选择返回，以及4:3/宽屏截图）：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --path . --log-file artifacts/verify-lobby-settings.log --script tools/verify_lobby_settings.gd -- --capture
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-lobby-exit.log --script tools/verify_lobby_settings.gd -- --exit-check
```

使用独立的`artifacts/verify-lobby-settings.sqlite3`及CFG。截图为`docs/screenshots/flow-lobby-escape-menu.png`、`flow-lobby-escape-menu-wide.png`和`flow-lobby-escape-controls.png`。退出检查点击“退出游戏”并结束该测试进程。

表情与窗口缩放验证：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/export-gestures.log --script tools/export_gesture_animations.gd
& 'C:\Users\padi\Desktop\Godot.exe' --path . --log-file artifacts/verify-gestures-resize.log --script tools/verify_gestures_resize.gd -- --capture
```

导出器按原版96 FPS将14个动作的136条位移/旋转轨道保存为`assets/models/animations/gesture_motion.res`，运行时无需访问原解包目录。验证使用独立SQLite和CFG，覆盖右键查看、实际骨骼运动、四职业男女动作、完成/重播/中断、装备保持、各页缩放后的真实点击、分辨率确认/取消、拖动窗口尺寸、局内缩放和启动恢复。截图输出`flow-gesture-context-menu.png`、`flow-gesture-wave.png`、`flow-gesture-dance.png`、`flow-lobby-resolution-1024.png`与`flow-lobby-resolution-wide.png`。

## SQLite 存档

数据库为 `user://players.sqlite3`，Windows 默认路径是：

```text
C:\Users\padi\AppData\Roaming\Godot\app_userdata\AvatarStar\players.sqlite3
```

使用项目内的 `addons/godot-sqlite` 4.9 GDExtension，无需安装 Python、SQLite 服务或其他运行时。插件授权文件见 `addons/godot-sqlite/LICENSE.md`。数据库启用外键与事务，玩家输入使用参数绑定；角色删除会一并删除该角色的背包和装备。

金币、点券、创想币默认各99999999，顶栏均显示SQLite中的实际余额。SQLite v7为点券增加独立字段，旧存档首次升级时将三种余额补齐至至少99999999；迁移只执行一次，之后强化、购买材料等消费正常扣除并保存，重启不会补满。角色选择页同步显示创想币余额。

备份时先关闭游戏，再复制数据库。开发预览可通过 `-- --database=res://artifacts/example.sqlite3` 指定独立数据库；不修改正常玩家存档。

## 操作

- 点击右侧职业卡切换职业，或按 `1` 到 `4`。
- 在角色创建页用左右箭头切换头饰、眼睛、嘴巴和配饰，角色会立即更新。
- 点击 I / II 切换男性 / 女性；输入 3～14 个字符的名称后，点击“完成创建”保存并进入角色选择。
- 点击“武器展示”中的任意武器格子，会装备武器并播放角色动画。
- 点击“开始创建”或按 `Enter`。
- 点击“设置”打开设置；`Esc` 关闭设置。

## 素材转换

原始 TGA/DDS 素材通过无第三方依赖脚本转成 PNG：

```powershell
& 'C:\Users\padi\AppData\Local\Programs\Python\Python314\python.exe' tools\extract_ui_assets.py tools\ui_asset_manifest.txt assets
```

主要素材来源：

- `AvatarStar_cache/ui/skinf/`
- `AvatarStar_zh_cn_cache/ui/skinf/`
- `AvatarStar_zh_cn_cache/fonts/simhei.ttf`
- `AvatarStar_cache/audio/wav/ui/`
- `AvatarStar_cache/mesh/character/thirdperson/avatar/head/eye/`
- `AvatarStar_cache/mesh/character/thirdperson/avatar/head/mouth/`

预览图位于 `docs/screenshots/`。

创建页资源转换需使用带 Pillow、NumPy 的 Python，依次运行 `tools/prepare_creation_assets.py`、`tools/export_character_models.py` 和 `tools/export_weapon_models.py`，然后让 Godot 重新导入。角色目录及可选数量生成在 `assets/models/catalog.json`，武器来源与挂点生成在 `assets/models/weapons/catalog.json`。原始 `.skel`、`.anim` 的读取和 glTF 骨骼导出由 `tools/source_animation.py` 处理。

完整背包另需运行 `tools/prepare_lobby_assets.py` 和 `tools/export_inventory_weapons.py`，后者应在基础武器导出脚本之后执行，生成 484 款武器、图标、动作集及 `assets/lobby/weapon_inventory.json`。所有转换脚本仅读取原游戏项目。

道具与开箱资源另运行 `tools/prepare_item_assets.py`，生成 `assets/lobby/item_inventory.json`、`chests.json` 和原版道具图标。请先运行 `prepare_lobby_assets.py`，以导出原版开箱机器、宝箱按钮、累计奖励面板和右键菜单皮肤，再让 Godot 重新导入。

地图与战斗另运行 `tools/export_battle_assets.py`，生成 `assets/battle/maps.json`、原场景glTF、专用碰撞辅助网格、地图纹理、小地图、HUD、音效及41套角色/武器战斗动作。原始物理辅助面隐藏渲染，静态三角面用于Godot碰撞；天空与植被不生成墙体。原版PhysX二进制不直接作为Godot形状加载。出生位置从原场景相机附近搜索可站立、有角色空间且不在原版死亡区域的位置。

`tools/prepare_game_audio.py`复制原版页面音乐、UI提示音及武器切换/换弹音，并从地图脚本提取环境音引用，生成`assets/audio/weapon_audio.json`和`map_ambience.json`。页面曲目和提示音分配在`scripts/game_audio.gd`中维护；这是重制项目的页面配乐配置。

创建页交互验证（覆盖四职业男女、鼠标点击、外观循环、禁用状态、名称校验、保存及返回）：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-creation.log --script tools/verify_creation.gd
```

八套模型截图：`tools/capture_creation_gallery.gd`；截图保存到 `docs/screenshots/creation-职业-male/female.png`。

骨骼与武器验证覆盖八套角色、12 种武器的网格和贴图、待机骨骼运动、拿取后衔接、手部挂接、性别切换保留武器以及关闭时暂停动画：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-avatar-motion.log --script tools/verify_avatar_motion.gd
```

武器截图：`tools/capture_weapon_gallery.gd`；男女各 12 张截图保存到 `docs/screenshots/weapon-武器-male/female.png`。

动态预览：`docs/screenshots/avatar-idle-and-equip.gif`；原版骨骼动画的帧可用 `tools/capture_avatar_motion.gd` 导出到 `artifacts/motion-frames/`。

## 玩家流程与武器验证

以下验证使用 `artifacts/` 下的独立 SQLite 数据库，不修改玩家正式存档：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-player-flow.log --script tools/verify_player_flow.gd
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-weapons-all.log --script tools/verify_weapon_inventory.gd
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-shield.log --script tools/verify_shield.gd
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-battle-browser.log --script tools/verify_battle_browser.gd
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-room-flow.log --script tools/verify_room_flow.gd
```

玩家流程检查首次启动、鼠标创建与跳转、名称/外观持久化、全武器背包、筛选搜索、装备、重启恢复、多角色、重名检查、角色上限和删除级联；武器验证逐项加载全部 484 款模型、图标、蒙皮、贴图及拿取后衔接持握动作。

运行 `tools/verify_player_flow.gd` 时使用 `-- --capture` 可生成真实渲染截图：`docs/screenshots/flow-empty-account.png`、`flow-character-selection.png`、`flow-backpack-lobby.png`（截图需要图形环境，不加 `--headless`）。

`tools/verify_shield.gd` 检查 36 款盾牌在八套角色、拿取和持握过程中的左右手位置、旋转、实时播放与武器切换。`tools/verify_battle_browser.gd` 使用真实鼠标事件检查“开始游戏 → 地图 → 练习赛”、模式筛选、返回及保存数据保持；加 `-- --capture` 可生成 `flow-fortress-map.png` 和 `flow-practice-rooms.png`。

`tools/verify_room_flow.gd` 检查创建房间、表单校验、取消、模式与地图选择、随机地图、队伍人数、换队、房间设置、本地聊天及退出后的界面与存档状态。使用独立 SQLite 测试文件；加 `-- --capture` 可生成 `flow-create-room.png` 和 `flow-room-lobby.png`。

地图与战斗验证：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-battle.log --script tools/verify_battle_session.gd
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-battle-assets.log --script tools/verify_battle_assets.gd
```

流程检查从房间按钮进入真实场景、原模型比例、地面站立、移动/跑动、跳跃落地、实际建筑阻挡、命中伤害、消耗弹药、换弹、武器切换及其音效、地图环境音、鼠标视角、暂停、返回原房间与音乐、存档保持，以及4:3/16:9下HUD的圆球比例、左右边距与数字基线。伤害验证使用仅在测试中创建的不可见碰撞接收体，正常游戏没有练习靶。资源检查逐张验证37张地图出生落地，并加载41套战斗动作。图形模式运行第一个脚本并附加`-- --capture`会生成`docs/screenshots/flow-battle-clock-town.png`和`flow-battle-clock-town-wide.png`。

进入地图时使用参考图对应的原版中文“团战”加载插画，包含Logo、三张编号小图与倒影；右下角播放原版12帧跑动小人，`LOADING...`文字根据实际加载进度由白色填为黄色。图片按原始比例居中适配4:3与宽屏，淡入后至少展示1.8秒，地图和碰撞就绪才淡出并开启角色控制。地图资源使用线程读取，碰撞网格按帧分批建立，避免加载动画因连续创建全部碰撞而停住。

局内站立改为播放原版`stdweaponidle`武器待机循环，包含明显的抬手、摆枪与头部动作；40套动作集有此资源，`stick_sh01`使用原版`stdidlemenu`。右键瞄准时保留`stdidle`战斗呼吸姿势，避免放松动作干扰瞄准。数字键与滚轮换武器时，播放对应动作集的`stdchange`切枪动作和原切换音效，结束后衔接当前移动或待机。移动允许继续，攻击与换弹需等拿取完成；连续切枪保留最后一次选择，暂停同时冻结骨骼与动作计时。更换武器前停止动画并清理旧轨道缓存，避免连击中切枪仍引用已经释放的武器骨架。角色和武器骨骼同步播放，盾牌保持双手挂点与原角色比例。41套动作集中的`knives_sh05`与`stick_sh01`没有独立切枪源文件，使用原版通用近战`knives_01/stdchange.anim`；具体来源记录在`assets/battle/motion.json`。

射出最后一发后，等待本次射击间隔结束即自动换弹，松开左键也会执行；切到空弹匣武器，拿取完成后同样自动换弹。R仍可手动补满未满的弹匣，重复按R不会重置进度。换弹按武器槽位独立计时，切走后继续完成并只补满原武器，可以同时给多把枪换弹，其他武器照常攻击；切回来时准星显示该武器的实际进度，拿取结束后从对应时间继续原版换弹动作。换弹声音按武器独立播放，切枪不会重播；暂停冻结所有换弹计时、音效与准星动画，重生或离开地图清理全部换弹。当前离线练习沿用无限备用弹药规则，刀、盾等近战不换弹。

刀、盾和特殊近战长按左键按1→2→3→1循环连击，使用12套近战动作集中的三段原版`stdshoot1/2/3`及配对武器轨迹。每段按源动画长度完整播放，松开完成当前一击后收招，再次按下从第一段开始；切枪取消尚未发生的命中，暂停后需要重新按下才会续击。刀使用原挥刀声，盾牌三段分别使用`shield_fire_pt1/pt2/pt3_2`。命中时点取自武器Lua的`fire_time1/2/3`并限制在当前动作85%以内，配置在`assets/battle/melee_timing.json`；伤害继续使用本地练习规则，三段倍率分别为1、1.15、1.45，不代表原版服务器数值。

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-battle-motion.log --script tools/verify_battle_motion.gd
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-battle-loading.log --script tools/verify_battle_loading.gd
```

动作检查覆盖四职业男女角色与41套动作集的328种组合，采样实际骨骼变化、循环待机、单次拿取、移动衔接、盾牌双手位置、连续切换与暂停恢复。加载检查覆盖12帧图集、进度单调性、宽屏比例与居中、完成后淡出。`verify_battle_session.gd -- --capture`同时生成`docs/screenshots/flow-battle-loading.png`；图形模式运行`verify_battle_loading.gd -- --capture`生成`flow-battle-loading-wide.png`。加载素材转换脚本为`tools/prepare_loading_assets.py`，战斗动作由`tools/export_battle_assets.py`的`export_motion()`导出。

长按鼠标与换弹准星验证需要实际窗口捕获鼠标，请运行：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --path . --log-file artifacts/verify-battle-controls-visual.log --script tools/verify_battle_controls.gd -- --capture
```

检查真实待机手腕位移超过8厘米且动作持续推进、末发松手后自动换弹、空弹匣切入、禁止重复换弹/换弹中开火、进度与旋转、暂停、切枪后的后台换弹、刀盾三段长按循环、松开收招、重新按下重置阶段、切枪取消延迟命中和快速切换。截图为`docs/screenshots/flow-battle-idle-before/after.png`、`flow-battle-auto-reload.png`、`flow-battle-combo-knives/shield.png`。骨骼检查同时覆盖12套近战的三段不同姿势和盾牌双手挂点。

多武器后台换弹检查：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-battle-reload.log --script tools/verify_battle_reload.gd
```

覆盖手动与自动换弹、双枪同时换弹、切回时恢复真实动画与准星进度、其他武器攻击、完成时只补充原武器、切枪动作期间完成、暂停全部计时与音效、离开地图清理。

音频资源与实际混音验证：

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-audio.log --script tools/verify_game_audio.gd
& 'C:\Users\padi\Desktop\Godot.exe' --path . --log-file artifacts/verify-audio-mixer.log --script tools/verify_game_audio.gd -- --mix
```

检查484款武器切换音、37张地图环境音及全部页面曲目能否解码；第二条在实际音频混音通道中采样，确认背包预览的切枪与切盾音效确实输出声音。角色流程与房间列表检查同时覆盖逐页配乐、提示音及返回后的恢复。

## 背包分类与宝箱

背包包含装备、道具、表情、造型卡四个分类。保留原有484款武器，新增637种可识别的原版物品资源：622种道具、14种表情和1种造型设计券，支持分页、中文名称/资源编号搜索和堆叠数量显示。原缓存没有完整的服务端物品表，无法关联到中文名称的资源使用类别名及资源编号；技能、增益效果和模式徽标不作为背包物品。

武器右键显示“分解、强化、预览、加锁”；宝箱右键显示“分解、拆分、开宝箱、加锁”。加锁/解锁、道具数量拆分和武器预览已接通。“强化”进入武器强化页面，并自动选中该武器。加锁的道具不能拆分或消耗；武器仍可预览、装备。分解沿用未开放提示，不扣除物品。

右键选择“开宝箱”或双击宝箱，显示原版开箱机器。支持10种宝箱的原模型，侧面按钮切换金、银、铜箱；“开启”消耗1箱1钥匙，“十连开”消耗10箱10钥匙。播放开箱动画与提示音，上方展示实际获得的1件或10件奖励；奖励立即入包，重复武器累计数量。可分页查看全部奖池及每项概率，累计10、30、60、100、150次的五档奖励可分别领取一次。购买钥匙使用游戏内金币并先显示价格与确认界面，金/银/铜钥匙分别100/50/10金币，其他钥匙50金币。

金、银、铜抽屉分别固定在上、中、下三行，使用原版透明宝箱图和机械支架。选中抽屉向机器内收回，其余向左展开，切换播放0.3秒滑动及箱子淡入落位动画。奖励横幅淡入，展示5秒后淡出并自动收起，箱子恢复关闭状态；奖励入包提示同时清除。每次获得新奖励重新计时，关闭窗口和切换箱子会取消旧计时与动画，避免旧奖励计时器误清新奖励。

当前为离线重制规则：原客户端通过RPC读取服务端奖池、掉率和累计奖励，解包项目没有这些服务端配置。因此 `assets/lobby/chests.json` 使用明确可编辑的本地奖池：黄金箱从484款武器等权抽取；其他箱还包含5种强化材料（每种5个、权重40；各武器权重1）。五档累计奖励分别发放该箱对应钥匙2、5、10、15、30把。这些数值不代表原版服务器掉率。

每个角色首次获得每种道具999个、每种表情/造型设计券1个，旧存档升级同样补齐一次。SQLite v3用独立物品解锁记录防止消耗后重启补满；保存各堆叠数量、锁状态、武器副本数量、分箱开启进度、领取状态与奖励流水。扣箱、扣钥匙、奖励入包和进度更新在同一事务提交，数量不足或写入失败完整回滚。开箱动画期间阻止重复点击；弹窗阻挡底层操作，Esc依次关闭购买确认、奖励预览或开箱界面。

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-inventory-menu.log --script tools/verify_inventory_menu.gd
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-chests.log --script tools/verify_chests.gd
& 'C:\Users\padi\Desktop\Godot.exe' --path . --log-file artifacts/verify-chests-visual.log --script tools/verify_chests.gd -- --capture
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-chest-presentation.log --script tools/verify_chest_presentation.gd
```

验证使用独立测试数据库，覆盖真实右键/按钮操作、分类与分页搜索、拆分数量守恒、加锁、单开/十连开实际发奖、防连点、失败回滚、累计奖励防重复、角色隔离、重启不补满、金币购买和角色删除级联。回滚测试会故意触发一条带有 `intentional rollback verification` 的SQL错误，最终应显示 `CHEST CHECKS PASSED failures=0`。图形验证生成 `docs/screenshots/flow-chest-menu.png`、`flow-chest-ready.png`、`flow-chest-single.png` 和 `flow-chest-ten.png`。

`verify_chest_presentation.gd`额外检查三种抽屉的固定行、滑动中间帧、快速切换、5秒自动消失、连续开箱重新计时、关闭后重开与存档保持。图形模式加`-- --capture`生成`flow-chest-gold-drawers.png`、`flow-chest-silver-drawers.png`、`flow-chest-copper-drawers.png`与`flow-chest-reward-dismissed.png`。

## 技能页面

大厅“角色 → 技能”显示当前职业的五项技能：护卫兵、突击兵、重装兵、生化专家共20项。使用原版技能行、灰色/彩色图标、LV1至MAX等级条、加减按钮和五档加点音效，悬停查看原缓存的中文说明。切换页面保留角色原始比例、待机骨骼动画和旋转/重置操作。

当前离线规则为每角色15点，每项可分配0至5点；15点参照提供的截图，不套用缺失的原服务端升级规则。加点先在页面暂存，减号撤回尚未提交的点数；“完成”统一保存。重置需在游戏内确认，免费返还全部点数，点击“完成”后生效。未保存时切背包、打开地图或返回角色选择会提供“保存并继续 / 放弃修改 / 继续加点”，不会静默丢失加点。

快捷栏前三格继续保留武器，从第四格起预置本职业主动技能，与参考图一致；这些是快捷配置，允许在未分配点数时预先摆放。主动技能可从技能行或快捷栏拖到第4至12格，拖到已占用位置会交换，右键移除；被动技能和其他职业技能不能放入。位置变动立即保存，重启不恢复已移除的快捷项。大厅点击快捷技能会打开并高亮对应技能行。本次实现技能配置页面，尚未接入20项技能的战斗释放与数值效果。

副本页显示原缓存可明确关联的“超耐磨-铁壁防御”和“超耐热-炼狱燃烧”的图标与说明。副本精通、技能获取和激活依赖原服务端数据，当前显示未获得状态，不伪造副本进度，也不消耗职业技能点。

SQLite v4新增技能目录、每角色点数/版本、技能等级和技能快捷栏四张表。旧玩家启动时补齐一次技能配置，不改变原武器装备；提交在同一事务校验职业、整数等级、上限、总点数与版本，写入失败回滚，旧页面不能覆盖新提交。角色删除级联清理技能记录。资源生成脚本为`tools/prepare_skill_assets.py`，配置为`assets/lobby/skills.json`。

SQLite v5修复早期重装兵存档仍以`fire`保存“狂暴火力”、页面改用`heavy`后报缺少字段的问题。启动时在事务内迁移旧编号并保留已分配等级、点数总额和其他技能；若两个编号同时存在，取同一技能的较高等级，避免重复扣点。已有技能档案缺少的新技能补为0级，保留玩家调整或移除的快捷栏；重复启动不重复补点或改变版本。

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-skills.log --script tools/verify_skills.gd
& 'C:\Users\padi\Desktop\Godot.exe' --path . --log-file artifacts/verify-skills-visual.log --script tools/verify_skills.gd -- --capture
& 'C:\Users\padi\Desktop\Godot.exe' --headless --path . --log-file artifacts/verify-skill-migration.log --script tools/verify_skill_migration.gd
```

验证使用独立SQLite文件，覆盖旧存档迁移、四职业真实点击加减/重置/完成、点数边界、未保存离开流程、鼠标拖拽交换/移除、被动拒绝、原角色比例、技能音效、副本切换与文字换行、跨角色隔离、重启恢复和删除级联。测试故意触发`intentional skill rollback verification`验证事务回滚，最终应显示`SKILL CHECKS PASSED failures=0`。截图位于`docs/screenshots/flow-skills-职业.png`、`flow-skills-allocated-职业.png`、`flow-skills-dungeon.png`、`flow-skills-save-prompt.png`与`flow-skills-saved.png`。

## 武器强化

点击大厅顶栏“强化”，或背包武器右键“强化”，打开参考图对应的原版强化机器。左右各12格武器支持翻页、点击及拖入：左侧选择目标，右侧选择一件将被消耗的材料武器。页面显示已有经验、本次预计经验、升级前后等级、材料余额和金币费用，播放原版关门、成功动画与强化音效。强化等级显示在背包和快捷栏的原版等级徽章上，最高20级；满级显示MAX 20并停止消耗。

当前离线规则每次消耗3000金币、3个合金钢、3个复合材料及1件材料武器，基础获得120经验；同名材料经验翻倍，可选择消耗2份强化增幅剂再翻倍。普通情况下继承材料武器25%的已有强化经验，使用1份强化转移工具则继承全部。辅助材料支持金币购买确认。每级增加5%实际武器伤害，20级增加100%，应用于射击、投射物和近战。规则与逐级经验需求在`assets/lobby/enhancement.json`中可编辑；这些是本地重制数值，原客户端的服务端强化配置未包含在解包资源内。宝石合成、造型卡、制造、精通和武器改造仍显示未开放。

背包沿用同款武器合并数量的存储方式，强化作用于该款主武器，额外副本保持未强化状态。作为材料消耗当前目标或已装备款式时，只能使用备用副本；加锁武器不能参与强化。SQLite v6保存每角色武器等级、总经验与版本，在同一事务内扣金币、材料和材料武器并更新目标；余额不足、过期预览或写入失败完整回滚，动画期间防重复扣费。武器首次解锁另存标记，重启不会补回已消耗武器，开箱仍可重新获得该款。删除角色级联清理强化记录。

```powershell
& 'C:\Users\padi\Desktop\Godot.exe' --path . --audio-driver Dummy --script res://tools/verify_enhancement.gd --log-file "$PWD/artifacts/verify-enhancement-visual.log" -- --capture
```

验证使用独立的`artifacts/verify-enhancement.sqlite3`及CFG，覆盖实际点击与拖放、经验与费用、同名及辅助材料、加锁保护、跨角色隔离、过期预览、失败回滚、20级上限与实际伤害、重启保存和消耗不补回、开箱重新获得、辅助材料购买、页面切换、缩放和删除级联。测试故意触发`intentional enhancement rollback`验证事务，最终应显示`ENHANCEMENT CHECKS PASSED failures=0`。截图为`docs/screenshots/flow-enhancement-empty.png`、`flow-enhancement-ready.png`、`flow-enhancement-success.png`、`flow-enhancement-purchase.png`、`flow-enhancement-max-level.png`和`flow-enhancement-small-window.png`。
