class_name BaseGun
extends Node3D

@export var data: GunData

@onready var gun_sprite: AnimatedSprite2D = $CanvasLayer/Control/GunSprite
@onready var gun_rays: Node3D = $GunRays

# Add near the top of BaseGun.gd
signal ammo_changed(display_text: String)

var reload_token: int = 0

var is_gun: bool = true
var is_aiming: bool = false
var is_busy: bool = false          # True while firing or reloading
var ammo_in_mag: int = 0
var use_alt_shoot: bool = false

# --- Spring Motion State ---
var base_pos: Vector2
var sway_target: Vector2 = Vector2.ZERO
var sway_pos: Vector2 = Vector2.ZERO
var sway_vel: Vector2 = Vector2.ZERO
var wobble_time: float = 0.0

const SWAY_MAX_OFFSET: Vector2 = Vector2(90.0, 55.0)
const SWAY_RETURN_SPEED: float = 6.0
const TILT_AMOUNT: float = 0.0018

func _ready() -> void:
	base_pos = gun_sprite.position
	if data:
		ammo_in_mag = data.mag_size
		gun_sprite.position = base_pos + Vector2(0.0, data.lowered_y_offset)
		_configure_rays()
	gun_sprite.play("Idle")

func _configure_rays() -> void:
	for ray in gun_rays.get_children():
		if ray is RayCast3D:
			ray.target_position = Vector3(0.0, 0.0, -data.range_meters)

func set_equipped(active: bool) -> void:
	visible = active
	set_process(active)
	set_physics_process(active)
	if has_node("CanvasLayer"):
		$CanvasLayer.visible = active

	if active:
		ammo_changed.emit(get_ammo_display())
	else:
		# Cancel any in-progress reload or firing animation cleanly
		reload_token += 1
		is_busy = false
		set_aiming(false)
		gun_sprite.play("Idle")

func set_aiming(aiming: bool) -> void:
	is_aiming = aiming
	if not aiming:
		sway_target = Vector2.ZERO

func add_mouse_sway(mouse_relative: Vector2) -> void:
	if not data: return
	sway_target += mouse_relative * data.sway_sensitivity
	sway_target.x = clamp(sway_target.x, -SWAY_MAX_OFFSET.x, SWAY_MAX_OFFSET.x)
	sway_target.y = clamp(sway_target.y, -SWAY_MAX_OFFSET.y, SWAY_MAX_OFFSET.y)

func _process(delta: float) -> void:
	if not data: return
	_update_gun_motion(delta)

	var can_act = bool(PlayerStats.get_action()) and not is_busy
	if not can_act:
		return

	if Input.is_action_just_pressed("reload") and ammo_in_mag < data.mag_size:
		_reload()
		return

	var wants_fire = (
		Input.is_action_pressed("shoot")
		if data.fire_mode == GunData.FireMode.AUTO
		else Input.is_action_just_pressed("shoot")
	)

	if wants_fire and is_aiming:
		if ammo_in_mag > 0:
			_fire()
		else:
			_on_dry_fire()

func _update_gun_motion(delta: float) -> void:
	sway_target = sway_target.lerp(Vector2.ZERO, delta * SWAY_RETURN_SPEED)

	var displacement = sway_pos - sway_target
	var spring_accel = (-data.spring_stiffness * displacement) - (data.spring_damping * sway_vel)
	sway_vel += spring_accel * delta
	sway_pos += sway_vel * delta

	var idle_wobble = Vector2.ZERO
	if is_aiming:
		wobble_time += delta
		idle_wobble.x = sin(wobble_time * 2.4) * data.wobble_amp.x
		idle_wobble.y = cos(wobble_time * 1.8) * data.wobble_amp.y

	var rest_pos = base_pos if is_aiming else base_pos + Vector2(0.0, data.lowered_y_offset)
	var target_pos = rest_pos + sway_pos + idle_wobble

	gun_sprite.position = gun_sprite.position.lerp(target_pos, delta * data.aim_raise_speed)
	gun_sprite.rotation = lerp(gun_sprite.rotation, sway_pos.x * TILT_AMOUNT, delta * 12.0)

func _fire() -> void:
	is_busy = true
	ammo_in_mag -= 1
	ammo_changed.emit(get_ammo_display())

	var anim_name = "Shoot"
	if data.alternate_shoot_anims and gun_sprite.sprite_frames.has_animation("Shoot2"):
		anim_name = "Shoot2" if use_alt_shoot else "Shoot"
		use_alt_shoot = not use_alt_shoot
	gun_sprite.play(anim_name)

	sway_vel += Vector2(
		randf_range(-data.recoil_kick.x, data.recoil_kick.x),
		data.recoil_kick.y
	)

	_execute_shot()

	var my_token = reload_token
	await gun_sprite.animation_finished
	if my_token != reload_token:
		return

	is_busy = false
	gun_sprite.play("Idle")

func _reload() -> void:
	var needed = data.mag_size - ammo_in_mag
	var available = PlayerInventory.get_ammo(data.ammo_type)
	if needed <= 0 or available <= 0:
		return

	is_busy = true
	reload_token += 1
	var my_token = reload_token

	if gun_sprite.sprite_frames.has_animation("Reload"):
		gun_sprite.play("Reload")
		await gun_sprite.animation_finished
	else:
		# Fallback timer while you're still adding reload sprites to a gun
		await get_tree().create_timer(1.2).timeout

	# If the weapon was holstered mid-reload (e.g. grabbed a ledge), abort safely
	if my_token != reload_token:
		return

	var loaded = min(needed, available)
	PlayerInventory.change_ammo(data.ammo_type, -loaded)
	ammo_in_mag += loaded
	ammo_changed.emit(get_ammo_display())

	is_busy = false
	gun_sprite.play("Idle")
	
func _on_dry_fire() -> void:
	# Automatically trigger a reload if you click on an empty mag with reserve ammo
	if PlayerInventory.get_ammo(data.ammo_type) > 0:
		_reload()
		
# --- Override Hook for Special Weapons ---
func _execute_shot() -> void:
	var primary_ray: RayCast3D = gun_rays.get_child(0)
	if not primary_ray: return

	for i in range(data.pellets_per_shot):
		var spread_rad = deg_to_rad(data.spread_degrees)
		primary_ray.rotation = Vector3(
			randf_range(-spread_rad, spread_rad),
			randf_range(-spread_rad, spread_rad),
			0.0
		)
		primary_ray.force_raycast_update()

		if primary_ray.is_colliding():
			var hit_target = primary_ray.get_collider()
			var hit_info = {
				"damage": data.damage,
				"damage_type": data.damage_type,
				"is_lethal": data.damage_type == GunData.DamageType.LETHAL,
				"hit_point": primary_ray.get_collision_point(),
				"hit_normal": primary_ray.get_collision_normal(),
				"weapon_name": data.weapon_name,
			}
			if hit_target.has_method("take_hit"):
				hit_target.take_hit(hit_info)

	primary_ray.rotation = Vector3.ZERO

#func _reload() -> void:
	#var needed = data.mag_size - ammo_in_mag
	#var available = PlayerInventory.get_ammo(data.ammo_type)
	#if needed <= 0 or available <= 0:
		#return
#
	#is_busy = true
	#if gun_sprite.sprite_frames.has_animation("Reload"):
		#gun_sprite.play("Reload")
		#await gun_sprite.animation_finished
	#else:
		#await get_tree().create_timer(1.0).timeout
#
	#var loaded = min(needed, available)
	#PlayerInventory.change_ammo(data.ammo_type, -loaded)
	#ammo_in_mag += loaded
#
	#is_busy = false
	#gun_sprite.play("Idle")
#
#func _on_dry_fire() -> void:
	## Play a click sound or auto-trigger reload later
	#pass

func get_ammo_display() -> String:
	if not data: return ""
	return "%d / %d" % [ammo_in_mag, PlayerInventory.get_ammo(data.ammo_type)]
