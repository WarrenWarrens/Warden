extends Node

var ammo: Dictionary = {
	"9mm": 50,
	"tranq_darts": 12,
	"rubber_slugs": 24,
}

var ammo_max: Dictionary = {
	"9mm": 200,
	"tranq_darts": 30,
	"rubber_slugs": 60,
}

var red_key: bool = false
var blue_key: bool = false
var yellow_key: bool = false

func change_ammo(ammo_type: String, amount: int) -> void:
	var current = ammo.get(ammo_type, 0)
	var limit = ammo_max.get(ammo_type, 999)
	ammo[ammo_type] = clamp(current + amount, 0, limit)

func get_ammo(ammo_type: String) -> int:
	return ammo.get(ammo_type, 0)
