from pathlib import Path
# Improve the mouth crop: use the clean smiling line instead of the open rectangle.
p=Path(r'C:\Users\padi\Documents\avatar-star\tools\extract_face_assets.py')
t=p.read_text(encoding='utf-8')
t=t.replace('MOUTH_RECT = (64, 416, 196, 480)', 'MOUTH_RECT = (60, 164, 200, 212)')
p.write_text(t,encoding='utf-8')

p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\avatar_preview.gd')
t=p.read_text(encoding='utf-8')
# Softer colors and less clipped lighting.
for old,new in {
 'Color("#efb48f")':'Color("#d99a78")',
 'Color("#edb28f")':'Color("#d79979")',
 'Color("#e7a976")':'Color("#d49365")',
 'Color("#d7a086")':'Color("#c58e78")',
 'Color("#49e2cf")':'Color("#3ccec0")',
 'Color("#20aa9d")':'Color("#16877f")',
 'Color("#bd7be8")':'Color("#a967d2")',
 'Color("#743b96")':'Color("#5f347d")',
 'Color("#ffd34d")':'Color("#e8b93f")',
 'Color("#c27a21")':'Color("#9a651e")',
}.items():
    t=t.replace(old,new)
# Keep the character at the reference position, slightly right of center.
t=t.replace('\tavatar_preview = AvatarPreviewScript.new()\n\tavatar_preview.name = "AvatarPreview"\n', '\tavatar_preview = AvatarPreviewScript.new()\n\tavatar_preview.name = "AvatarPreview"\n') if False else t
# Eye + mouth placement.
t=t.replace('Vector3(-0.175, 0.01, 0.445), Vector2(0.26, 0.19)', 'Vector3(-0.19, 0.01, 0.455), Vector2(0.34, 0.23)')
t=t.replace('Vector3(0.175, 0.01, 0.445), Vector2(0.26, 0.19)', 'Vector3(0.19, 0.01, 0.455), Vector2(0.34, 0.23)')
t=t.replace('Vector3(0.0, -0.2, 0.455), Vector2(0.25, 0.105)', 'Vector3(0.0, -0.19, 0.462), Vector2(0.19, 0.085)')
# Fix blinking scale and always restore fully open eyes.
t=t.replace('eye_left.scale.y = 0.19 * factor\n\t\tif eye_right:\n\t\t\teye_right.scale.y = 0.19 * factor', 'eye_left.scale.y = factor\n\t\tif eye_right:\n\t\t\teye_right.scale.y = factor')
t=t.replace('\t\telse:\n\t\t\tblink_phase = -1.0\n\t\tif eye_left:', '\t\telse:\n\t\t\tblink_phase = -1.0\n\t\t\tif eye_left:\n\t\t\t\teye_left.scale.y = 1.0\n\t\t\tif eye_right:\n\t\t\t\teye_right.scale.y = 1.0\n\t\tif eye_left:')
# Make the equipped weapon smaller and tucked closer to the hand.
t=t.replace('weapon_rig.position = Vector3(-0.02, 0.0, -0.02)', 'weapon_rig.position = Vector3(-0.03, -0.01, 0.02)')
t=t.replace('weapon_rig.scale = Vector3(1.15, 1.15, 1.15)', 'weapon_rig.scale = Vector3(0.82, 0.82, 0.82)')
# Idle weapon recoil should modify a temporary offset, not accumulate into the socket.
t=t.replace('\t\tweapon_rig.position.z = -0.02 * kick', '\t\tpass')
p.write_text(t,encoding='utf-8')

p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\character_creation.gd')
t=p.read_text(encoding='utf-8')
# Lighting/framing and slight model offset to match the original composition.
t=t.replace('environment.ambient_light_energy = 0.78', 'environment.ambient_light_energy = 0.46')
t=t.replace('environment.glow_intensity = 0.42', 'environment.glow_intensity = 0.16')
t=t.replace('environment.glow_bloom = 0.07', 'environment.glow_bloom = 0.03')
t=t.replace('key_light.light_energy = 1.85', 'key_light.light_energy = 0.95')
t=t.replace('fill_light.light_energy = 1.15', 'fill_light.light_energy = 0.55')
t=t.replace('rim_light.light_energy = 0.95', 'rim_light.light_energy = 0.55')
t=t.replace('\tavatar_preview.name = "AvatarPreview"\n\tviewport.add_child(avatar_preview)', '\tavatar_preview.name = "AvatarPreview"\n\tavatar_preview.position.x = 0.24\n\tviewport.add_child(avatar_preview)')
# The original creation screen starts with all weapon cards visible but no weapon equipped.
t=t.replace('\t_select_weapon(0, false)\n\n\nfunc _play_enter()', '\tselected_weapon_index = -1\n\tfor glow in weapon_selection_glows:\n\t\tglow.visible = false\n\tif avatar_preview:\n\t\tavatar_preview.equip_weapon("", false)\n\n\nfunc _play_enter()')
p.write_text(t,encoding='utf-8')
print('patched')
