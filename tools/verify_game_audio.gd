extends SceneTree

const GameAudio = preload("res://scripts/game_audio.gd")
const Store = preload("res://scripts/player_store.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_verify")


func check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)


func _verify() -> void:
	var paths: Dictionary = {}
	var music_paths: Array[String] = []
	for page in GameAudio.MUSIC:
		var path := "res://assets/audio/music/%s.wav" % GameAudio.MUSIC[page]
		check(not music_paths.has(path), "distinct page music: " + page)
		music_paths.append(path)
		paths[path] = true
		paths["res://assets/audio/ui/%s.wav" % GameAudio.PAGE_CUES[page]] = true
	var inventory: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/weapon_inventory.json"))
	var weapon_sounds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/weapon_audio.json"))
	check(inventory.size() == weapon_sounds.size(), "weapon sound manifest covers complete inventory")
	for weapon in inventory:
		var swap := GameAudio.weapon_sound(weapon.id)
		check(not swap.is_empty(), "weapon has swap cue: " + weapon.id)
		paths[swap] = true
		var reload := GameAudio.weapon_sound(weapon.id, "reload")
		if not reload.is_empty():
			paths[reload] = true
	var ambience: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/map_ambience.json"))
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/battle/maps.json"))
	for map_id in maps:
		check(ambience.has(map_id), "map has source ambience: " + map_id)
		if ambience.has(map_id):
			paths[ambience[map_id]] = true
	for path in paths:
		var stream := load(path) as AudioStreamWAV
		check(stream != null and stream.get_length() > 0.01, "audio resource decodes: " + path)
	if OS.get_cmdline_user_args().has("--mix"):
		await _verify_mixer()
	print("AUDIO CHECKS ", "PASSED" if failures == 0 else "FAILED", " weapons=", inventory.size(), " maps=", maps.size(), " unique_files=", paths.size(), " failures=", failures)
	quit(0 if failures == 0 else 1)


func _verify_mixer() -> void:
	var store = Store.new()
	var path := "res://artifacts/verify-audio.sqlite3"
	check(store.open(path, false), "isolated audio test database opens")
	for row in store.characters():
		store.delete_character(int(row.id))
	store.create_character({"name": "声音测试", "class": "guardian", "body_type": 1})
	store.close()
	var main = load("res://main.tscn").instantiate()
	main.database_path_override = path
	root.add_child(main)
	main._enter_lobby(main.player_store.characters()[0])
	await create_timer(0.5).timeout
	main.page_audio.stop()
	main.click_audio.stop()
	main.select_audio.stop()
	var bus := AudioServer.get_bus_index("Sound Effect")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	AudioServer.set_bus_mute(bus, false)
	AudioServer.set_bus_volume_db(bus, 0)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.0
	var effect_index := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, capture)
	var avatar = main.lobby.stage.avatar
	for weapon_id in ["smg_01", "shield_01"]:
		avatar.equip_weapon(weapon_id, false)
		capture.clear_buffer()
		avatar.play_weapon_switch()
		await create_timer(0.25).timeout
		var frames := capture.get_buffer(capture.get_frames_available())
		var peak := 0.0
		for sample in frames:
			peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
		check(peak > 0.0001, "preview swap reaches actual Sound Effect mixer: " + weapon_id)
		print("MIXER ", weapon_id, " frames=", frames.size(), " peak=", peak)
		avatar.weapon_audio.stop()
	AudioServer.remove_bus_effect(bus, effect_index)
	main.queue_free()
	await process_frame
