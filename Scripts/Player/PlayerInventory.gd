extends Node

signal weapon_unlocked(weapon_id: String)
signal ammo_changed(ammo_type: String, new_amount: int)
signal item_changed(item_id: String, new_count: int)
signal pickup_feedback(message: String)

# Weapons the player starts with (must match child node names in WeaponManager)
var unlocked_weapons: Array[String] = ["Axe", "Pistol"]

var ammo: Dictionary = {
	"9mm": 50,
	"tranq_darts": 12,
	"rubber_slugs": 24,
	"magnum": 0,
}

var ammo_max: Dictionary = {
	"9mm": 200,
	"tranq_darts": 30,
	"rubber_slugs": 60,
	"magnum": 36,
}

# Stored consumables (MGS2-style inventory stacks)
var items: Dictionary = {
	"ration": 1,
	"stamina_drink": 1,
}

var items_max: Dictionary = {
	"ration": 5,
	"stamina_drink": 5,
}

var red_key: bool = false
var blue_key: bool = false
var yellow_key: bool = false

# --- Ammo Helpers ---
func change_ammo(ammo_type: String, amount: int) -> void:
	var current = ammo.get(ammo_type, 0)
	var limit = ammo_max.get(ammo_type, 999)
	ammo[ammo_type] = clamp(current + amount, 0, limit)
	ammo_changed.emit(ammo_type, ammo[ammo_type])

func get_ammo(ammo_type: String) -> int:
	return ammo.get(ammo_type, 0)

# --- Weapon Helpers ---
func has_weapon(weapon_id: String) -> bool:
	return weapon_id in unlocked_weapons

func unlock_weapon(weapon_id: String) -> bool:
	if has_weapon(weapon_id):
		return false
	unlocked_weapons.append(weapon_id)
	weapon_unlocked.emit(weapon_id)
	return true

# --- Consumable Helpers ---
func get_item_count(item_id: String) -> int:
	return items.get(item_id, 0)

func use_item(item_id: String) -> bool:
	if get_item_count(item_id) <= 0:
		return false

	match item_id:
		"ration":
			if PlayerStats.health >= PlayerStats.max_health:
				pickup_feedback.emit("HEALTH FULL")
				return false
			PlayerStats.change_health(50)
			pickup_feedback.emit("USED RATION (+50 HP)")
		"stamina_drink":
			if PlayerStats.stamina >= PlayerStats.max_stamina:
				pickup_feedback.emit("STAMINA FULL")
				return false
			PlayerStats.change_stamina(400.0)
			pickup_feedback.emit("USED STAMINA DRINK")
		_:
			return false

	items[item_id] -= 1
	item_changed.emit(item_id, items[item_id])
	return true

# --- Unified Pickup Entry Point ---
# Returns true if the pickup should be consumed/removed from the map
func try_collect_pickup(data: PickupData) -> bool:
	match data.pickup_type:
		PickupData.PickupType.AMMO:
			var cur = get_ammo(data.ammo_type)
			var limit = ammo_max.get(data.ammo_type, 999)
			if cur >= limit:
				pickup_feedback.emit("%s FULL" % data.display_name.to_upper())
				return false
			change_ammo(data.ammo_type, data.amount)
			pickup_feedback.emit("+%d %s" % [data.amount, data.display_name.to_upper()])
			return true

		PickupData.PickupType.WEAPON:
			if unlock_weapon(data.weapon_id):
				if data.amount > 0 and data.ammo_type != "":
					change_ammo(data.ammo_type, data.amount)
				pickup_feedback.emit("ACQUIRED: %s" % data.display_name.to_upper())
				return true
			else:
				# MGS2 touch: duplicate weapon pickup converts into ammo
				var cur = get_ammo(data.ammo_type)
				var limit = ammo_max.get(data.ammo_type, 999)
				if data.amount <= 0 or data.ammo_type == "" or cur >= limit:
					pickup_feedback.emit("%s AMMO FULL" % data.display_name.to_upper())
					return false
				change_ammo(data.ammo_type, data.amount)
				pickup_feedback.emit("+%d %s AMMO" % [data.amount, data.display_name.to_upper()])
				return true

		PickupData.PickupType.HEALTH:
			if data.instant_use:
				if PlayerStats.health >= PlayerStats.max_health:
					pickup_feedback.emit("HEALTH FULL")
					return false
				PlayerStats.change_health(data.amount)
				pickup_feedback.emit("+%d HEALTH" % data.amount)
				return true
			return _add_stored_item(data.item_id, data.display_name, data.amount)

		PickupData.PickupType.STAMINA:
			if data.instant_use:
				if PlayerStats.stamina >= PlayerStats.max_stamina:
					pickup_feedback.emit("STAMINA FULL")
					return false
				PlayerStats.change_stamina(data.amount)
				pickup_feedback.emit("+%d STAMINA" % data.amount)
				return true
			return _add_stored_item(data.item_id, data.display_name, data.amount)

	return false

func _add_stored_item(item_id: String, display_name: String, amount: int) -> bool:
	var cur = items.get(item_id, 0)
	var limit = items_max.get(item_id, 5)
	if cur >= limit:
		pickup_feedback.emit("%s FULL" % display_name.to_upper())
		return false
	items[item_id] = clamp(cur + amount, 0, limit)
	item_changed.emit(item_id, items[item_id])
	pickup_feedback.emit("+%d %s (%d/%d)" % [amount, display_name.to_upper(), items[item_id], limit])
	return true
