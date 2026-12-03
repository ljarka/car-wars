## Pool of reusable `Explosion` scenes (T-012): KO explosions never instantiate a scene mid-fight.
## Instances are created up front (`capacity`), hidden when idle, and grown on demand up to
## `MAX_SIZE` (the oldest busy one is restarted beyond that). Presentation only.
## Public: `setup(capacity)`, `spawn(world_pos, size = 1.0) -> Explosion`, `size()`, `busy_count()`.
class_name ExplosionPool
extends Node3D

const MAX_SIZE: int = 6

var _items: Array[Explosion] = []
var _next: int = 0


func setup(capacity: int = 2) -> void:
	for i: int in maxi(capacity, 1):
		_add()


func spawn(world_pos: Vector3, p_size: float = 1.0) -> Explosion:
	var e: Explosion = null
	for item: Explosion in _items:
		if not item.busy:
			e = item
			break
	if e == null:
		if _items.size() < MAX_SIZE:
			e = _add()
		else:
			e = _items[_next % _items.size()]
			_next += 1
	for item: Explosion in _items:
		if item != e:
			item.mute_light()
	e.global_position = world_pos
	e.reset_physics_interpolation()  # a reused instance must not slide over from its last spot
	e.play(p_size)
	return e


func size() -> int:
	return _items.size()


func busy_count() -> int:
	var n: int = 0
	for item: Explosion in _items:
		if item.busy:
			n += 1
	return n


func _add() -> Explosion:
	var e: Explosion = (load(Explosion.SCENE) as PackedScene).instantiate() as Explosion
	e.pooled = true
	e.name = "Explosion_%d" % _items.size()
	add_child(e)
	e.visible = false
	_items.append(e)
	return e
