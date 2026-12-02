## Builds a single smooth, solid convex collision hull for the desert jump mound (zero hollow
## underside and zero stepped box seams).
extends StaticBody3D


func _ready() -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([
		Vector3(-4.0, 0.0, 0.0), Vector3(4.0, 0.0, 0.0),
		Vector3(-7.5, 0.0, -10.0), Vector3(7.5, 0.0, -10.0),
		Vector3(-4.0, 0.0, -16.0), Vector3(4.0, 0.0, -16.0),
		Vector3(-4.0, 1.35, -10.0), Vector3(4.0, 1.35, -10.0),
	])
	var col := CollisionShape3D.new()
	col.name = "MoundHull"
	col.shape = shape
	add_child(col)
