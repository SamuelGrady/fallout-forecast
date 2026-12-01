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
func record_position() -> void:
	_history.append({"ms": Time.get_ticks_msec(), "pos": global_position})
	if _history.size() > HISTORY_LIMIT:
		_history.remove_at(0)


## Host: interpolated world position at `target_ms` (ticks_msec).
func sample_position(target_ms: int) -> Vector3:
	if _history.is_empty() or target_ms >= int(_history[-1].ms):
		return global_position
	if target_ms <= int(_history[0].ms):
		return _history[0].pos
	for i in range(_history.size() - 1, 0, -1):
		var a: Dictionary = _history[i - 1]
		var b: Dictionary = _history[i]
		if target_ms >= int(a.ms):
			var span := float(int(b.ms) - int(a.ms))
			var frac := (float(target_ms - int(a.ms)) / span) if span > 0.0 else 1.0
			return (a.pos as Vector3).lerp(b.pos as Vector3, clampf(frac, 0.0, 1.0))
	return global_position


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
