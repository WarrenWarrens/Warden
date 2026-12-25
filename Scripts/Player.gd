extends CharacterBody3D

# --- Shared Constants ---
const MOUSE_SENS: float = 0.002
const STAMINA_DELAY: float = 1.5
const TRAVERSE_COST: float = 15.0
const ONE_HAND_DRAIN_MULT: float = 1.75

# --- Node References ---
@onready var state_machine: PlayerStateMachine = $StateMachine
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var ceiling_check: RayCast3D = $CeilingCheck
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractionRay
@onready var interact_prompt: Label = $HUD/CanvasLayer/InteractPrompt
@onready var axe = $Head/Axe
@onready var pistol = $Head/Pistol
@onready var pistol2 = $Head/Pistol2

@onready var weapons = [axe, pistol, pistol2]
@onready var ammo_counter = $HUD/MarginContainer/Stats/Ammo/AmmoValue
@onready var ammo_label = $HUD/MarginContainer/Stats/Ammo2/AmmoLabel
@onready var speed_label = $HUD/SpeedLabel
@onready var state_label = $HUD/StateLabel
@onready var right_dom_hand = PlayerStats.get_dom_hand()

# --- Shared State ---
var current_weapon_index: int = 0
var is_aiming: bool = false
var holding_left_hand: bool = true
var holding_right_hand: bool = true

var original_capsule_height: float
var original_shape_y: float
var original_head_y: float

func _ready() -> void:
	get_window().grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	original_capsule_height = collision_shape.shape.height
	original_shape_y = collision_shape.position.y
	original_head_y = head.position.y
	interact_ray.add_exception(self)

	camera.current = true
	floor_constant_speed = true
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(45.0)
	floor_snap_length = 0.5

func _process(_delta: float) -> void:
	var climbing = is_climbing()
	interact_ray.target_position.z = -8.0 if climbing else -4.0
	interact_prompt.visible = false

	if interact_ray.is_colliding():
		var target = interact_ray.get_collider()
		if target != null:
			_handle_interaction(target, climbing)

	if Input.is_action_just_pressed("switch_weapon") and not climbing and not is_aiming:
		current_weapon_index = (current_weapon_index + 1) % weapons.size()
		equip_weapon(current_weapon_index)

func _handle_interaction(target: Object, climbing: bool) -> void:
	var hit_point = interact_ray.get_collision_point()
	var hit_normal = interact_ray.get_collision_normal()

	if climbing and hit_point.distance_to(camera.global_position) < 2.0:
		return

	var is_vertical_face = abs(hit_normal.y) < 0.05
	var is_facing_surface = hit_normal.dot(-camera.global_transform.basis.z) < 0.5

	if target.has_method("get_ledge_axis") and is_vertical_face and is_facing_surface:
		interact_prompt.text = "[E] Leap to Ledge" if climbing else "[E] " + target.prompt_message
		interact_prompt.visible = true
		if Input.is_action_just_pressed("interact") and _can_pay_traverse(climbing):
			state_machine.transition_to("hang", {
				"axis": target.get_ledge_axis(),
				"hit_point": hit_point,
				"hit_normal": hit_normal,
				"can_climb": target.get_can_climb()
			})

	elif target.has_method("get_is_ladder") and is_vertical_face and is_facing_surface:
		interact_prompt.text = "[E] Leap to Ladder" if climbing else "[E] " + target.prompt_message
		interact_prompt.visible = true
		if Input.is_action_just_pressed("interact") and _can_pay_traverse(climbing):
			state_machine.transition_to("ladder", {
				"hit_point": hit_point,
				"hit_normal": hit_normal
			})

	elif target.has_method("interact") and not climbing:
		interact_prompt.text = "[E] " + target.prompt_message
		interact_prompt.visible = true
		if Input.is_action_just_pressed("interact"):
			target.interact()

func _can_pay_traverse(climbing: bool) -> bool:
	if not climbing:
		return true
	if PlayerStats.stamina < TRAVERSE_COST:
		return false
	PlayerStats.change_stamina(-TRAVERSE_COST)
	PlayerStats.stamina_delay_timer = STAMINA_DELAY
	return true

# --- Shared Helpers Used by States ---
func is_climbing() -> bool:
	return state_machine.is_in_state("hang") or state_machine.is_in_state("ladder")

func get_current_weapon() -> Node:
	return weapons[current_weapon_index]

func apply_look(yaw_change: float, pitch_change: float) -> void:
	rotate_y(yaw_change)
	head.rotate_x(pitch_change)
	head.rotation.x = clamp(head.rotation.x, -1.2, 1.2)

func set_aiming_state(aiming: bool) -> void:
	is_aiming = aiming
	var w = get_current_weapon()
	if w.has_method("set_aiming"):
		w.set_aiming(aiming)

func vault_over_obstacle() -> void:
	global_position += Vector3(0, original_capsule_height * 0.9, 0) + (-transform.basis.z * 1.2)
	head.position.y = original_head_y
	state_machine.transition_to("ground")

func equip_weapon(index: int) -> void:
	for i in range(weapons.size()):
		var active = (i == index)
		weapons[i].visible = active
		weapons[i].set_process(active)
		weapons[i].set_physics_process(active)
		if weapons[i].has_node("CanvasLayer"):
			weapons[i].get_node("CanvasLayer").visible = active

	var is_gun = weapons[index].get("is_gun") == true
	ammo_counter.visible = is_gun
	ammo_label.visible = is_gun

func hide_current_weapon() -> void:
	var w = get_current_weapon()
	w.visible = false
	w.set_process(false)
	w.set_physics_process(false)
	if w.has_node("CanvasLayer"):
		w.get_node("CanvasLayer").visible = false
	ammo_counter.visible = false
	ammo_label.visible = false

func update_hand_states(wall_normal: Vector3) -> void:
	var look_dot = (-transform.basis.z).dot(wall_normal)
	var right_dot = transform.basis.x.dot(wall_normal)
	if look_dot > -0.5:
		holding_left_hand = right_dot > 0
		holding_right_hand = not holding_left_hand
	else:
		holding_left_hand = true
		holding_right_hand = true

func get_hand_status_suffix() -> String:
	if not holding_right_hand: return " (Left Hand Only)"
	if not holding_left_hand: return " (Right Hand Only)"
	return " (Both Hands)"

func update_hud_stats() -> void:
	var current_speed = Vector2(velocity.x, velocity.z).length()
	speed_label.text = "Speed: %.1f" % current_speed
	if state_machine.current_state:
		state_label.text = "State: " + state_machine.current_state.get_hud_name()
