class_name LadderState
extends PlayerState

const LADDER_SPEED: float = 4.0
const LADDER_DRAIN_RATE: float = 4.0
const JUMP_OFF_VELOCITY: float = 6.0

var ladder_normal: Vector3 = Vector3.ZERO

func enter(data: Dictionary = {}) -> void:
	var hit_point: Vector3 = data["hit_point"]
	ladder_normal = data["hit_normal"]

	player.velocity = Vector3.ZERO
	player.head.position.x = 0.0

	PlayerStats.change_action(0)
	if PlayerStats.get_stealth(): PlayerStats.change_stealth()
	if PlayerStats.get_prone(): PlayerStats.change_prone()

	player.global_position = (
		hit_point
		+ (ladder_normal * 0.6)
		- Vector3(0, player.original_capsule_height * 0.75, 0)
	)

	var look_target = player.global_position - ladder_normal
	look_target.y = player.global_position.y
	player.look_at(look_target, Vector3.UP)
	player.head.rotation.x = 0.0
	player.hide_current_weapon()

func physics_update(delta: float) -> void:
	var input_dir := Input.get_vector("left", "right", "up", "down")
	player.update_hand_states(ladder_normal)

	var drain = LADDER_DRAIN_RATE
	if not player.holding_left_hand or not player.holding_right_hand:
		drain *= player.ONE_HAND_DRAIN_MULT

	if Input.is_action_pressed("sprint"):
		player.velocity = Vector3.DOWN * (LADDER_SPEED * 2.0)
		player.move_and_slide()
		if player.is_on_floor():
			state_machine.transition_to("ground")
		player.update_hud_stats()
		return

	if Input.is_action_just_pressed("jump"):
		player.velocity = (ladder_normal * 8.0) + (Vector3.UP * JUMP_OFF_VELOCITY)
		state_machine.transition_to("ground")
		return

	PlayerStats.change_stamina(-drain * delta)
	PlayerStats.stamina_delay_timer = player.STAMINA_DELAY

	if PlayerStats.stamina <= 0 or Input.is_action_just_pressed("crouch"):
		state_machine.transition_to("ground")
		return

	var move_dir = (player.transform.basis.x * input_dir.x) + (Vector3.UP * -input_dir.y)
	player.velocity = move_dir * LADDER_SPEED
	player.move_and_slide()

	if player.velocity.y > 0:
		var query = PhysicsRayQueryParameters3D.create(player.global_position, player.global_position - ladder_normal * 0.8)
		query.exclude = [player.get_rid()]
		if player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			player.vault_over_obstacle()
			return

	player.update_hud_stats()

func handle_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		player.apply_look(-event.relative.x * player.MOUSE_SENS, -event.relative.y * player.MOUSE_SENS)

func get_hud_name() -> String:
	return "Climbing" + player.get_hand_status_suffix()
