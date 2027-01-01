class_name NPCData
extends Resource

@export_group("Identity")
@export var npc_name: String = "Guard"
@export var is_hostile: bool = true

@export_group("Vitals")
@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
@export var headshot_multiplier: float = 2.5   # Lethal headshot damage multiplier
@export var sleep_duration: float = 10.0       # Seconds before waking up

@export_group("Loot Drops")
@export var possible_drops: Array[PickupData] = []
@export_range(0.0, 1.0, 0.05) var drop_chance: float = 1.0
