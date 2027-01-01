class_name WeaponManager
extends Node3D

signal ammo_updated(display_text: String, show_ammo: bool)

@onready var crosshair: Sprite2D = $WeaponHUD/CenterContainer/Crosshair

var weapons: Array[Node] = []
var current_index: int = 0
var default_crosshair_texture: Texture2D


func _process(_delta: float) -> void:
	if not crosshair.visible:
		return

	var w = get_current_weapon()
	if w and w.has_method("get_aim_screen_position"):
		crosshair.global_position = w.get_aim_screen_position()
	else:
		crosshair.global_position = get_viewport().get_visible_rect().size * 0.5
		
func _ready() -> void:
	default_crosshair_texture = crosshair.texture
	crosshair.visible = false
	crosshair.centered = true

	for child in get_children():
		if child is Node3D:
			weapons.append(child)
			_set_weapon_active(child, false) # Start everything hidden
			if child.has_signal("ammo_changed"):
				child.ammo_changed.connect(_on_weapon_ammo_changed)

	PlayerInventory.weapon_unlocked.connect(_on_weapon_unlocked)
	PlayerInventory.ammo_changed.connect(_on_reserve_ammo_changed)

	# Equip the first unlocked weapon
	for i in range(weapons.size()):
		if PlayerInventory.has_weapon(weapons[i].name):
			equip_weapon(i)
			break

func get_current_weapon() -> Node:
	if weapons.is_empty():
		return null
	return weapons[current_index]

func can_switch() -> bool:
	var w = get_current_weapon()
	if w == null:
		return false
	return not bool(w.get("is_busy"))

func switch_next() -> void:
	if weapons.size() <= 1 or not can_switch():
		return

	# Cycle forward until we hit the next unlocked weapon
	for step in range(1, weapons.size()):
		var next_idx = (current_index + step) % weapons.size()
		if PlayerInventory.has_weapon(weapons[next_idx].name):
			equip_weapon(next_idx)
			return

func _on_weapon_unlocked(weapon_id: String) -> void:
	# Optional: print or auto-equip here if you want; right now it adds to your rotation
	print("Unlocked weapon: ", weapon_id)
	
func _on_reserve_ammo_changed(_ammo_type: String, _new_amount: int) -> void:
	# Refresh the "mag / reserve" HUD right away when walking over an ammo box
	var current = get_current_weapon()
	if current and current.get("is_gun") == true and current.has_method("get_ammo_display"):
		ammo_updated.emit(current.get_ammo_display(), true)

func equip_current() -> void:
	if weapons.size() > 0:
		equip_weapon(current_index)

func equip_weapon(index: int) -> void:
	current_index = clampi(index, 0, weapons.size() - 1)

	for i in range(weapons.size()):
		_set_weapon_active(weapons[i], i == current_index)

	var current = get_current_weapon()
	var is_gun = current.get("is_gun") == true

	# Swap crosshair texture if this gun defines a custom one
	if is_gun and current.get("data") and current.data.crosshair_texture:
		crosshair.texture = current.data.crosshair_texture
	else:
		crosshair.texture = default_crosshair_texture

	crosshair.visible = false

	if is_gun and current.has_method("get_ammo_display"):
		ammo_updated.emit(current.get_ammo_display(), true)
	else:
		ammo_updated.emit("", false)

func hide_weapons() -> void:
	for w in weapons:
		_set_weapon_active(w, false)
	crosshair.visible = false
	ammo_updated.emit("", false)

func set_aiming(aiming: bool) -> void:
	var w = get_current_weapon()
	if w == null:
		return
	if w.has_method("set_aiming"):
		w.set_aiming(aiming)
	crosshair.visible = aiming and (w.get("is_gun") == true)

func add_mouse_sway(mouse_relative: Vector2) -> void:
	var w = get_current_weapon()
	if w and w.has_method("add_mouse_sway"):
		w.add_mouse_sway(mouse_relative)

func _set_weapon_active(weapon: Node, active: bool) -> void:
	if weapon.has_method("set_equipped"):
		weapon.set_equipped(active)
	else:
		# Fallback for melee weapons (like Axe) that don't inherit BaseGun
		weapon.visible = active
		weapon.set_process(active)
		weapon.set_physics_process(active)
		if weapon.has_node("CanvasLayer"):
			weapon.get_node("CanvasLayer").visible = active

func _on_weapon_ammo_changed(display_text: String) -> void:
	ammo_updated.emit(display_text, true)
