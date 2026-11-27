extends SceneTree

const Loading = preload("res://scripts/battle_loading.gd")
var failures := 0
var capture := false


func _initialize() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	call_deferred("_verify")


func check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)
	else:
		print("PASS ", description)


func _verify() -> void:
	create_timer(15).timeout.connect(func(): push_error("Loading test timeout"); quit(1))
	root.size = Vector2i(1600, 1200)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var loading := Loading.new()
	layer.add_child(loading)
	loading.set_progress(0.4)
	await create_timer(0.4).timeout
	check(is_equal_approx(loading.displayed_progress, 0.4), "loading letters fill to actual progress")
	loading.set_progress(0.1)
	check(is_equal_approx(loading.progress, 0.4), "loading progress never moves backward")
	var seen := {}
	for index in range(27):
		var region: Rect2 = loading.runner_atlas.region
		seen[str(region.position)] = true
		check(region.position.x >= 0 and region.end.x <= 768 and region.position.y >= 0 and region.end.y <= 256, "runner frame stays inside original atlas")
		await create_timer(0.05).timeout
	check(seen.size() == 12, "running animation cycles through all 12 original frames")
	root.size = Vector2i(1920, 1080)
	await process_frame
	await process_frame
	var bounds := loading.canvas.get_global_rect()
	check(is_equal_approx(loading.canvas.scale.x, loading.canvas.scale.y), "wide loading screen preserves image proportions")
	check(absf(bounds.get_center().x - 960) < 0.1 and absf(bounds.get_center().y - 540) < 0.1, "wide loading artwork is centered")
	check(bounds.position.x >= 0 and bounds.end.x <= 1920 and bounds.position.y >= 0 and bounds.end.y <= 1080, "wide loading artwork fits without cropping")
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/flow-battle-loading-wide.png"))
	var fade_started := Time.get_ticks_msec()
	await loading.finish()
	check(loading.progress == 1.0 and loading.displayed_progress == 1.0, "loading reaches completion before fade")
	check(loading.modulate.a <= 0.01 and Time.get_ticks_msec() - fade_started >= 280, "completed loading fades into map")
	layer.free()
	print("BATTLE LOADING ", "PASSED" if failures == 0 else "FAILED", " failures=", failures)
	quit(0 if failures == 0 else 1)
