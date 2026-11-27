from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\character_creation.gd')
text=p.read_text(encoding='utf-8')

def replace_between(start, end, replacement, include_end=False):
    global text
    a=text.index(start)
    b=text.index(end, a)
    if include_end:
        text=text[:a]+replacement+text[b:]
    else:
        text=text[:a]+replacement+text[b:]

def replace_once(old,new):
    global text
    if old not in text:
        raise SystemExit(f'missing marker: {old[:80]}')
    text=text.replace(old,new,1)

replace_once('signal message(text: String)\n', 'signal message(text: String)\n\nconst AvatarPreviewScript = preload("res://scripts/avatar_preview.gd")\n')

replace_once('var model_root: Node3D\nvar model_idle_tween: Tween\n', 'var avatar_preview: Node3D\nvar model_idle_tween: Tween\n')
replace_once('var weapon_nodes: Array[Control] = []\n', 'var weapon_nodes: Array[Control] = []\nvar weapon_buttons: Array[TextureButton] = []\nvar weapon_selection_glows: Array[Panel] = []\nvar weapon_paths: Array = []\nvar selected_weapon_index := 0\n')

replace_once('\tappearance = {"headwear": 1, "eyes": 1, "mouth": 1, "accessory": 1}\n\tif classes[class_index]["key"] == "biochemist":\n\t\tappearance["eyes"] = 0\n\t\tappearance["mouth"] = 0\n', '\tappearance = {"headwear": 0, "eyes": 0, "mouth": 0, "accessory": 0}\n')

replace_once('\t_build_stage()\n\t_build_left_panel()', '\t_build_model_viewport()\n\t_build_stage()\n\t_build_left_panel()')

new_viewport='''func _build_model_viewport() -> void:
\tviewport_container = SubViewportContainer.new()
\tviewport_container.position = Vector2(305, 68)
\tviewport_container.size = Vector2(840, 824)
\tviewport_container.stretch = true
\tviewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
\tviewport_container.z_index = 2
\tadd_child(viewport_container)

\tviewport = SubViewport.new()
\tviewport.size = Vector2i(840, 824)
\tviewport.transparent_bg = true
\tviewport.own_world_3d = true
\tviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
\tviewport.msaa_3d = Viewport.MSAA_4X
\tviewport_container.add_child(viewport)

\tvar environment_node := WorldEnvironment.new()
\tvar environment := Environment.new()
\tenvironment.background_mode = Environment.BG_CLEAR_COLOR
\tenvironment.background_color = Color(0, 0, 0, 0)
\tenvironment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
\tenvironment.ambient_light_color = Color(0.72, 0.84, 1.0)
\tenvironment.ambient_light_energy = 0.78
\tenvironment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
\tenvironment.glow_enabled = true
\tenvironment.glow_intensity = 0.42
\tenvironment.glow_bloom = 0.07
\tenvironment_node.environment = environment
\tviewport.add_child(environment_node)

\tvar camera := Camera3D.new()
\tcamera.projection = Camera3D.PROJECTION_ORTHOGONAL
\tcamera.size = 2.2
\tcamera.position = Vector3(0, 1.68, 3.4)
\tcamera.current = true
\tviewport.add_child(camera)
\tcamera.look_at(Vector3(0, 1.68, 0), Vector3.UP)

\tvar key_light := DirectionalLight3D.new()
\tkey_light.rotation_degrees = Vector3(-24, -28, 0)
\tkey_light.light_color = Color(1.0, 0.96, 0.88)
\tkey_light.light_energy = 1.85
\tviewport.add_child(key_light)

\tvar fill_light := DirectionalLight3D.new()
\tfill_light.rotation_degrees = Vector3(12, 36, 0)
\tfill_light.light_color = Color(0.45, 0.8, 1.0)
\tfill_light.light_energy = 1.15
\tviewport.add_child(fill_light)

\tvar rim_light := DirectionalLight3D.new()
\trim_light.rotation_degrees = Vector3(-8, 168, 0)
\trim_light.light_color = Color(0.35, 1.0, 0.95)
\trim_light.light_energy = 0.95
\tviewport.add_child(rim_light)

\tavatar_preview = AvatarPreviewScript.new()
\tavatar_preview.name = "AvatarPreview"
\tviewport.add_child(avatar_preview)
\tavatar_preview.configure(classes[class_index]["key"])


'''
replace_between('func _build_model_viewport() -> void:\n', 'func _build_stage() -> void:\n', new_viewport)

new_stage='''func _build_stage() -> void:
\t# The old portrait remains as a hidden fallback. The live 3D avatar now owns
\t# the stage, so appearance and weapon controls can update visible geometry.
\tportrait_stage = TextureRect.new()
\tportrait_stage.visible = false
\tportrait_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
\tadd_child(portrait_stage)


'''
replace_between('func _build_stage() -> void:\n', 'func _build_left_panel() -> void:\n', new_stage)

new_weapon_panel='''func _build_weapon_panel() -> void:
\tweapon_panel = Control.new()
\tweapon_panel.position = Vector2(881, 661)
\tweapon_panel.size = Vector2(248, 136)
\tweapon_panel.z_index = 5
\tadd_child(weapon_panel)
\t_nine_patch(weapon_panel, "res://assets/settings/panel_inner.png", Vector2.ZERO, Vector2(248, 136), 20, 20, 20, 20)
\t_section_title(weapon_panel, "武器展示", Vector2(16, 8), Vector2(216, 31))
\tfor index in range(3):
\t\tvar slot := Control.new()
\t\tslot.position = Vector2(9 + index * 79, 49)
\t\tslot.size = Vector2(72, 72)
\t\tweapon_panel.add_child(slot)
\t\t_texture_rect(slot, "res://assets/weapons/bg_0%d.png" % (index + 1), Vector2.ZERO, slot.size)

\t\tvar glow := Panel.new()
\t\tglow.position = Vector2(-3, -3)
\t\tglow.size = Vector2(78, 78)
\t\tglow.mouse_filter = Control.MOUSE_FILTER_IGNORE
\t\tvar glow_style := StyleBoxFlat.new()
\t\tglow_style.bg_color = Color(0.2, 0.95, 0.88, 0.08)
\t\tglow_style.border_color = Color("#7affef")
\t\tglow_style.border_width_left = 3
\t\tglow_style.border_width_top = 3
\t\tglow_style.border_width_right = 3
\t\tglow_style.border_width_bottom = 3
\t\tglow_style.corner_radius_top_left = 8
\t\tglow_style.corner_radius_top_right = 8
\t\tglow_style.corner_radius_bottom_left = 8
\t\tglow_style.corner_radius_bottom_right = 8
\t\tglow.add_theme_stylebox_override("panel", glow_style)
\t\tglow.visible = false
\t\tslot.add_child(glow)
\t\tweapon_selection_glows.append(glow)

\t\tvar button := TextureButton.new()
\t\tbutton.texture_normal = load("res://assets/weapons/pistol.png")
\t\tbutton.texture_hover = button.texture_normal
\t\tbutton.texture_pressed = button.texture_normal
\t\tbutton.ignore_texture_size = true
\t\tbutton.stretch_mode = TextureButton.STRETCH_SCALE
\t\tbutton.position = Vector2.ZERO
\t\tbutton.size = slot.size
\t\tbutton.pivot_offset = slot.size * 0.5
\t\tbutton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
\t\tbutton.pressed.connect(_select_weapon.bind(index, true))
\t\tbutton.mouse_entered.connect(func() -> void: hover_audio.play())
\t\tslot.add_child(button)
\t\tweapon_buttons.append(button)
\t\tweapon_nodes.append(slot)


'''
replace_between('func _build_weapon_panel() -> void:\n', 'func _build_footer() -> void:\n', new_weapon_panel)

replace_once('\tportrait_stage.texture = load("res://assets/creation/%s_portrait.png" % data["key"])\n\t_update_weapons(data["key"])\n', '\tif avatar_preview:\n\t\tavatar_preview.configure(data["key"])\n\t_update_weapons(data["key"])\n')

# Replace obsolete imported-glTF helpers with weapon selection logic.
start='func _load_model(key: String) -> void:\n'
end='func _update_weapons(key: String) -> void:\n'
selection='''func _select_weapon(index: int, animated: bool = true) -> void:
\tif weapon_paths.is_empty():
\t\treturn
\tselected_weapon_index = clampi(index, 0, weapon_paths.size() - 1)
\tfor slot_index in range(weapon_selection_glows.size()):
\t\tweapon_selection_glows[slot_index].visible = slot_index == selected_weapon_index
\tif avatar_preview:
\t\tavatar_preview.equip_weapon(weapon_paths[selected_weapon_index], animated)
\tif animated:
\t\tclick_audio.play()
\t\tvar button := weapon_buttons[selected_weapon_index]
\t\tbutton.scale = Vector2(0.82, 0.82)
\t\tcreate_tween().tween_property(button, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


'''
replace_between(start,end,selection)

new_update='''func _update_weapons(key: String) -> void:
\tweapon_paths = {
\t\t"guardian": ["crossbow", "pistol", "knives"],
\t\t"assassin": ["pistol", "sniperrifle", "knives"],
\t\t"gunner": ["grenade", "rpg", "machinegun"],
\t\t"biochemist": ["shotgun", "machinegun", "knives"],
\t}.get(key, ["pistol", "knives", "crossbow"])
\tfor index in range(weapon_buttons.size()):
\t\tvar button := weapon_buttons[index]
\t\tbutton.texture_normal = load("res://assets/weapons/%s.png" % weapon_paths[index])
\t\tbutton.texture_hover = button.texture_normal
\t\tbutton.texture_pressed = button.texture_normal
\t\tbutton.modulate.a = 0.0
\t\tbutton.scale = Vector2(0.72, 0.72)
\t\tvar tween := create_tween().set_parallel(true)
\t\ttween.tween_property(button, "modulate:a", 1.0, 0.2).set_delay(index * 0.045)
\t\ttween.tween_property(button, "scale", Vector2.ONE, 0.28).set_delay(index * 0.045).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
\t_select_weapon(0, false)


'''
replace_between('func _update_weapons(key: String) -> void:\n', 'func _play_enter() -> void:\n', new_update)

new_enter='''func _play_enter() -> void:
\tif page_tween and page_tween.is_valid():
\t\tpage_tween.kill()
\tbackground.modulate.a = 0.0
\tleft_panel.modulate.a = 0.0
\tleft_panel.position.x = -35.0
\tright_panel.modulate.a = 0.0
\tright_panel.position.x = 860.0
\tweapon_panel.modulate.a = 0.0
\tweapon_panel.position.y = 692.0
\tfooter.modulate.a = 0.0
\tviewport_container.modulate.a = 0.0
\tviewport_container.position.y = 92.0
\tpage_tween = create_tween().set_parallel(true)
\tpage_tween.tween_property(background, "modulate:a", 1.0, 0.42)
\tpage_tween.tween_property(left_panel, "modulate:a", 1.0, 0.36).set_delay(0.12)
\tpage_tween.tween_property(left_panel, "position:x", 41.0, 0.44).set_delay(0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
\tpage_tween.tween_property(right_panel, "modulate:a", 1.0, 0.36).set_delay(0.2)
\tpage_tween.tween_property(right_panel, "position:x", 810.0, 0.46).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
\tpage_tween.tween_property(weapon_panel, "modulate:a", 1.0, 0.34).set_delay(0.3)
\tpage_tween.tween_property(weapon_panel, "position:y", 661.0, 0.4).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
\tpage_tween.tween_property(footer, "modulate:a", 1.0, 0.26).set_delay(0.25)
\tpage_tween.tween_property(viewport_container, "modulate:a", 1.0, 0.5).set_delay(0.08)
\tpage_tween.tween_property(viewport_container, "position:y", 68.0, 0.58).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
\tif avatar_preview:
\t\tavatar_preview.set_active(true)
\t\tavatar_preview.play_entrance()


'''
replace_between('func _play_enter() -> void:\n', 'func _select_body_type(index: int) -> void:\n', new_enter)

replace_once('\tvar target_scale := Vector2.ONE if body_type == 1 else Vector2(0.975, 1.012)\n\tif animated:\n\t\tcreate_tween().tween_property(portrait_stage, "scale", target_scale, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)\n\telse:\n\t\tportrait_stage.scale = target_scale\n', '\tif avatar_preview:\n\t\tavatar_preview.set_body_type(body_type, animated)\n')

replace_once('\tvar maximum := 2 if key == "eyes" or key == "mouth" else 3\n\tappearance[key] = posmod(int(appearance[key]) + direction, maximum + 1)\n\tappearance_value_labels[row].text = str(appearance[key])\n', '\tvar maximum := 3\n\tappearance[key] = posmod(int(appearance[key]) + direction, maximum + 1)\n\tappearance_value_labels[row].text = str(appearance[key] + 1)\n')

replace_once('''func _apply_appearance(animated: bool) -> void:
\tfor row in range(appearance_value_labels.size()):
\t\tappearance_value_labels[row].text = str(appearance[APPEARANCE_KEYS[row]])
\tif animated:
\t\tvar pulse := create_tween()
\t\tpulse.tween_property(portrait_stage, "modulate", Color(1.08, 1.08, 1.08, 1.0), 0.08)
\t\tpulse.tween_property(portrait_stage, "modulate", Color.WHITE, 0.14)
''','''func _apply_appearance(animated: bool) -> void:
\tfor row in range(appearance_value_labels.size()):
\t\tappearance_value_labels[row].text = str(int(appearance[APPEARANCE_KEYS[row]]) + 1)
\tif not avatar_preview:
\t\treturn
\tavatar_preview.set_headwear(int(appearance["headwear"]), animated)
\tavatar_preview.set_eyes(int(appearance["eyes"]), animated)
\tavatar_preview.set_mouth(int(appearance["mouth"]), animated)
\tavatar_preview.set_accessory(int(appearance["accessory"]), animated)
''')

# Default numeric boxes should display 1 while storing zero-based indices.
replace_once('\t\tvar value_label := _label(value_box, "1", Vector2.ZERO, value_box.size, 15, Color("#e8d8bc"))\n', '\t\tvar value_label := _label(value_box, "1", Vector2.ZERO, value_box.size, 15, Color("#e8d8bc"))\n')
replace_once('\t\tappearance_values[APPEARANCE_KEYS[index]] = 1\n', '\t\tappearance_values[APPEARANCE_KEYS[index]] = 0\n')

p.write_text(text,encoding='utf-8')
print('patched', p)
