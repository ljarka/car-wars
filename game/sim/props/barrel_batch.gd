## Draws all intact fuel barrels of one arena with two draw calls (drum + band) instead of two per
## barrel, and as many for their shadows (T-061). A barrel shows its own meshes only while it plays
## the hit flash; a destroyed one leaves the batch until the round resets.
## Public: `NODE_NAME`, static `join(visual)`, `set_shown(index, on)`, `is_shown(index)`.
class_name BarrelBatch
extends Node3D

const NODE_NAME: String = "BarrelBatch"
const HIDDEN: Transform3D = Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var _parts: Array[MultiMesh] = []
var _offsets: Array[Transform3D] = []
var _places: Array[Transform3D] = []
var _shown: Array[bool] = []


## Adds the barrel look `visual` (its `MeshInstance3D` children) to the batch beside its prop and
## hides those children. The prop must already stand at its final place.
static func join(visual: Node3D) -> void:
	var prop: Node3D = visual.get_parent() as Node3D
	var holder: Node = prop.get_parent()
	if holder == null:
		return
	var batch: BarrelBatch = holder.get_node_or_null(NODE_NAME) as BarrelBatch
	if batch == null:
		batch = BarrelBatch.new()
		batch.name = NODE_NAME
		batch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		holder.add_child(batch)
		batch._build(visual)
	visual.set_meta(PropVisual.BATCH_META, batch.get_instance_id())
	visual.set_meta(PropVisual.BATCH_INDEX_META, batch._add(prop.transform))
	visual.visibility_changed.connect(PropVisual.sync_batch.bind(visual))
	visual.tree_exited.connect(batch.set_shown.bind(int(visual.get_meta(PropVisual.BATCH_INDEX_META)), false))
	PropVisual.sync_batch(visual)


func set_shown(index: int, on: bool) -> void:
	if _shown[index] == on:
		return
	_shown[index] = on
	for p: int in _parts.size():
		_parts[p].set_instance_transform(index, _places[index] * _offsets[p] if on else HIDDEN)


func is_shown(index: int) -> bool:
	return _shown[index]


func _build(visual: Node3D) -> void:
	for child: Node in visual.get_children():
		var source: MeshInstance3D = child as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = source.mesh
		_parts.append(mm)
		_offsets.append(source.transform)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)


func _add(place: Transform3D) -> int:
	_places.append(place)
	_shown.append(true)
	for p: int in _parts.size():  # growing a MultiMesh clears it: write every place again
		_parts[p].instance_count = _places.size()
		for i: int in _places.size():
			_parts[p].set_instance_transform(i, _places[i] * _offsets[p] if _shown[i] else HIDDEN)
	return _places.size() - 1
