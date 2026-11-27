extends CharacterBody3D

signal fire_requested
signal fire_released
signal reload_requested
signal slot_requested(slot: int)

const Avatar = preload("res://scripts/battle_avatar.gd")
const WALK_SPEED := 4.5
const GRAVITY := 20.0
const JUMP_SPEED := 7.0
const STEP_HEIGHT := 0.32

var avatar: Node3D
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.15
var enabled := false
var aim := false
var movement_override := Vector2.ZERO
var use_movement_override := false
var jump_queued := false
var attack_held := false
var key_bindings := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "reload": KEY_R, "slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3}
var mouse_sensitivity := 0.0025
var invert_y := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48)
	floor_stop_on_slope = true
	safe_margin = 0.015
	var shape := CapsuleShape3D.new()
	shape.radius = 0.23
	shape.height = 1.15
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.575
	add_child(collider)
	avatar = Avatar.new()
	add_child(avatar)
	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.85, 0)
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = 2.65
	arm.margin = 0.15
	arm.collision_mask = 1
	arm.add_excluded_object(get_rid())
	var sweep := SphereShape3D.new()
	sweep.radius = 0.14
	arm.shape = sweep
	pivot.add_child(arm)
	camera = Camera3D.new()
	camera.fov = 68
	camera.near = 0.05
	camera.far = 650
	arm.add_child(camera)
	camera.current = true
	_update_look()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		release_attack()
	if not enabled:
		return
	if event is InputEventMouseMotion:
		yaw -= event.relative.x * mouse_sensitivity
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity * (-1.0 if invert_y else 1.0), -1.1, 0.55)
		_update_look()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == key_bindings.jump:
			jump_queued = true
		elif event.physical_keycode == key_bindings.reload:
			reload_requested.emit()
		else:
			for slot in range(3):
				if event.physical_keycode == key_bindings["slot%d" % (slot + 1)]:
					slot_requested.emit(slot)
					break
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			attack_held = true
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			slot_requested.emit(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			slot_requested.emit(-2)


func _update_look() -> void:
	pivot.rotation = Vector3(pitch, yaw, 0)
	avatar.rotation.y = yaw + PI


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	var move := movement_override if use_movement_override else Vector2(
		float(Input.is_physical_key_pressed(key_bindings.right)) - float(Input.is_physical_key_pressed(key_bindings.left)),
		float(Input.is_physical_key_pressed(key_bindings.back)) - float(Input.is_physical_key_pressed(key_bindings.forward)))
	move = move.limit_length()
	var direction := Basis(Vector3.UP, yaw) * Vector3(move.x, 0, move.y)
	aim = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var speed := WALK_SPEED * (0.63 if aim else 1.0)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	if jump_queued and is_on_floor():
		velocity.y = JUMP_SPEED
	jump_queued = false
	var before := global_position
	var was_grounded := is_on_floor()
	move_and_slide()
	if was_grounded and is_on_wall() and velocity.y <= 0 and direction.length_squared() > 0.01:
		_step_up(before, direction * speed * delta)
	var clip := "idle"
	if not is_on_floor():
		clip = "jump" if velocity.y > 0 else "fall"
	elif move.length() > 0.1:
		clip = ("forward" if move.y < 0 else "back") if absf(move.y) >= absf(move.x) else ("right" if move.x > 0 else "left")
	elif aim:
		clip = "aim_idle"
	avatar.locomotion(clip, delta)
	camera.fov = lerpf(camera.fov, 48.0 if aim else 68.0, minf(1, delta * 12))
	if attack_held and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		fire_requested.emit()


func release_attack() -> void:
	attack_held = false
	fire_released.emit()


func _step_up(before: Vector3, motion: Vector3) -> void:
	var raised := global_transform
	raised.origin = before
	if test_move(raised, Vector3.UP * STEP_HEIGHT):
		return
	raised.origin.y += STEP_HEIGHT
	if test_move(raised, motion):
		return
	raised.origin += motion
	var landing := KinematicCollision3D.new()
	if test_move(raised, Vector3.DOWN * (STEP_HEIGHT + 0.08), landing) and landing.get_normal().y > 0.67:
		global_position = raised.origin + landing.get_travel()
		apply_floor_snap()
