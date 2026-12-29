class_name HangState
extends PlayerState

const HANG_SPEED: float = 3.0
const HANG_DRAIN_RATE: float = 10.0
const PULL_UP_COST: float = 20.0
const PULL_UP_SPEED: float = 1.5
const JUMP_OFF_VELOCITY: float = 6.0

var ledge_axis: Vector3 = Vector3.ZERO
var ledge_normal: Vector3 = Vector3.ZERO
var ledge_can_climb: bool = false

var pull_up_released: bool = true
var pull_up_progress: float = 0.0
var pull_up_counted: bool = false

func enter(data: Dictionary = {}) -> void:
	var hit_point: Vector3 = data["hit_point"]
	var hit_normal: Vector3 = data["hit_normal"]

	var auto_axis = Vector3.UP.cross(hit_normal)
	ledge_axis = data["axis"] if auto_axis.length() < 0.01 else auto_axis.normalized()
	ledge_normal = hit_normal
	ledge_can_climb = data["can_climb"]

	pull_up_progress = 0.0
	pull_up_released = false
	pull_up_counted = false
	player.velocity = Vector3.ZERO
	player.head.position.x = 0.0

	PlayerStats.change_action(0)
	if PlayerStats.get_stealth(): PlayerStats.change_stealth()
	if PlayerStats.get_prone(): PlayerStats.change_prone()

	# Top-lip snap raycast
	var lip_start = hit_point - (hit_normal * 0.1)
	lip_start.y = hit_point.y + 1.2
	var query = PhysicsRayQueryParameters3D.create(lip_start, lip_start + Vector3.DOWN * 2.0)
	query.exclude = [player.get_rid()]
	var result = player.get_world_3d().direct_space_state.intersect_ray(query)

	var final_hang_y = hit_point.y if result.is_empty() else result.position.y
	player.global_position = (
		Vector3(hit_point.x, final_hang_y, hit_point.z)
		+ (hit_normal * 0.6)
		- Vector3(0, player.original_capsule_height * 0.85, 0)
	)

	var look_target = player.global_position - hit_normal
	look_target.y = player.global_position.y
	player.look_at(look_target, Vector3.UP)
	player.head.rotation.x = 0.0
	player.hide_current_weapon()

func exit() -> void:
	pull_up_progress = 0.0
	player.head.position.y = player.original_head_y

func physics_update(delta: float) -> void:
	var input_dir := Input.get_vector("left", "right", "up", "down")
	player.update_hand_states(ledge_normal)

	var drain = HANG_DRAIN_RATE
	if not player.holding_left_hand or not player.holding_right_hand:
		var holding_offhand_only = (
			(player.right_dom_hand and not player.holding_right_hand)
			or (not player.right_dom_hand and not player.holding_left_hand)
		)
		drain *= player.ONE_HAND_DRAIN_MULT * (1.5 if holding_offhand_only else 1.0)

	var wants_pull_up = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not wants_pull_up:
		pull_up_released = true

	if wants_pull_up and pull_up_released and PlayerStats.stamina > 0 and player.holding_left_hand and player.holding_right_hand:
		if pull_up_progress < 1.0:
			pull_up_progress += delta * PULL_UP_SPEED
			PlayerStats.change_stamina(-PULL_UP_COST * delta * PULL_UP_SPEED)
		else:
			PlayerStats.change_stamina(-drain * delta)
			if ledge_can_climb and Input.is_action_just_pressed("up"):
				player.vault_over_obstacle()
				return
	else:
		pull_up_progress -= delta * PULL_UP_SPEED
		PlayerStats.change_stamina(-drain * delta)

	PlayerStats.stamina_delay_timer = player.STAMINA_DELAY
	pull_up_progress = clamp(pull_up_progress, 0.0, 1.0)

	if pull_up_progress == 1.0 and not pull_up_counted:
		PlayerStats.add_pull_up()
		pull_up_counted = true
	elif pull_up_progress < 0.1:
		pull_up_counted = false

	player.head.position.y = player.original_head_y + (pull_up_progress * player.original_capsule_height * 0.35)

	if PlayerStats.stamina <= 0 or Input.is_action_just_pressed("crouch"):
		state_machine.transition_to("ground")
		return

	if pull_up_progress > 0.0:
		player.velocity = Vector3.ZERO
	else:
		if Input.is_action_just_pressed("jump"):
			player.velocity = (ledge_normal * 8.0) + (Vector3.UP * JUMP_OFF_VELOCITY)
			state_machine.transition_to("ground")
			return

		if not player.holding_left_hand or not player.holding_right_hand:
			input_dir.x = 0.0

		var alignment = sign(player.transform.basis.x.dot(ledge_axis))
		if alignment == 0: alignment = 1.0
		var move_dir = ledge_axis * (input_dir.x * alignment)

		if move_dir.length() > 0:
			var chest_pos = player.global_position + Vector3(0, player.original_capsule_height * 0.33, 0)
			var future_pos = chest_pos + (move_dir * 0.80)
			var query = PhysicsRayQueryParameters3D.create(future_pos, future_pos - ledge_normal * 1.0)
			query.exclude = [player.get_rid()]
			if player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				move_dir = Vector3.ZERO

		player.velocity = move_dir * HANG_SPEED

	player.move_and_slide()
	player.update_hud_stats()

func handle_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var yaw_change = -event.relative.x * player.MOUSE_SENS
		if pull_up_progress > 0.0:
			var future_forward = -(player.transform.basis.rotated(Vector3.UP, yaw_change)).z
			if future_forward.dot(ledge_normal) > -0.5:
				yaw_change = 0.0
		player.apply_look(yaw_change, -event.relative.y * player.MOUSE_SENS)

func get_hud_name() -> String:
	return "Hanging" + player.get_hand_status_suffix()
