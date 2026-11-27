from pathlib import Path
readme=Path(r'C:\Users\padi\Documents\avatar-star\README.md')
t=readme.read_text(encoding='utf-8')
t=t.replace('- Guardian、Assassin、Gunner、Biochemist 四个职业切换。\n', '- Guardian、Assassin、Gunner、Biochemist 四个职业切换，并同步更新角色配色、发型与整套装备。\n- 角色创建页使用实时 3D 模型，不再由静态立绘遮挡。\n- 头饰、眼睛、嘴巴、配饰四项均可实际切换；眼睛与嘴巴复用原版眼部/嘴部纹理。\n- 待机动画包含呼吸、重心摆动、头部微转、手臂摆动与自动眨眼。\n- 点击三格武器会装备对应武器到角色右手，并播放举武器、身体后坐与武器摆动动画。\n')
t=t.replace('- 点击右侧职业卡切换职业，或按 `1` 到 `4`。\n', '- 点击右侧职业卡切换职业，或按 `1` 到 `4`。\n- 在角色创建页用左右箭头切换头饰、眼睛、嘴巴和配饰，角色会立即更新。\n- 点击“武器展示”中的任意武器格子，会装备武器并播放角色动画。\n')
t=t.replace('- `AvatarStar_cache/audio/wav/ui/`\n', '- `AvatarStar_cache/audio/wav/ui/`\n- `AvatarStar_cache/mesh/character/thirdperson/avatar/head/eye/`\n- `AvatarStar_cache/mesh/character/thirdperson/avatar/head/mouth/`\n')
readme.write_text(t,encoding='utf-8')
print('README updated')
