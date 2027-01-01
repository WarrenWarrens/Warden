class_name ItemPickup
extends Area3D

@export var data: PickupData
@export var spin_speed: float = 2.0
@export var bob_height: float = 0.08
@export var bob_speed: float = 3.0

@onready var visual_root: Node3D = $VisualRoot
@onready var box_mesh: MeshInstance3D = $VisualRoot/BoxMesh
@onready var sprite: Sprite3D = $VisualRoot/Sprite3D
@onready var glow_light: OmniLight3D = $OmniLight3D

var base_visual_y: float = 0.35
var time_passed: float = 0.0
var can_collect: bool = true

func _ready() -> void:
	visual_root.position.y = base_visual_y
	body_entered.connect(_on_body_entered)
	_apply_visuals()


func setup(pickup_data: PickupData, pop_from_npc: bool = false) -> void:
	data = pickup_data
	if is_node_ready():
		_apply_visuals()
	if pop_from_npc:
		_play_drop_hop()

func _apply_visuals() -> void:
	if not data:
		return

	if data.icon:
		sprite.texture = data.icon
		sprite.visible = true
		box_mesh.visible = false
	else:
		sprite.visible = false
		box_mesh.visible = true
		var mat := StandardMaterial3D.new()
		mat.albedo_color = data.box_color
		mat.emission_enabled = true
		mat.emission = data.box_color
		mat.emission_energy_multiplier = 0.35
		box_mesh.set_surface_override_material(0, mat)

	if glow_light:
		glow_light.light_color = data.box_color

func _process(delta: float) -> void:
	time_passed += delta
	visual_root.rotate_y(spin_speed * delta)
	visual_root.position.y = base_visual_y + sin(time_passed * bob_speed) * bob_height

func _play_drop_hop() -> void:
	can_collect = false
	var start_pos := global_position
	var angle := randf() * TAU
	var land_offset := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.6, 1.1)
	var end_pos := start_pos + land_offset

	# Little MGS2 pop-up arc before settling on the floor
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position:x", end_pos.x, 0.35)
	tween.tween_property(self, "global_position:z", end_pos.z, 0.35)
	tween.tween_property(self, "global_position:y", start_pos.y + 0.7, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(self, "global_position:y", start_pos.y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await tween.finished
	can_collect = true

	# Check if the player is already standing on top of the drop when it lands
	for body in get_overlapping_bodies():
		_on_body_entered(body)

func _on_body_entered(body: Node3D) -> void:
	#print("PICKUP HIT BY: ", body.name, " | groups:", body.get_groups(), " | can_collect:", can_collect, " | has_data:", data != null)
	if not can_collect or not data or not body.is_in_group("player"):
		return

	if PlayerInventory.try_collect_pickup(data):
		queue_free()
