class_name GunData
extends Resource

enum DamageType {
	LETHAL,
	NON_LETHAL_TRANQ,   # Sleep / tranquilizer buildup
	NON_LETHAL_STUN,    # Taser / rubber bullet knockout
}

enum FireMode {
	SEMI,
	AUTO,
}

@export_group("Identity")
@export var weapon_name: String = "Pistol"
@export var damage_type: DamageType = DamageType.LETHAL
@export var crosshair_texture: Texture2D

@export_group("Combat & Ammo")
@export var ammo_type: String = "9mm"         # e.g. "9mm", "tranq_darts", "rubber_slugs"
@export var damage: float = 15.0              # Health damage (lethal) OR knockout/tranq buildup (non-lethal)
@export var fire_mode: FireMode = FireMode.SEMI
@export var mag_size: int = 12
@export var range_meters: float = 30.0
@export var noise_radius: float = 20.0        # Great for stealth / suppressed or non-lethal guns!
@export var pellets_per_shot: int = 1         # >1 for shotguns or flechette/beanbag rounds
@export var spread_degrees: float = 0.0
@export var non_lethal_duration: float = 3.0  # Seconds for non-lethal body shots to drain stamina

@export_group("Handling & Spring Wobble")
@export var alternate_shoot_anims: bool = false  # True for Dual Berettas ("Shoot" / "Shoot2")
@export var lowered_y_offset: float = 140.0
@export var aim_raise_speed: float = 12.0
@export var sway_sensitivity: float = 0.6
@export var spring_stiffness: float = 300.0
@export var spring_damping: float = 30.0
@export var recoil_kick: Vector2 = Vector2(180.0, 420.0) # X = random horizontal range, Y = upward kick
@export var wobble_amp: Vector2 = Vector2(3.5, 2.5)

# 0.5 = light & snappy, 1.0 = standard pistol, 2.0+ = heavy & wobbly
@export_range(0.5, 3.0, 0.05) var weight: float = 1.0
