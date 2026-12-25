class_name GroundState
extends PlayerState

const WALK_SPEED: float = 7.0
const SPRINT_SPEED: float = 14.0
const CROUCH_SPEED: float = 3.5
const PRONE_SPEED: float = 1.5
const JUMP_VELOCITY: float = 6.0

const DODGE_SPEED: float = 25.0
const DODGE_DURATION: float = 0.2
const DODGE_COST: float = 20.0
var is_dodging: bool = false
var dodge_timer: float = 0.0
var dodge_direction: Vector3 = Vector3.ZERO

const SLIDE_FRICTION: float = 12.0
const SLOPE_BOOST: float = 24.0
var is_sliding: bool = false

const LEAN_OFFSET: float = 0.6
const LEAN_Y_DROP: float = 0.12
const LEAN_TILT: float = deg_to_rad(12.0)
const LEAN_SPEED: float = 10.0
const LEAN_MARGIN: float = 0.25

const AIM_MAX_YAW: float = deg_to_rad(90.0)
const AIM_FOV: float = 65.0
var aim_yaw_offset: float = 0.0

const DRAIN_RATE: float = 20.0
const BASE_FOV: float = 75.0
const SPRINT_FOV: float = 90.0
const FOV_TRANS_SPEED: float = 8.0
var fov_punch: float = 0.0

const TILT_AMOUNT: float = 0.03
const TILT_SPEED: float = 6.0
const BOB_FREQ: float = 2.4
const BOB_AMP: float = 0.06
var t_bob: float = 0.0

func enter(_data: Dictionary = {}) -> void:
	player.holding_left_hand = true
	player.holding_right_hand = true
	PlayerStats.change_action(1)
	player.equip_weapon(player.current_weapon_index)

func exit() -> void:
	is_dodging = false
	is_sliding = false
	if player.is_aiming:
		player.set_aiming_state(false)
	player.head.position.x = 0.0
	player.camera.rotation.z = 0.0
	player.camera.transform.origin = Vector3.ZERO

func physics_update(delta: float) -> void:
	var input_dir := Input.get_vector("left", "right", "up", "down")

	# --- Aiming ---
	var current_weapon = player.get_current_weapon()
	var can_aim = (
		player.is_on_floor()
		and not is_dodging
		and not is_sliding
		and current_weapon.get("is_gun") == true
	)
	var wants_aim = Input.is_action_pressed("aim") and can_aim
	if wants_aim != player.is_aiming:
		aim_yaw_offset = 0.0
		player.set_aiming_state(wants_aim)

	if player.is_aiming:
		input_dir = Vector2.ZERO

	# --- Gravity ---
	if not player.is_on_floor():
		player.velocity += player.get_gravity() * delta

	var direction := (player.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var is_moving = direction.length() > 0

	var is_sprinting = (
		Input.is_action_pressed("sprint")
		and is_moving
		and not PlayerStats.get_stealth()
		and not PlayerStats.get_prone()
		and PlayerStats.stamina > 0
		and player.is_on_floor()
	)

	# --- Crouch, Prone & Slide ---
	if player.is_on_floor():
		if Input.is_action_just_pressed("prone"):
			if PlayerStats.get_prone():
				if not player.ceiling_check.is_colliding():
					PlayerStats.change_prone()
			else:
				PlayerStats.change_prone()
				is_sliding = false
		if Input.is_action_just_pressed("crouch"):
			if PlayerStats.get_stealth():
				if not player.ceiling_check.is_colliding():
					PlayerStats.change_stealth()
					is_sliding = false
			elif PlayerStats.get_prone():
				if not player.ceiling_check.is_colliding():
					PlayerStats.change_stealth()
			else:
				PlayerStats.change_stealth()
				if is_sprinting:
					is_sliding = true

	var is_crouching = PlayerStats.get_stealth()
	var is_prone = PlayerStats.get_prone()

	# --- Capsule Height & Lean ---
	var standing_height = player.original_capsule_height
	var crouch_height = (standing_height * 0.50) - 0.2
	var prone_height = (standing_height * 0.30) - 0.2

	var target_height = standing_height
	var shape_y_offset = 0.0
	var head_y_offset = 0.0

	if is_prone:
		target_height = prone_height
		shape_y_offset = (standing_height - prone_height) / 2.0
		head_y_offset = standing_height - prone_height
	elif is_crouching:
		target_height = crouch_height
		shape_y_offset = (standing_height - crouch_height) / 2.0
		head_y_offset = standing_height - crouch_height

	var target_shape_y = player.original_shape_y - shape_y_offset
	var target_head_y = player.original_head_y - head_y_offset

	var can_lean = not is_sliding and not is_dodging
	var lean_input = Input.get_axis("lean_left", "lean_right") if can_lean else 0.0
	var target_lean_x = _get_safe_lean_x(lean_input, target_head_y)

	player.head.position.x = lerp(player.head.position.x, target_lean_x, delta * LEAN_SPEED)
	target_head_y -= (abs(player.head.position.x) / LEAN_OFFSET) * LEAN_Y_DROP

	player.collision_shape.shape.height = lerp(player.collision_shape.shape.height, target_height, delta * 15.0)
	player.collision_shape.position.y = lerp(player.collision_shape.position.y, target_shape_y, delta * 15.0)
	player.head.position.y = lerp(player.head.position.y, target_head_y, delta * 15.0)

	# --- Dodge ---
	if is_dodging:
		dodge_timer -= delta
		if dodge_timer <= 0:
			is_dodging = false

	var valid_dodge_dir = input_dir.x != 0 or input_dir.y > 0
	if (
		Input.is_action_just_pressed("dodge")
		and not player.is_aiming
		and not is_dodging
		and not is_crouching
		and not is_prone
		and valid_dodge_dir
		and PlayerStats.stamina >= DODGE_COST
		and player.is_on_floor()
	):
		is_dodging = true
		dodge_timer = DODGE_DURATION
		dodge_direction = direction
		fov_punch = 10.0
		PlayerStats.change_stamina(-DODGE_COST)
		PlayerStats.stamina_delay_timer = player.STAMINA_DELAY

	if not is_dodging and not is_sliding and is_sprinting:
		PlayerStats.change_stamina(-DRAIN_RATE * delta)
		PlayerStats.stamina_delay_timer = player.STAMINA_DELAY

	# --- Camera FOV, Tilt & Headbob ---
	var current_horiz_speed = Vector2(player.velocity.x, player.velocity.z).length()
	var target_fov = AIM_FOV if player.is_aiming else (SPRINT_FOV if (is_sprinting or is_sliding) else BASE_FOV)
	fov_punch = lerp(fov_punch, 0.0, delta * 5.0)
	player.camera.fov = lerp(player.camera.fov, target_fov + fov_punch, delta * FOV_TRANS_SPEED)

	var target_tilt = (input_dir.x * -TILT_AMOUNT) + ((player.head.position.x / LEAN_OFFSET) * -LEAN_TILT)
	player.camera.rotation.z = lerp(player.camera.rotation.z, target_tilt, delta * TILT_SPEED)

	if player.is_on_floor() and current_horiz_speed > 1.0 and not is_sliding:
		t_bob += delta * current_horiz_speed
	else:
		t_bob = 0.0
	var target_cam_pos = Vector3(cos(t_bob * BOB_FREQ / 2.0) * BOB_AMP, sin(t_bob * BOB_FREQ) * BOB_AMP, 0.0)
	player.camera.transform.origin = player.camera.transform.origin.lerp(target_cam_pos, delta * 10.0)

	# --- Velocity ---
	if is_dodging:
		player.velocity.x = dodge_direction.x * DODGE_SPEED
		player.velocity.z = dodge_direction.z * DODGE_SPEED
	elif is_sliding:
		var downhill = Vector3.DOWN.slide(player.get_floor_normal()).normalized()
		if Vector2(downhill.x, downhill.z).length() > 0.1:
			player.velocity.x += downhill.x * SLOPE_BOOST * delta
			player.velocity.z += downhill.z * SLOPE_BOOST * delta
		else:
			player.velocity.x = move_toward(player.velocity.x, 0, SLIDE_FRICTION * delta)
			player.velocity.z = move_toward(player.velocity.z, 0, SLIDE_FRICTION * delta)

		if direction:
			player.velocity.x += direction.x * 3.0 * delta
			player.velocity.z += direction.z * 3.0 * delta

		if current_horiz_speed <= CROUCH_SPEED:
			is_sliding = false
	else:
		var current_speed = WALK_SPEED
		if is_sprinting: current_speed = SPRINT_SPEED
		elif is_prone: current_speed = PRONE_SPEED
		elif is_crouching: current_speed = CROUCH_SPEED

		if Input.is_action_just_pressed("jump") and player.is_on_floor() and not is_crouching and not is_prone and not is_dodging and not player.is_aiming:
			player.velocity.y = JUMP_VELOCITY

		if player.is_on_floor():
			if direction:
				player.velocity.x = direction.x * current_speed
				player.velocity.z = direction.z * current_speed
			else:
				player.velocity.x = move_toward(player.velocity.x, 0, current_speed)
				player.velocity.z = move_toward(player.velocity.z, 0, current_speed)
		elif direction:
			player.velocity.x = lerp(player.velocity.x, direction.x * current_speed, delta * 3.0)
			player.velocity.z = lerp(player.velocity.z, direction.z * current_speed, delta * 3.0)

	player.move_and_slide()
	player.update_hud_stats()

func handle_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var yaw_change = -event.relative.x * player.MOUSE_SENS
		if player.is_aiming:
			var new_offset = clamp(aim_yaw_offset + yaw_change, -AIM_MAX_YAW, AIM_MAX_YAW)
			yaw_change = new_offset - aim_yaw_offset
			aim_yaw_offset = new_offset

			var current_weapon = player.get_current_weapon()
			if current_weapon.has_method("add_mouse_sway"):
				current_weapon.add_mouse_sway(event.relative)

		player.apply_look(yaw_change, -event.relative.y * player.MOUSE_SENS)

func get_hud_name() -> String:
	var speed = Vector2(player.velocity.x, player.velocity.z).length()
	if is_sliding: return "Sliding"
	if is_dodging: return "Dodging"
	if PlayerStats.get_prone(): return "Prone"
	if PlayerStats.get_stealth(): return "Crouched"
	if player.is_aiming: return "Aiming"
	if Input.is_action_pressed("sprint") and speed > WALK_SPEED: return "Sprinting"
	return "Standing"

func _get_safe_lean_x(lean_input: float, base_head_y: float) -> float:
	if lean_input == 0.0:
		return 0.0

	var desired_x = lean_input * LEAN_OFFSET
	var origin = player.to_global(Vector3(0.0, base_head_y, 0.0))
	var target = player.to_global(Vector3(desired_x, base_head_y, 0.0))

	var query = PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [player.get_rid()]
	var result = player.get_world_3d().direct_space_state.intersect_ray(query)

	if result.is_empty():
		return desired_x

	var safe_dist = max(0.0, origin.distance_to(result.position) - LEAN_MARGIN)
	return sign(lean_input) * safe_dist
