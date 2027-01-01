class_name BaseNPC
extends CharacterBody3D

enum State {
	CONSCIOUS,
	ASLEEP,
	DEAD,
}

@export var data: NPCData

@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var body_hurtbox: Area3D = $BodyHurtbox
@onready var head_hurtbox: Area3D = $HeadHurtbox

@export var show_debug_ui: bool = true

@onready var debug_sprite: Sprite3D = $DebugSprite
@onready var debug_viewport: SubViewport = $DebugViewport
@onready var state_label: Label = $DebugViewport/VBoxContainer/StateLabel
@onready var health_bar: ProgressBar = $DebugViewport/VBoxContainer/HealthBar
@onready var stamina_bar: ProgressBar = $DebugViewport/VBoxContainer/StaminaBar

@export var pickup_scene: PackedScene
var has_dropped_loot: bool = false

var debug_standing_y: float = 0.0

var state: State = State.CONSCIOUS
var health: float = 100.0
var stamina: float = 100.0

# Active non-lethal drains: each entry is { "rate": float, "time_left": float }
var active_stamina_drains: Array[Dictionary] = []
var sleep_timer: float = 0.0

func _ready() -> void:
	if data:
		health = data.max_health
		stamina = data.max_stamina
	sprite.play("front")
	_setup_debug_ui()

func _physics_process(delta: float) -> void:
	# Keep NPC grounded if spawned slightly above a floor
	if not is_on_floor():
		velocity += get_gravity() * delta
		move_and_slide()

	match state:
		State.CONSCIOUS:
			_process_stamina_drains(delta)
			_update_directional_sprite()
		State.ASLEEP:
			sleep_timer -= delta
			if sleep_timer <= 0.0:
				_wake_up()
		State.DEAD:
			pass
	_update_debug_ui()

# --- 2.5D 4-Way Doom Sprite Selection ---
func _update_directional_sprite() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return

	# Vector from NPC toward the camera on the flat XZ plane
	var to_cam := cam.global_position - global_position
	to_cam.y = 0.0
	if to_cam.length_squared() < 0.0001:
		return
	to_cam = to_cam.normalized()

	var npc_forward := -global_transform.basis.z
	npc_forward.y = 0.0
	npc_forward = npc_forward.normalized()

	var npc_right := global_transform.basis.x
	npc_right.y = 0.0
	npc_right = npc_right.normalized()

	var forward_dot := npc_forward.dot(to_cam)
	var right_dot := npc_right.dot(to_cam)

	var anim_name: String
	if abs(forward_dot) >= abs(right_dot):
		anim_name = "front" if forward_dot >= 0.0 else "back"
	else:
		anim_name = "right" if right_dot >= 0.0 else "left"

	if sprite.animation != anim_name:
		sprite.play(anim_name)

# --- Hit Handling (Called by NPCHurtbox) ---
func receive_hit(hit_info: Dictionary) -> void:
	if state == State.DEAD:
		return

	var base_damage: float = hit_info.get("damage", 0.0)
	var is_headshot: bool = hit_info.get("is_headshot", false)
	var is_lethal: bool = hit_info.get("is_lethal", true)

	if is_lethal:
		var mult := data.headshot_multiplier if (is_headshot and data) else 1.0
		_apply_lethal_damage(base_damage * mult)
	else:
		if is_headshot:
			# Non-lethal headshot: immediate total stamina loss -> instant sleep
			stamina = 0.0
			_fall_asleep()
		else:
			# Non-lethal body hit: drain stamina smoothly over time (stacks!)
			var duration: float = max(0.05, hit_info.get("non_lethal_duration", 3.0))
			active_stamina_drains.append({
				"rate": base_damage / duration,
				"time_left": duration,
			})

func _apply_lethal_damage(amount: float) -> void:
	health = max(0.0, health - amount)
	if health <= 0.0:
		_die()

func _process_stamina_drains(delta: float) -> void:
	if active_stamina_drains.is_empty():
		return

	for i in range(active_stamina_drains.size() - 1, -1, -1):
		var drain = active_stamina_drains[i]
		var step: float = min(delta, drain["time_left"])
		stamina = max(0.0, stamina - drain["rate"] * step)
		drain["time_left"] -= step

		if drain["time_left"] <= 0.0:
			active_stamina_drains.remove_at(i)

	if stamina <= 0.0:
		_fall_asleep()

# --- State Transitions ---
func _fall_asleep() -> void:
	if state != State.CONSCIOUS:
		return
	_try_drop_loot()
	state = State.ASLEEP
	active_stamina_drains.clear()
	sleep_timer = data.sleep_duration if data else 10.0

	sprite.play("downed")
	_set_standing_collision(false)

func _wake_up() -> void:
	if state != State.ASLEEP:
		return
	state = State.CONSCIOUS
	stamina = data.max_stamina if data else 100.0

	_set_standing_collision(true)
	_update_directional_sprite()

func _die() -> void:
	state = State.DEAD
	active_stamina_drains.clear()
	sleep_timer = 0.0
	_try_drop_loot()

	sprite.play("downed")
	_set_standing_collision(false)

func _set_standing_collision(enabled: bool) -> void:
	body_collision.set_deferred("disabled", not enabled)
	body_hurtbox.set_deferred("monitorable", enabled)
	head_hurtbox.set_deferred("monitorable", enabled)
	
func _setup_debug_ui() -> void:
	debug_standing_y = debug_sprite.position.y
	debug_sprite.visible = show_debug_ui
	if not show_debug_ui:
		return

	debug_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	debug_sprite.texture = debug_viewport.get_texture()

	health_bar.max_value = data.max_health if data else 100.0
	stamina_bar.max_value = data.max_stamina if data else 100.0
	state_label.visible = false

	_style_bar(health_bar, Color(0.85, 0.15, 0.15))  # Red health bar
	_style_bar(stamina_bar, Color(0.18, 0.45, 0.95)) # Blue stamina bar
	_update_debug_ui()

func _style_bar(bar: ProgressBar, fill_color: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.08, 0.75)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)

func _update_debug_ui() -> void:
	if not show_debug_ui:
		return

	health_bar.value = health
	stamina_bar.value = stamina

	match state:
		State.CONSCIOUS:
			state_label.visible = false
			debug_sprite.position.y = debug_standing_y
		State.ASLEEP:
			state_label.visible = true
			state_label.text = "ASLEEP (%.1fs)" % max(0.0, sleep_timer)
			state_label.modulate = Color(0.55, 0.85, 1.0)
			debug_sprite.position.y = debug_standing_y * 0.55
		State.DEAD:
			state_label.visible = true
			state_label.text = "DEAD"
			state_label.modulate = Color(1.0, 0.35, 0.35)
			debug_sprite.position.y = debug_standing_y * 0.55
			
func _try_drop_loot() -> void:
	if has_dropped_loot or not pickup_scene or not data:
		return
	if data.possible_drops.is_empty():
		return

	has_dropped_loot = true
	if randf() > data.drop_chance:
		return

	var chosen_drop: PickupData = data.possible_drops.pick_random()
	var pickup := pickup_scene.instantiate() as ItemPickup
	get_tree().current_scene.add_child(pickup)
	pickup.global_position = global_position + Vector3(0.0, 0.2, 0.0)
	pickup.setup(chosen_drop, true)
