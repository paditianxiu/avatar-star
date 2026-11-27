extends SceneTree

const SOURCE := "C:/Game/Remake-Game/game-source/AvatarStar_cache/animation/character/gesture/"
const OUTPUT := "res://assets/models/animations/gesture_motion.res"
const FPS := 96.0


func _initialize() -> void:
	var reference = load("res://assets/models/animations/avatar_motion.gltf").instantiate()
	var source_player: AnimationPlayer = reference.find_child("AnimationPlayer", true, false)
	var idle := source_player.get_animation("idle")
	var bone_paths: Dictionary = {}
	var skeleton: Skeleton3D = reference.find_child("Skeleton3D", true, false)
	var skeleton_path := source_player.get_node(source_player.root_node).get_path_to(skeleton)
	for bone_index in range(skeleton.get_bone_count()):
		var bone_name := skeleton.get_bone_name(bone_index)
		bone_paths[bone_name] = NodePath(str(skeleton_path) + ":" + bone_name)
	for index in range(idle.get_track_count()):
		var path := idle.track_get_path(index)
		if path.get_subname_count() == 1:
			bone_paths[str(path.get_subname(0))] = path
	var library := AnimationLibrary.new()
	var inventory: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/item_inventory.json"))
	for item in inventory:
		if item.kind != "gesture":
			continue
		var file := FileAccess.open(SOURCE + str(item.id) + ".anim", FileAccess.READ)
		if file == null or file.get_32() != 0x500:
			push_error("Missing original gesture: " + str(item.id))
			quit(1)
			return
		var track_count := file.get_32()
		var clip := Animation.new()
		clip.resource_name = item.id
		clip.loop_mode = Animation.LOOP_NONE
		var length := 0.0
		for index in range(track_count):
			var name_length := file.get_32()
			var name_buffer := file.get_buffer(name_length)
			var terminator := name_buffer.find(0)
			var bone := name_buffer.slice(0, terminator if terminator >= 0 else name_buffer.size()).get_string_from_utf8()
			var frames := file.get_32()
			var floats := file.get_32()
			if floats != frames * 7 or not bone_paths.has(bone):
				reference.free()
				push_error("Invalid original gesture track: " + str(item.id) + "/" + bone)
				quit(1)
				return
			var position_track := clip.add_track(Animation.TYPE_POSITION_3D)
			var rotation_track := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(position_track, bone_paths[bone])
			clip.track_set_path(rotation_track, bone_paths[bone])
			var previous := Quaternion.IDENTITY
			for frame in range(frames):
				var position := Vector3(file.get_float(), file.get_float(), file.get_float())
				var rotation := Quaternion(file.get_float(), file.get_float(), file.get_float(), file.get_float()).normalized()
				if frame > 0 and previous.dot(rotation) < 0:
					rotation = -rotation
				var time := frame / FPS
				clip.position_track_insert_key(position_track, time, position)
				clip.rotation_track_insert_key(rotation_track, time, rotation)
				previous = rotation
			length = maxf(length, (frames - 1) / FPS)
		file.close()
		clip.length = length
		library.add_animation(item.id, clip)
		print("EXPORTED ", item.id, " duration=", length, " tracks=", clip.get_track_count())
	reference.free()
	var result := ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("GESTURE EXPORT ", "PASSED" if result == OK and library.get_animation_list().size() == 14 else "FAILED")
	quit(0 if result == OK and library.get_animation_list().size() == 14 else 1)
