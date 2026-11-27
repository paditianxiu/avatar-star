extends "res://scripts/avatar_preview.gd"

static var combat_catalog: Dictionary = {}
static var combat_libraries: Dictionary = {}
var combat_clip := ""
var combat_action_time := 0.0


func prepare(data: Dictionary) -> void:
	configure(str(data["class"]), int(data.body_type))
	apply_appearance(data, false)
	if model_tween and model_tween.is_valid():
		model_tween.kill()
	visual_root.scale = Vector3.ONE
	visual_root.rotation = Vector3.ZERO
	if combat_catalog.is_empty():
		combat_catalog = JSON.parse_string(FileAccess.get_file_as_string("res://assets/battle/motion.json"))


func set_weapon(resource_name: String, animate_switch: bool = false) -> void:
	# Release evaluated tracks before their weapon nodes/libraries are replaced.
	# Otherwise a blend from a melee strike can retain the freed prop rig.
	for player in [animation_player, weapon_animation_player]:
		if is_instance_valid(player):
			player.stop(true)
			player.clear_caches()
	equip_weapon(resource_name, false)
	var info: Dictionary = weapon_catalog.get(resource_name, {})
	var animation_set := str(info.get("animation_set", "smg_01"))
	var paths: Dictionary = combat_catalog.get(animation_set, {})
	_install_library(animation_player, str(paths.get("avatar", "")))
	if weapon_animation_player:
		_install_library(weapon_animation_player, str(paths.get("prop", "")))
	combat_clip = ""
	combat_action_time = 0
	if animate_switch and animation_player.has_animation("combat/switch"):
		action("switch", animation_player.get_animation("combat/switch").length)
	else:
		play_combat("idle")


func _install_library(player: AnimationPlayer, path: String) -> void:
	if player == null:
		return
	player.stop(true)
	player.clear_caches()
	if player.has_animation_library("combat"):
		player.remove_animation_library("combat")
	if path.is_empty():
		return
	if not combat_libraries.has(path):
		var source = (load(path) as PackedScene).instantiate()
		var source_player := source.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var library := source_player.get_animation_library("").duplicate(true) as AnimationLibrary
		for clip in library.get_animation_list():
			library.get_animation(clip).loop_mode = Animation.LOOP_NONE if clip in ["switch", "shoot", "reload", "jump", "fall"] or str(clip).begins_with("melee_") else Animation.LOOP_LINEAR
		combat_libraries[path] = library
		source.free()
	player.add_animation_library("combat", combat_libraries[path])


func play_combat(clip: String, restart: bool = false) -> void:
	if not animation_player:
		return
	var key := "combat/" + clip
	if not animation_player.has_animation(key):
		key = "combat/idle"
	if not animation_player.has_animation(key):
		return
	if combat_clip == key and animation_player.is_playing() and not restart:
		return
	combat_clip = key
	# Both hands of a shield are in root space; blending two independent rigs
	# would briefly detach the shield from the matching character hand poses.
	var blend := 0.0 if is_instance_valid(weapon_attachment) and weapon_attachment.bone_name == "root" else 0.08
	animation_player.play(key, blend)
	if restart:
		animation_player.seek(0.0, true)
	if weapon_animation_player:
		var prop_key := key if weapon_animation_player.has_animation(key) else "hold"
		if weapon_animation_player.has_animation(prop_key):
			weapon_animation_player.play(prop_key, blend)
			if restart:
				weapon_animation_player.seek(0.0, true)


func locomotion(clip: String, delta: float) -> void:
	combat_action_time = maxf(0, combat_action_time - delta)
	if combat_action_time <= 0:
		play_combat(clip)


func action(clip: String, duration: float) -> void:
	combat_action_time = duration
	play_combat(clip, true)


func resume_action(clip: String, elapsed: float, remaining: float) -> void:
	action(clip, remaining)
	var key := "combat/" + clip
	for player in [animation_player, weapon_animation_player]:
		if is_instance_valid(player) and player.current_animation == key:
			player.seek(clampf(elapsed, 0.0, player.get_animation(key).length), true)


func is_switching() -> bool:
	return combat_clip == "combat/switch" and combat_action_time > 0.0


func clip_duration(clip: String, fallback: float = 0.6) -> float:
	var key := "combat/" + clip
	return animation_player.get_animation(key).length if animation_player.has_animation(key) else fallback
