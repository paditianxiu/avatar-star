extends Control

signal inventory_changed
const UI = preload("res://scripts/game_ui.gd")
const DRAWER_IDS := ["baoxiang_jin", "baoxiang_yin", "baoxiang_tong"]
const RESULT_DURATION := 5.0
const RESULT_FADE_OUT := 0.2
const SWITCH_DURATION := 0.3
var supplies
var character_id := 0
var chest_id := "baoxiang_jin"
var selected_stack := 0
var busy := false
var generation := 0
var machine: Control
var drawers: Control
var drawer_nodes: Dictionary = {}
var drawer_buttons: Dictionary = {}
var switch_tween: Tween
var opening_tween: Tween
var switching := false
var gift: Control
var big_box: TextureRect
var small_box: TextureRect
var small_key: TextureRect
var title: Label
var box_count: Label
var key_count: Label
var progress_text: Label
var progress_fill: ColorRect
var open_button: Button
var ten_button: Button
var milestones: Array[Button] = []
var milestone_labels: Array[Label] = []
var status: Label
var result_banner: Control
var result_items: Array = []
var result_timer: Timer
var result_tween: Tween
var preview: Control
var preview_grid: Control
var preview_page_label: Label
var preview_title: Label
var preview_rows: Array = []
var preview_page := 0
var preview_previous: Button
var preview_next: Button
var purchase: Control
var purchase_text: Label
var purchase_confirm: Button
var audio: AudioStreamPlayer
var click_audio: AudioStreamPlayer


func _ready() -> void:
	size = Vector2(1200, 900)
	z_index = 70
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.56)
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	drawers = Control.new()
	drawers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(drawers)
	_build_drawers()
	machine = UI.skin(self, "openBox_004", Rect2(393, 103, 428, 480))
	big_box = UI.texture(machine, "res://assets/lobby/skin_baoxiang_jin_close.png", Rect2(98, 116, 251, 206))
	title = UI.label(machine, "黄金宝箱", Rect2(135, 28, 180, 20), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(machine, "", Rect2(360, 26, 24, 24), close, "lookInfo_002").tooltip_text = "关闭"
	open_button = UI.button(machine, "", Rect2(93, 303, 70, 71), _open_boxes.bind(1), "openBox_005")
	open_button.tooltip_text = "开启：消耗1个宝箱和1把对应钥匙"
	ten_button = UI.button(machine, "", Rect2(288, 303, 70, 71), _open_boxes.bind(10), "openBox_006")
	ten_button.tooltip_text = "十连开：消耗10个宝箱和10把对应钥匙"
	small_box = UI.texture(machine, "res://assets/lobby/items/baoxiang_jin.png", Rect2(185, 360, 40, 40))
	small_key = UI.texture(machine, "res://assets/lobby/items/yaoshi_jin.png", Rect2(185, 396, 40, 40))
	box_count = UI.label(machine, "", Rect2(228, 373, 75, 20), 16)
	key_count = UI.label(machine, "", Rect2(228, 406, 75, 20), 16)
	UI.button(machine, "购买钥匙", Rect2(92, 395, 80, 41), _show_purchase, "personalInfo_200", 0, 15)
	UI.button(machine, "查看奖励", Rect2(279, 395, 82, 41), show_pool, "personalInfo_200", 0, 15)
	gift = UI.skin(self, "openBox_004", Rect2(333, 573, 573, 232), 3)
	UI.texture(gift, "res://assets/lobby/skin_baoxiang_progress_cover.png", Rect2(54, 73, 450, 13))
	progress_fill = ColorRect.new()
	progress_fill.position = Vector2(56, 75)
	progress_fill.color = Color("#f5c24d")
	progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gift.add_child(progress_fill)
	progress_text = UI.label(gift, "0/150", Rect2(54, 67, 450, 25), 14, Color("#ff4936"), HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(5):
		var x: int = [60, 149, 238, 330, 416][i]
		var button := UI.button(gift, "", Rect2(x, 84, 80, 80), _claim.bind(i), "openBox_007", i)
		milestones.append(button)
		milestone_labels.append(UI.label(gift, "", Rect2(x - 6, 49, 92, 22), 12, Color("#ffdf70"), HORIZONTAL_ALIGNMENT_CENTER))
		UI.button(gift, "查看奖励", Rect2(x, 159, 80, 41), show_milestone.bind(i), "personalInfo_200", 0, 14)
	status = UI.label(self, "", Rect2(240, 812, 760, 30), 16, Color("#ffe397"), HORIZONTAL_ALIGNMENT_CENTER)
	result_banner = Control.new()
	result_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(result_banner)
	result_banner.hide()
	result_timer = Timer.new()
	result_timer.one_shot = true
	result_timer.wait_time = RESULT_DURATION - RESULT_FADE_OUT
	result_timer.timeout.connect(_expire_results)
	add_child(result_timer)
	_build_preview()
	_build_purchase()
	audio = AudioStreamPlayer.new()
	audio.stream = load("res://assets/audio/ui/chest_open.wav")
	audio.bus = "Sound Effect"
	audio.volume_db = -10
	add_child(audio)
	click_audio = AudioStreamPlayer.new()
	click_audio.stream = load("res://assets/audio/button_click.wav")
	click_audio.bus = "Sound Effect"
	click_audio.volume_db = -12
	add_child(click_audio)
	hide()


func open(owner_id: int, item: Dictionary) -> void:
	character_id = owner_id
	chest_id = str(item.id)
	selected_stack = int(item.get("stack_id", 0))
	generation += 1
	busy = false
	_stop_switch_animation()
	if opening_tween:
		opening_tween.kill()
	for drawer in drawer_nodes.values():
		drawer.position.x = 397
	status.text = "每次开启消耗1个宝箱和1把对应钥匙"
	_clear_results()
	preview.hide()
	purchase.hide()
	_update_positions(false)
	_update_chest(true)
	show()
	click_audio.play()


func close() -> void:
	generation += 1
	busy = false
	_stop_switch_animation()
	if opening_tween:
		opening_tween.kill()
	_clear_results()
	hide()
	audio.stop()
	inventory_changed.emit()


func _build_drawers() -> void:
	for i in range(DRAWER_IDS.size()):
		var id: String = DRAWER_IDS[i]
		var drawer := Control.new()
		drawer.name = "Drawer" + str(i)
		drawer.position = Vector2(397, 113 + i * 120)
		drawer.size = Vector2(181, 116)
		drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drawers.add_child(drawer)
		UI.skin(drawer, "openBox_004", Rect2(0, 20, 181, 73), 4)
		UI.skin(drawer, "openBox_004", Rect2(51, 0, 76, 76), 5 + i)
		var caption: String = ["选择金宝箱", "选择银宝箱", "选择铜宝箱"][i]
		drawer_buttons[id] = UI.button(drawer, caption, Rect2(36, 57, 120, 40), _switch_chest.bind(id), "select_box_btn", 0, 15)
		drawer_nodes[id] = drawer


func _stop_switch_animation() -> void:
	if switch_tween:
		switch_tween.kill()
	switching = false
	big_box.modulate = Color.WHITE
	big_box.position = Vector2(98, 116)


func _update_chest(animate: bool = false) -> void:
	_stop_switch_animation()
	var info: Dictionary = supplies.chests[chest_id]
	title.text = info.name
	big_box.position = Vector2(98, 116)
	big_box.texture = load("res://assets/lobby/skin_%s_close.png" % info.resource)
	small_box.texture = load(supplies.by_id[chest_id].icon)
	small_key.texture = load(info.key_icon)
	if animate:
		switching = true
		switch_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		big_box.position.y = 104
		big_box.modulate.a = 0.3
		switch_tween.tween_property(big_box, "position:y", 116.0, SWITCH_DURATION)
		switch_tween.tween_property(big_box, "modulate:a", 1.0, SWITCH_DURATION)
	for id in DRAWER_IDS:
		# Each grade owns its original row. Only its horizontal extension changes.
		var x := 397.0 if id == chest_id else 262.0
		if animate:
			switch_tween.tween_property(drawer_nodes[id], "position:x", x, SWITCH_DURATION)
		else:
			drawer_nodes[id].position.x = x
	if animate:
		switch_tween.chain().tween_callback(func() -> void:
			switching = false
			_refresh_counts()
		)
	_refresh_counts()


func _switch_chest(id: String) -> void:
	if busy:
		return
	chest_id = id
	selected_stack = 0
	_clear_results()
	status.text = "每次开启消耗1个宝箱和1把对应钥匙"
	_update_chest(true)
	if preview.visible:
		show_pool()
	click_audio.play()


func _refresh_counts() -> void:
	var state: Dictionary = supplies.state(character_id, chest_id)
	box_count.text = "x %d" % int(state.boxes)
	key_count.text = "x %d" % int(state.keys)
	open_button.disabled = busy or switching or int(state.available_boxes) < 1 or int(state.available_keys) < 1
	ten_button.disabled = busy or switching or int(state.available_boxes) < 10 or int(state.available_keys) < 10
	for id in DRAWER_IDS:
		drawer_buttons[id].disabled = busy or id == chest_id
	progress_text.text = "%d/150" % int(state.opened)
	progress_fill.size = Vector2(446.0 * minf(1.0, float(state.opened) / 150.0), 9)
	for i in range(5):
		var claimed: bool = (int(state.claimed) & (1 << i)) != 0
		var threshold: int = supplies.chests[chest_id].milestones[i].threshold
		var available := int(state.opened) >= threshold and not claimed
		milestones[i].disabled = busy or not available
		milestones[i].tooltip_text = "累计开启%d次，点击领取" % threshold
		milestone_labels[i].text = "已领取" if claimed else ("点击领取" if available else "")


func _open_boxes(count: int) -> void:
	if busy or switching or purchase.visible:
		return
	busy = true
	var token := generation
	_clear_results()
	big_box.texture = load("res://assets/lobby/skin_%s_close.png" % chest_id)
	var rewards: Array = supplies.open_chest(character_id, chest_id, count, selected_stack)
	_refresh_counts()
	if rewards.is_empty():
		status.text = supplies.error_message
		busy = false
		_refresh_counts()
		return
	inventory_changed.emit()
	status.text = "正在开启宝箱…"
	audio.play()
	opening_tween = create_tween()
	for _i in range(4):
		opening_tween.tween_property(big_box, "position:x", 102.0, 0.055)
		opening_tween.tween_property(big_box, "position:x", 94.0, 0.055)
	opening_tween.tween_property(big_box, "position:x", 98.0, 0.055)
	await opening_tween.finished
	if generation != token:
		return
	big_box.texture = load("res://assets/lobby/skin_%s_open.png" % chest_id)
	_show_results(rewards)
	status.text = "已获得%d件奖励，已放入背包" % rewards.size()
	await get_tree().create_timer(0.25).timeout
	if generation != token:
		return
	busy = false
	_refresh_counts()


func _clear_results() -> void:
	result_timer.stop()
	if result_tween:
		result_tween.kill()
	result_banner.hide()
	result_banner.modulate = Color.WHITE
	result_banner.position = Vector2.ZERO
	result_items.clear()
	for child in result_banner.get_children():
		child.hide()
		child.queue_free()
	if status.text.begins_with("已获得") or status.text == "累计开启奖励已放入背包":
		status.text = "每次开启消耗1个宝箱和1把对应钥匙"


func _dismiss_results() -> void:
	_clear_results()
	big_box.texture = load("res://assets/lobby/skin_%s_close.png" % chest_id)


func _expire_results() -> void:
	# Stop/restart the node Timer and kill its fade when a newer reward arrives.
	# An old opening can never dismiss a newer banner or a reopened dialog.
	if result_tween:
		result_tween.kill()
	result_tween = create_tween()
	result_tween.tween_property(result_banner, "modulate:a", 0.0, RESULT_FADE_OUT)
	result_tween.tween_callback(_dismiss_results)


func _show_results(rewards: Array) -> void:
	_clear_results()
	result_items = rewards.duplicate(true)
	UI.skin(result_banner, "gainGoods_001", Rect2(55, 49, 1090, 195))
	var spacing := 86
	var start := 600 - rewards.size() * spacing / 2
	for i in range(rewards.size()):
		var reward: Dictionary = rewards[i]
		var rect := Rect2(start + i * spacing + 4, 97, 76, 76)
		var button := UI.button(result_banner, "", rect, Callable(), "personalInfo_083")
		for style in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		UI.skin(button, "personalInfo_quality", Rect2(0, 0, 76, 76), 3)
		UI.texture(button, reward.icon, Rect2(3, 3, 70, 70))
		button.tooltip_text = "%s ×%d\n已放入背包" % [reward.name, int(reward.quantity)]
		if int(reward.quantity) > 1:
			UI.label(button, str(int(reward.quantity)), Rect2(4, 53, 67, 20), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.label(result_banner, "恭喜获得！", Rect2(350, 67, 500, 22), 18, Color("#ffe791"), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(result_banner, "奖励已存入背包 · 可继续开启", Rect2(350, 187, 500, 26), 14, Color("#ffdf9b"), HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(result_banner, "", Rect2(1100, 75, 24, 24), _dismiss_results, "lookInfo_002").tooltip_text = "关闭奖励展示"
	result_banner.show()
	result_banner.modulate.a = 0.0
	result_banner.position.y = -12
	result_tween = create_tween().set_parallel(true)
	result_tween.tween_property(result_banner, "modulate:a", 1.0, 0.18)
	result_tween.tween_property(result_banner, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	result_timer.start()


func _claim(index: int) -> void:
	if busy:
		return
	var rewards: Array = supplies.claim(character_id, chest_id, index)
	if rewards.is_empty():
		status.text = supplies.error_message
		return
	_show_results(rewards)
	_refresh_counts()
	inventory_changed.emit()
	status.text = "累计开启奖励已放入背包"
	audio.play()


func _build_preview() -> void:
	preview = UI.skin(self, "openBox_004", Rect2(575, 104, 425, 480), 1)
	preview.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_title = UI.label(preview, "宝箱奖励", Rect2(120, 28, 250, 20), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(preview, "", Rect2(374, 26, 24, 24), _hide_preview, "lookInfo_002")
	preview_grid = Control.new()
	preview_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(preview_grid)
	preview_previous = UI.button(preview, "", Rect2(115, 409, 30, 36), _preview_page.bind(-1), "personalInfo_101")
	preview_page_label = UI.label(preview, "", Rect2(149, 409, 166, 36), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	preview_next = UI.button(preview, "", Rect2(319, 409, 30, 36), _preview_page.bind(1), "personalInfo_102")
	preview.hide()


func show_pool() -> void:
	if busy:
		return
	preview_title.text = supplies.chests[chest_id].name + "奖励"
	preview_rows = supplies.chests[chest_id].pool
	preview_page = 0
	_show_preview()


func show_milestone(index: int) -> void:
	if busy:
		return
	var milestone: Dictionary = supplies.chests[chest_id].milestones[index]
	preview_title.text = "累计%d次开启奖励" % int(milestone.threshold)
	preview_rows = milestone.rewards
	preview_page = 0
	_show_preview()


func _show_preview() -> void:
	_clear_results()
	preview.show()
	_update_positions(true)
	_draw_preview()
	click_audio.play()


func _update_positions(expanded: bool) -> void:
	machine.position.x = 149 if expanded else 393
	drawers.position.x = -244 if expanded else 0
	gift.position.x = 89 if expanded else 333


func _hide_preview() -> void:
	preview.hide()
	_update_positions(false)


func _preview_page(direction: int) -> void:
	preview_page = clampi(preview_page + direction, 0, maxi(0, ceili(preview_rows.size() / 12.0) - 1))
	_draw_preview()
	click_audio.play()


func _draw_preview() -> void:
	for child in preview_grid.get_children():
		child.hide()
		child.queue_free()
	var weight := 0
	for reward in preview_rows:
		weight += int(reward.get("weight", 0))
	for i in range(12):
		var index := preview_page * 12 + i
		var button := UI.button(preview_grid, "", Rect2(94 + (i % 3) * 86, 67 + (i / 3) * 84, 80, 80), Callable(), "personalInfo_083")
		if index >= preview_rows.size():
			continue
		var reward: Dictionary = supplies.reward_info(preview_rows[index])
		UI.skin(button, "personalInfo_quality", Rect2(0, 0, 80, 80), 4)
		UI.texture(button, reward.icon, Rect2(3, 3, 74, 74))
		button.tooltip_text = "%s ×%d" % [reward.name, int(reward.quantity)]
		if weight > 0:
			button.tooltip_text += "\n获得概率 %.2f%%" % (100.0 * float(reward.weight) / weight)
		if int(reward.quantity) > 1:
			UI.label(button, str(int(reward.quantity)), Rect2(5, 56, 70, 20), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	var pages := maxi(1, ceili(preview_rows.size() / 12.0))
	preview_page_label.text = "%d / %d" % [preview_page + 1, pages]
	preview_previous.disabled = preview_page == 0
	preview_next.disabled = preview_page >= pages - 1


func _build_purchase() -> void:
	purchase = Control.new()
	purchase.size = size
	purchase.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(purchase)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purchase.add_child(shade)
	UI.skin(purchase, "openBox_002", Rect2(370, 310, 460, 210))
	UI.label(purchase, "购买钥匙", Rect2(400, 327, 400, 30), 22, UI.DIALOG_TITLE_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	purchase_text = UI.label(purchase, "", Rect2(400, 370, 400, 65), 18, UI.DIALOG_TEXT_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	purchase_text.add_theme_constant_override("line_spacing", 4)
	purchase_confirm = UI.button(purchase, "确认购买", Rect2(440, 450, 140, 40), _buy_key, "select_box_btn", 0, 16)
	UI.button(purchase, "取消", Rect2(620, 450, 140, 40), purchase.hide, "personalInfo_200", 0, 16)
	purchase.hide()


func _show_purchase() -> void:
	if busy:
		return
	var info: Dictionary = supplies.chests[chest_id]
	var account: Dictionary = supplies.owner_store.get_ref().account()
	purchase_text.text = "%d 金币购买1把%s\n当前金币：%d" % [int(info.key_price), supplies.by_id[info.key_id].name, int(account.gold)]
	purchase_confirm.disabled = int(account.gold) < int(info.key_price)
	if purchase_confirm.disabled:
		purchase_text.text += "（金币不足）"
	purchase.show()


func _buy_key() -> void:
	if supplies.buy_key(character_id, chest_id):
		status.text = "购买成功，钥匙已放入背包"
		purchase.hide()
		_refresh_counts()
		inventory_changed.emit()
	else:
		status.text = supplies.error_message
	click_audio.play()


func handle_key(key: InputEventKey) -> void:
	if key.keycode == KEY_ESCAPE:
		if purchase.visible:
			purchase.hide()
		elif preview.visible:
			_hide_preview()
		else:
			close()
