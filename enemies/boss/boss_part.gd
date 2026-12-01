extends StaticBody3D
## A hittable piece of Cumulus (a sac or the core). Guns find it through the
## "boss_parts" group; damage goes to the boss, which decides what it does.

var boss: Node
var index := -1
var _mesh: MeshInstance3D
var _flash_left := 0.0
## Host: recent world positions for lag-compensated client shots (LagComp).
var _history: Array[Dictionary] = []
const HISTORY_LIMIT := 40


func _ready() -> void:
	add_to_group("boss_parts")
	collision_layer = 1 << 2
	collision_mask = 0
	for c in get_children():
		if c is MeshInstance3D:
			_mesh = c


## Host, online only: the boss calls this once it has moved for the frame.
## Stores the boss center too, so the body and the sac orbit can be rewound
## by different amounts (clients draw them with different delays).
func record_position() -> void:
	var center: Vector3 = (boss as Node3D).global_position if boss is Node3D else global_position
	_history.append({"ms": Time.get_ticks_msec(), "pos": global_position, "center": center})
	if _history.size() > HISTORY_LIMIT:
		_history.remove_at(0)


## Host: world position at `target_ms` (ticks_msec). With `orbit_ms` >= 0 the
## boss center is taken at `target_ms` and this part's offset from it at
## `orbit_ms`.
func sample_position(target_ms: int, orbit_ms := -1) -> Vector3:
	if orbit_ms < 0:
		return _sample("pos", target_ms)
	return _sample("center", target_ms) + _sample("pos", orbit_ms) - _sample("center", orbit_ms)


func _sample(key: String, target_ms: int) -> Vector3:
	if _history.is_empty():
		return global_position if key == "pos" else ((boss as Node3D).global_position if boss is Node3D else global_position)
	if target_ms >= int(_history[-1].ms):
		return _history[-1][key]
	if target_ms <= int(_history[0].ms):
		return _history[0][key]
	for i in range(_history.size() - 1, 0, -1):
		var a: Dictionary = _history[i - 1]
		var b: Dictionary = _history[i]
		if target_ms >= int(a.ms):
			var span := float(int(b.ms) - int(a.ms))
			var frac := (float(target_ms - int(a.ms)) / span) if span > 0.0 else 1.0
			return (a[key] as Vector3).lerp(b[key] as Vector3, clampf(frac, 0.0, 1.0))
	return _history[-1][key]


## World-space radius of the hit sphere (the boss grows in on spawn).
func hit_radius() -> float:
	var cs := get_child(0) as CollisionShape3D
	var r := (cs.shape as SphereShape3D).radius if cs and cs.shape is SphereShape3D else 1.7
	return r * global_basis.get_scale().x


func take_damage(amount: float, source: Node = null) -> void:
	if boss:
		boss.damage_part(index, amount, source, global_position)


## Guns call this with the exact hit point so feedback lands where you shot.
func take_bullet(amount: float, point: Vector3, source: Node, _rewound_pos := Vector3.INF, _critical_bonus := 1.0) -> void:
	if boss:
		boss.damage_part(index, amount, source, point)


func hit_flash() -> void:
	_flash_left = 0.08
	if _mesh:
		_mesh.material_overlay = _flash_material()


func reveal(_seconds: float) -> void:
	pass


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0 and _mesh:
			_mesh.material_overlay = null


static var _flash: StandardMaterial3D
static func _flash_material() -> StandardMaterial3D:
	if _flash == null:
		_flash = StandardMaterial3D.new()
		_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash.albedo_color = Color(1, 1, 1, 0.6)
		_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash.grow = true
		_flash.grow_amount = 0.05
	return _flash
