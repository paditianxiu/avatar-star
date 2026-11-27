extends RefCounted

const MUSIC := {
	"class": "battle_ready", "creation": "character_selection", "selection": "lobby_2",
	"backpack": "lobby", "map": "mu_fortress", "practice": "mu_fortress_full",
	"room": "theme_room", "battle": "theme_battle",
	"enhancement": "lobby_2",
}
const PAGE_CUES := {
	"class": "char_select", "creation": "menu1st_3", "selection": "char_change",
	"backpack": "inventory", "map": "ui-bu_fortresstone_se1", "practice": "menu2nd_3",
	"room": "roomenter", "battle": "game_launch",
	"enhancement": "weapon_put",
}

static var weapon_sounds: Dictionary = {}


static func weapon_sound(weapon_id: String, action: String = "swap") -> String:
	if weapon_sounds.is_empty():
		weapon_sounds = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/weapon_audio.json"))
	return str(weapon_sounds.get(weapon_id, {}).get(action, ""))


static func looped_stream(path: String) -> AudioStreamWAV:
	var stream := load(path) as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


static func play(player: AudioStreamPlayer, path: String) -> void:
	if path.is_empty():
		return
	player.stream = load(path)
	player.play()
