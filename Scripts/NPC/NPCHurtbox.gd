class_name NPCHurtbox
extends Area3D

@export var is_head: bool = false

# BaseGun calls take_hit() on whatever its RayCast3D hits
func take_hit(hit_info: Dictionary) -> void:
	var npc = get_parent()
	if npc and npc.has_method("receive_hit"):
		hit_info["is_headshot"] = is_head
		npc.receive_hit(hit_info)
