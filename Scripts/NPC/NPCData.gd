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
