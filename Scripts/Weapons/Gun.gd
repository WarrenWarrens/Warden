extends Node3D

@onready var gun_sprite: AnimatedSprite2D = $CanvasLayer/Control/GunSprite
@onready var gun_rays = $GunRays.get_children()
@onready var crosshair: Sprite2D = $CanvasLayer2/CenterContainer/Sprite2D

var damage: int = 8
var is_gun: bool = true
var left: bool = true
var is_aiming: bool = false
var is_firing: bool = false

var base_pos: Vector2
const LOWERED_Y_OFFSET: float = 140.0  # How far down the gun rests when not aiming
const AIM_RAISE_SPEED: float = 12.0

var sway_target: Vector2 = Vector2.ZERO
var sway_pos: Vector2 = Vector2.ZERO
var sway_vel: Vector2 = Vector2.ZERO

const SWAY_SENSITIVITY: float = 0.6    # How strongly the sprite follows mouse movement
const SWAY_MAX_OFFSET: Vector2 = Vector2(90.0, 55.0)
const SWAY_RETURN_SPEED: float = 6.0   # How quickly the target recenters when mouse stops
const SPRING_STIFFNESS: float = 300.0  # Higher = snappier jiggle
const SPRING_DAMPING: float = 30.0     # Lower = more wobble/overshoot
const TILT_AMOUNT: float = 0.0018      # Slight sprite roll when swinging left/right

var wobble_time: float = 0.0
const WOBBLE_AMP: Vector2 = Vector2(3.5, 2.5)

func _ready() -> void:
	base_pos = gun_sprite.position
	gun_sprite.position = base_pos + Vector2(0.0, LOWERED_Y_OFFSET)
	gun_sprite.play("Idle")
	crosshair.visible = false
	PlayerStats.change_action(1)

func _exit_tree() -> void:
	PlayerStats.change_action(1)

func set_aiming(aiming: bool) -> void:
	is_aiming = aiming
	crosshair.visible = aiming
	if not aiming:
		sway_target = Vector2.ZERO

func add_mouse_sway(mouse_relative: Vector2) -> void:
	sway_target += mouse_relative * SWAY_SENSITIVITY
	sway_target.x = clamp(sway_target.x, -SWAY_MAX_OFFSET.x, SWAY_MAX_OFFSET.x)
	sway_target.y = clamp(sway_target.y, -SWAY_MAX_OFFSET.y, SWAY_MAX_OFFSET.y)

func _process(delta: float) -> void:
	_update_gun_motion(delta)

	var can_shoot = bool(PlayerStats.get_action()) and is_aiming and not is_firing

	if Input.is_action_just_pressed("shoot") and can_shoot and PlayerInventory.ammo_pistol > 0:
		_fire()

func _update_gun_motion(delta: float) -> void:
	sway_target = sway_target.lerp(Vector2.ZERO, delta * SWAY_RETURN_SPEED)

	var displacement = sway_pos - sway_target
	var spring_accel = (-SPRING_STIFFNESS * displacement) - (SPRING_DAMPING * sway_vel)
	sway_vel += spring_accel * delta
	sway_pos += sway_vel * delta

	var idle_wobble = Vector2.ZERO
	if is_aiming:
		wobble_time += delta
		idle_wobble.x = sin(wobble_time * 2.4) * WOBBLE_AMP.x
		idle_wobble.y = cos(wobble_time * 1.8) * WOBBLE_AMP.y

	var rest_pos = base_pos if is_aiming else base_pos + Vector2(0.0, LOWERED_Y_OFFSET)
	var target_pos = rest_pos + sway_pos + idle_wobble

	gun_sprite.position = gun_sprite.position.lerp(target_pos, delta * AIM_RAISE_SPEED)
	gun_sprite.rotation = lerp(gun_sprite.rotation, sway_pos.x * TILT_AMOUNT, delta * 12.0)

func _fire() -> void:
	is_firing = true

	if left:
		gun_sprite.play("Shoot")
		left = false
	else:
		gun_sprite.play("Shoot2")
		left = true

	sway_vel += Vector2(randf_range(-180.0, 180.0), 420.0)

	PlayerInventory.change_pistol_ammo(-1)

	await gun_sprite.animation_finished
	is_firing = false
	gun_sprite.play("Idle")
