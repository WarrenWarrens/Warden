class_name PickupData
extends Resource

enum PickupType {
	HEALTH,   # Ration / medkit
	STAMINA,  # Stamina drink
	AMMO,     # Reserve ammo box
	WEAPON,   # Unlocks a weapon (or gives ammo if already owned)
}

@export_group("Identity")
@export var display_name: String = "9mm Ammo"
@export var pickup_type: PickupType = PickupType.AMMO
@export var icon: Texture2D                       # Optional 2.5D sprite if not using a 3D box
@export var box_color: Color = Color(0.2, 0.7, 0.3) # MGS2-style color-coded pickup box

@export_group("Values")
@export var amount: int = 12                      # Ammo count, heal amount, or item stack count
@export var instant_use: bool = false             # True = heals on walk-over; False = stores in inventory (MGS2 Ration style)
@export var item_id: String = ""                  # e.g. "ration", "stamina_drink" (used if instant_use = false)
@export var ammo_type: String = "9mm"             # Used by AMMO and duplicate WEAPON pickups
@export var weapon_id: String = ""                # Must match the node name under WeaponManager (e.g. "Magnum")
