extends SceneTree

const Battle = preload("res://scripts/battle_session.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_verify")


func _verify() -> void:
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/battle/maps.json"))
	var inventory: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/weapon_inventory.json"))
	var smg: Dictionary = inventory.filter(func(item): return item.id == "smg_01")[0]
	var character := {"name": "资源验证", "class": "guardian", "body_type": 1, "headwear": 0, "eyes": 0, "mouth": 0, "accessory": 0}
	for key in maps:
		var battle = Battle.new()
		root.add_child(battle)
		battle.start(character, {"map": {"id": key}}, [smg])
		if not battle.running:
			await battle.loaded
		battle.set_paused(false)
		for frame in range(40):
			await physics_frame
		var floor_ok: bool = battle.player.is_on_floor()
		if not floor_ok:
			failures += 1
			push_error("Map spawn has no floor: " + key + " at " + str(battle.player.position))
		print("MAP ", key, " floor=", floor_ok, " collisions=", battle.collision_count, " spawn=", battle.spawn_point)
		if key == "level11":
			var sets := {}
			for weapon in battle.player.avatar.weapon_catalog:
				var animation_set: String = battle.player.avatar.weapon_catalog[weapon].animation_set
				if sets.has(animation_set):
					continue
				sets[animation_set] = true
				battle.player.avatar.set_weapon(weapon)
				for clip in ["idle", "forward", "shoot"]:
					battle.player.avatar.play_combat(clip, true)
					battle.player.avatar.animation_player.advance(0.1)
					if not battle.player.avatar.animation_player.has_animation("combat/" + clip):
						failures += 1
						push_error("Missing combat clip " + animation_set + ":" + clip)
			print("COMBAT SETS ", sets.size())
		battle.queue_free()
		await process_frame
	print("BATTLE ASSETS ", "PASSED" if failures == 0 else "FAILED", " failures=", failures, " maps=", maps.size())
	quit(0 if failures == 0 else 1)
