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
	var post_shape := BoxShape3D.new()
	post_shape.size = Vector3(0.24, 1.75, 0.24)
	for sx: float in [-1.0, 1.0]:
		var pcol := CollisionShape3D.new()
		pcol.name = "PostL" if sx < 0.0 else "PostR"
		pcol.shape = post_shape
		pcol.position = Vector3(sx * 4.35, 0.88, -9.85)
		add_child(pcol)
