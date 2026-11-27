from pathlib import Path
p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\avatar_preview.gd')
t=p.read_text(encoding='utf-8')
t=t.replace('\t_build_head()\n\t_build_headwear()\n\t_build_accessory()\n\t_build_weapon(equipped_weapon)', '\t_build_head()\n\t_build_weapon(equipped_weapon)')
t=t.replace('\t\t\t_add_cylinder(headwear_root, Vector3(0.0, 0.39, -0.02), 0.39, 0.14, outfit, "CapCrown")\n\t\t\t_add_cylinder(headwear_root, Vector3(0.0, 0.315, -0.02), 0.405, 0.045, trim, "CapBand")\n\t\t\t_add_box(headwear_root, Vector3(0.56, 0.045, 0.28), Vector3(0.0, 0.305, 0.2), outfit, "CapBrim", 0.5)', '\t\t\tvar cap_color := trim.darkened(0.56)\n\t\t\t_add_cylinder(headwear_root, Vector3(0.0, 0.39, -0.02), 0.39, 0.14, cap_color, "CapCrown")\n\t\t\t_add_cylinder(headwear_root, Vector3(0.0, 0.315, -0.02), 0.405, 0.045, trim, "CapBand")\n\t\t\t_add_box(headwear_root, Vector3(0.56, 0.045, 0.28), Vector3(0.0, 0.305, 0.2), outfit, "CapBrim", 0.5)')
p.write_text(t,encoding='utf-8')

p=Path(r'C:\Users\padi\Documents\avatar-star\scripts\character_creation.gd')
t=p.read_text(encoding='utf-8')
t=t.replace('\tif page_tween and page_tween.is_valid():\n\t\tpage_tween.kill()\n\tpage_tween = create_tween().set_parallel(true)\n\tpage_tween.tween_property(background, "modulate:a", 0.0, 0.2)', '\tif page_tween and page_tween.is_valid():\n\t\tpage_tween.kill()\n\tif avatar_preview:\n\t\tavatar_preview.set_active(false)\n\tpage_tween = create_tween().set_parallel(true)\n\tpage_tween.tween_property(background, "modulate:a", 0.0, 0.2)')
t=t.replace('\tpage_tween.tween_property(footer, "modulate:a", 0.0, 0.14)\n\tpage_tween.tween_property(portrait_stage, "modulate:a", 0.0, 0.14)', '\tpage_tween.tween_property(footer, "modulate:a", 0.0, 0.14)\n\tpage_tween.tween_property(viewport_container, "modulate:a", 0.0, 0.14)')
p.write_text(t,encoding='utf-8')
print('patched')
