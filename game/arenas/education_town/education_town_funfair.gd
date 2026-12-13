## Amusement-park / funfair landmarks for `arena:education_town` (T-055): floating hot-air
## balloons, a colourful Ferris wheel landmark, striped carnival tents, Coin Street market stalls,
## and rainbow Paint Shop fascia. Shares materials and disables shadows to keep mobile GPU fast.
## Public (static): `build(parent, mats) -> Node3D`.
class_name EducationTownFunfair
extends RefCounted


static func build(parent: Node3D, mats: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Funfair"
	parent.add_child(root)
	var pal: Array[Material] = _bright_palette(mats)
	_build_balloons(root, pal, mats["dark"] as Material)
	_build_ferris_wheel(root, Vector3(134.0, 0.0, -16.0), pal, mats["white"] as Material)
	_build_carnival_tents(root, pal, mats["white"] as Material)
	_build_market_stalls(root, pal, mats["white"] as Material)
	_build_workshop_rainbow(root, pal)
	_build_cannons(root)
	var pipe := WarpSlidePipe.new()
	pipe.name = "WarpSlidePipe"
	root.add_child(pipe)
	return root


static func _bright_palette(mats: Dictionary) -> Array[Material]:
	var pink := StandardMaterial3D.new()
	pink.albedo_color = Color(0.98, 0.34, 0.62)
	pink.roughness = 0.4
	var purple := StandardMaterial3D.new()
	purple.albedo_color = Color(0.58, 0.32, 0.94)
	purple.roughness = 0.4
	var cyan := StandardMaterial3D.new()
	cyan.albedo_color = Color(0.12, 0.78, 0.88)
	cyan.roughness = 0.4
	return [
		mats["red"] as Material, mats["gold"] as Material, cyan,
		pink, mats["green"] as Material, purple, mats["blue"] as Material,
	]


static func _build_balloons(root: Node3D, pal: Array[Material], dark: Material) -> void:
	var sph := SphereMesh.new()
	sph.radius = 6.5
	sph.height = 14.0
	sph.radial_segments = 16
	sph.rings = 10
	var basket := BoxMesh.new()
	basket.size = Vector3(2.2, 1.8, 2.2)
	var spots: Array[Vector3] = [
		Vector3(-125.0, 44.0, -125.0), Vector3(125.0, 52.0, -125.0),
		Vector3(-125.0, 48.0, 125.0), Vector3(125.0, 42.0, 125.0),
		Vector3(0.0, 56.0, -135.0), Vector3(-135.0, 46.0, 0.0),
	]
	for i: int in spots.size():
		var p: Vector3 = spots[i]
		_mi(root, sph, pal[i % pal.size()], p)
		_mi(root, basket, dark, p + Vector3(0.0, -9.2, 0.0))


static func _build_ferris_wheel(root: Node3D, pos: Vector3, pal: Array[Material], white: Material) -> void:
	var fw := Node3D.new()
	fw.name = "FerrisWheel"
	fw.position = pos
	fw.rotation_degrees.y = 90.0
	root.add_child(fw)
	var leg := BoxMesh.new()
	leg.size = Vector3(1.1, 28.0, 1.1)
	for sx: float in [-4.5, 4.5]:
		for sz: float in [-2.6, 2.6]:
			var m: MeshInstance3D = _mi(fw, leg, white, Vector3(sx * 0.5, 13.5, sz))
			m.rotation_degrees.z = -12.0 if sx > 0.0 else 12.0
	_solid_box(fw, Vector3(0.0, 3.0, 0.0), Vector3(10.0, 6.0, 6.6))
	var hub := Vector3(0.0, 24.0, 0.0)
	var radius: float = 16.0
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.55
	ring.outer_radius = radius + 0.55
	ring.rings = 24
	ring.ring_segments = 8
	var rim: MeshInstance3D = _mi(fw, ring, pal[1], hub)
	rim.rotation_degrees.x = 90.0
	var spoke := BoxMesh.new()
	spoke.size = Vector3(0.45, radius * 2.0, 0.45)
	for k: int in 4:
		var sp: MeshInstance3D = _mi(fw, spoke, white, hub)
		sp.rotation_degrees.z = float(k) * 45.0
	var cab := BoxMesh.new()
	cab.size = Vector3(2.4, 2.6, 2.4)
	for i: int in 8:
		var ang: float = TAU * float(i) / 8.0
		_mi(fw, cab, pal[i % pal.size()], hub + Vector3(cos(ang) * radius, sin(ang) * radius - 1.2, 0.0))


static func _build_carnival_tents(root: Node3D, pal: Array[Material], white: Material) -> void:
	var base := CylinderMesh.new()
	base.top_radius = 6.2
	base.bottom_radius = 6.5
	base.height = 3.6
	base.radial_segments = 14
	var roof := CylinderMesh.new()
	roof.top_radius = 0.25
	roof.bottom_radius = 7.4
	roof.height = 5.4
	roof.radial_segments = 14
	var flag := BoxMesh.new()
	flag.size = Vector3(2.4, 1.2, 0.15)
	var spots: Array[Vector3] = [
		Vector3(-42.0, 0.0, 26.0), Vector3(42.0, 0.0, -24.0),
		Vector3(42.0, 0.0, 32.0), Vector3(-42.0, 0.0, -18.0),
	]
	for i: int in spots.size():
		var p: Vector3 = spots[i]
		_mi(root, base, white, p + Vector3(0.0, 1.8, 0.0))
		_mi(root, roof, pal[(i * 2) % pal.size()], p + Vector3(0.0, 6.3, 0.0))
		_mi(root, flag, pal[(i * 2 + 1) % pal.size()], p + Vector3(1.1, 9.6, 0.0))
		_solid_cyl(root, p + Vector3(0.0, 2.2, 0.0), 6.4, 4.4)


static func _build_market_stalls(root: Node3D, pal: Array[Material], white: Material) -> void:
	var counter := BoxMesh.new()
	counter.size = Vector3(7.6, 2.0, 3.2)
	var post := BoxMesh.new()
	post.size = Vector3(0.28, 2.2, 0.28)
	var canopy := BoxMesh.new()
	canopy.size = Vector3(8.4, 0.7, 4.4)
	var spots: Array[Vector3] = [
		Vector3(56.0, 0.0, 64.0), Vector3(78.0, 0.0, 64.0), Vector3(100.0, 0.0, 64.0),
		Vector3(56.0, 0.0, 96.0), Vector3(78.0, 0.0, 96.0), Vector3(100.0, 0.0, 96.0),
	]
	for i: int in spots.size():
		var p: Vector3 = spots[i]
		_mi(root, counter, white, p + Vector3(0.0, 1.0, 0.0))
		_mi(root, post, white, p + Vector3(-3.5, 3.0, 0.0))
		_mi(root, post, white, p + Vector3(3.5, 3.0, 0.0))
		_mi(root, canopy, pal[i % pal.size()], p + Vector3(0.0, 4.2, 0.0))
		_solid_box(root, p + Vector3(0.0, 2.2, 0.0), Vector3(7.8, 4.4, 3.4))


static func _build_workshop_rainbow(root: Node3D, pal: Array[Material]) -> void:
	var stripe := BoxMesh.new()
	stripe.size = Vector3(2.9, 0.85, 0.3)
	for i: int in 7:
		var x: float = -8.7 + float(i) * 2.9
		_mi(root, stripe, pal[i % pal.size()], Vector3(x, 6.6, 81.05))


static func _build_cannons(root: Node3D) -> void:
	# Placed well clear of the WarpSlidePipe: 2 guarding North Math Gate, 2 guarding Coin Street.
	var specs: Array = [
		[Vector3(-18.0, 0.0, -56.0), 90.0, 0.0],
		[Vector3(18.0, 0.0, -56.0), 270.0, 1.7],
		[Vector3(68.0, 0.0, 68.0), 0.0, 0.85],
		[Vector3(92.0, 0.0, 92.0), 180.0, 2.55],
	]
	for i: int in specs.size():
		var sp: Array = specs[i] as Array
		var c := FunfairCannon.new()
		c.name = "Cannon%d" % i
		c.position = sp[0] as Vector3
		c.rotation_degrees.y = float(sp[1])
		c.phase_offset_s = float(sp[2])
		root.add_child(c)


static func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


static func _solid_box(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var s := BoxShape3D.new()
	s.size = size
	_solid_body(parent, pos, s)


static func _solid_cyl(parent: Node3D, pos: Vector3, radius: float, height: float) -> void:
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	_solid_body(parent, pos, s)


static func _solid_body(parent: Node3D, pos: Vector3, shape: Shape3D) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = pos
	var c := CollisionShape3D.new()
	c.shape = shape
	b.add_child(c)
	parent.add_child(b)
