## Architectural & funfair facade details for the tall yellow Tower 4 (`(58, -58)`, 22 x 32.3 x 22 m)
## in `arena:education_town` (T-055): corner pilasters, 5-story cornices, framed multi-pane windows,
## striped ground-floor awnings, flower-box balconies, South balloon dock sign & floor gauge.
## All visuals share materials and disable shadows for fast mobile rendering.
## Public (static): `build(parent, center, mats) -> Node3D`.
class_name EducationTownTower
extends RefCounted

const HW: float = 11.0
const HEIGHT: float = 32.3


static func build(parent: Node3D, center: Vector3, mats: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "YellowTowerDetail"
	root.position = Vector3(center.x, 0.0, center.z)
	parent.add_child(root)
	var m: Dictionary = _tower_materials(mats)
	_build_frame(root, m)
	_build_windows(root, m)
	_build_awnings_and_balconies(root, m)
	_build_south_dock_facade(root, m)
	_build_roof_parapet(root, m)
	return root


static func _tower_materials(mats: Dictionary) -> Dictionary:
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color(0.98, 0.95, 0.88)
	cream.roughness = 0.5
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.18, 0.44, 0.72)
	glass.metallic = 0.35
	glass.roughness = 0.18
	var warm_glow := StandardMaterial3D.new()
	warm_glow.albedo_color = Color(1.0, 0.86, 0.32)
	warm_glow.emission_enabled = true
	warm_glow.emission = Color(1.0, 0.76, 0.18)
	warm_glow.emission_energy_multiplier = 1.6
	var coral := StandardMaterial3D.new()
	coral.albedo_color = Color(0.94, 0.32, 0.30)
	coral.roughness = 0.45
	var sky := StandardMaterial3D.new()
	sky.albedo_color = Color(0.20, 0.66, 0.96)
	sky.roughness = 0.45
	return {
		"cream": cream, "glass": glass, "glow": warm_glow, "coral": coral, "sky": sky,
		"white": mats["white"] as Material, "red": mats["red"] as Material,
		"blue": mats["blue"] as Material, "green": mats["green"] as Material,
		"gold": mats["gold"] as Material, "dark": mats["dark"] as Material,
	}


static func _build_frame(root: Node3D, m: Dictionary) -> void:
	# Ground plinth + 4 full-height corner pilasters.
	_box(root, Vector3(0.0, 1.1, 0.0), Vector3(22.7, 2.2, 22.7), m["cream"] as Material)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(root, Vector3(sx * 10.65, HEIGHT * 0.5, sz * 10.65), Vector3(1.65, HEIGHT, 1.65), m["cream"] as Material)
			_box(root, Vector3(sx * 10.65, HEIGHT + 0.55, sz * 10.65), Vector3(2.0, 0.9, 2.0), m["coral"] as Material)
	# 4 horizontal floor cornices splitting the facade into 5 stories.
	var accents: Array[Material] = [m["sky"] as Material, m["coral"] as Material, m["green"] as Material, m["sky"] as Material]
	var story_ys: Array[float] = [6.2, 12.6, 19.0, 25.4]
	for i: int in story_ys.size():
		var y: float = story_ys[i]
		_box(root, Vector3(0.0, y, 0.0), Vector3(22.75, 0.52, 22.75), m["cream"] as Material)
		_box(root, Vector3(0.0, y - 0.36, 0.0), Vector3(22.88, 0.24, 22.88), accents[i])


static func _build_windows(root: Node3D, m: Dictionary) -> void:
	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(3.1, 3.6, 0.22)
	var pane_mesh := BoxMesh.new()
	pane_mesh.size = Vector3(2.5, 3.0, 0.28)
	var sill_mesh := BoxMesh.new()
	sill_mesh.size = Vector3(3.5, 0.34, 0.52)
	var bar_v := BoxMesh.new()
	bar_v.size = Vector3(0.16, 3.0, 0.34)
	var bar_h := BoxMesh.new()
	bar_h.size = Vector3(2.5, 0.16, 0.34)
	var sill_mats: Array[Material] = [m["sky"] as Material, m["coral"] as Material, m["green"] as Material]
	var floor_ys: Array[float] = [9.4, 15.8, 22.2, 28.6]
	# North (-Z), East (+X), West (-X): 3 windows per story; South (+Z): 2 flanking windows.
	for fi: int in floor_ys.size():
		var y: float = floor_ys[fi]
		var sm: Material = sill_mats[fi % sill_mats.size()]
		for ox: float in [-5.6, 0.0, 5.6]:
			_window(root, Vector3(ox, y, -HW - 0.05), 180.0, frame_mesh, pane_mesh, sill_mesh, bar_v, bar_h, m, sm)
			_window(root, Vector3(HW + 0.05, y, ox), 90.0, frame_mesh, pane_mesh, sill_mesh, bar_v, bar_h, m, sm)
			_window(root, Vector3(-HW - 0.05, y, ox), 270.0, frame_mesh, pane_mesh, sill_mesh, bar_v, bar_h, m, sm)
		for ox: float in [-6.8, 6.8]:
			_window(root, Vector3(ox, y, HW + 0.05), 0.0, frame_mesh, pane_mesh, sill_mesh, bar_v, bar_h, m, sm)


static func _window(parent: Node3D, pos: Vector3, yaw_deg: float, fm: Mesh, pm: Mesh, sm: Mesh,
		bv: Mesh, bh: Mesh, m: Dictionary, sill_mat: Material) -> void:
	var w := Node3D.new()
	w.position = pos
	w.rotation_degrees.y = yaw_deg
	parent.add_child(w)
	_mi(w, fm, m["cream"] as Material, Vector3.ZERO)
	_mi(w, pm, m["glass"] as Material, Vector3.ZERO)
	_mi(w, bv, m["cream"] as Material, Vector3.ZERO)
	_mi(w, bh, m["cream"] as Material, Vector3.ZERO)
	_mi(w, sm, sill_mat, Vector3(0.0, -1.85, 0.12))


static func _build_awnings_and_balconies(root: Node3D, m: Dictionary) -> void:
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(2.35, 0.42, 2.2)
	var shop_glass := BoxMesh.new()
	shop_glass.size = Vector3(14.0, 2.2, 0.24)
	var faces: Array = [
		[Vector3(0.0, 0.0, -HW), 180.0],
		[Vector3(HW, 0.0, 0.0), 90.0],
		[Vector3(-HW, 0.0, 0.0), 270.0],
	]
	for f: Variant in faces:
		var arr: Array = f as Array
		var holder := Node3D.new()
		holder.position = arr[0] as Vector3
		holder.rotation_degrees.y = float(arr[1])
		root.add_child(holder)
		_mi(holder, shop_glass, m["glass"] as Material, Vector3(0.0, 3.0, 0.08))
		for i: int in 7:
			var ax: float = -7.05 + float(i) * 2.35
			var mat: Material = m["coral"] as Material if i % 2 == 0 else m["white"] as Material
			var aw: MeshInstance3D = _mi(holder, stripe_mesh, mat, Vector3(ax, 4.75, 1.05))
			aw.rotation_degrees.x = 18.0
		for by: float in [12.6, 25.4]:
			_box(holder, Vector3(0.0, by + 0.18, 0.85), Vector3(4.8, 0.34, 1.5), m["cream"] as Material)
			_box(holder, Vector3(0.0, by + 1.05, 1.52), Vector3(4.8, 0.18, 0.16), m["white"] as Material)
			_box(holder, Vector3(-2.3, by + 0.65, 1.52), Vector3(0.16, 0.85, 0.16), m["white"] as Material)
			_box(holder, Vector3(2.3, by + 0.65, 1.52), Vector3(0.16, 0.85, 0.16), m["white"] as Material)
			_box(holder, Vector3(0.0, by + 0.65, 1.35), Vector3(3.8, 0.42, 0.42), m["green"] as Material)
			_box(holder, Vector3(0.0, by + 0.92, 1.35), Vector3(3.4, 0.24, 0.32), m["coral"] as Material)


static func _build_south_dock_facade(root: Node3D, m: Dictionary) -> void:
	# Center vertical height gauge behind the balloon lift (x = 0, z = +HW).
	_box(root, Vector3(0.0, 18.6, HW + 0.08), Vector3(2.8, 25.4, 0.14), m["dark"] as Material)
	for y: float in [6.2, 12.6, 19.0, 25.4, 31.2]:
		_box(root, Vector3(0.0, y, HW + 0.18), Vector3(2.2, 0.36, 0.16), m["glow"] as Material)
	# Welcome sign above the ground dock (clear of the car & balloon envelope).
	_box(root, Vector3(0.0, 5.2, HW + 0.16), Vector3(11.6, 1.5, 0.26), m["dark"] as Material)
	var lbl := Label3D.new()
	lbl.text = "BALON · SKY LIFT"
	lbl.font_size = 120
	lbl.pixel_size = 0.012
	lbl.modulate = Color(1.0, 0.92, 0.24)
	lbl.outline_size = 20
	lbl.outline_modulate = Color(0.06, 0.08, 0.12)
	lbl.position = Vector3(0.0, 5.2, HW + 0.34)
	root.add_child(lbl)


static func _build_roof_parapet(root: Node3D, m: Dictionary) -> void:
	# Decorative crenellations on North (-Z) and East (+X) roof edges; South (balloon) & West (drone jump) stay open.
	var merlon := BoxMesh.new()
	merlon.size = Vector3(2.2, 1.1, 0.65)
	var cols: Array[Material] = [m["coral"] as Material, m["sky"] as Material, m["gold"] as Material, m["green"] as Material]
	for i: int in 5:
		var o: float = -7.0 + float(i) * 3.5
		_mi(root, merlon, cols[i % cols.size()], Vector3(o, HEIGHT + 0.55, -HW + 0.35))
		var em: MeshInstance3D = _mi(root, merlon, cols[(i + 1) % cols.size()], Vector3(HW - 0.35, HEIGHT + 0.55, o))
		em.rotation_degrees.y = 90.0


static func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(parent, bm, mat, pos)


static func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
