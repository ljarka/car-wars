## Builds the 6 themed zone landmarks, water surfaces, giant numbered skittles, coin tokens, and
## bold `Label3D` signs for `arena:education_town` (T-055). Shares materials and disables shadows
## on flat surfaces/signs to keep mobile GPU draw calls low.
## Public (static): `build(parent, zones) -> Node3D`.
class_name EducationTownZones
extends RefCounted

const WATER_MAT_PATH: String = "res://assets/look/water_surface.tres"
const PIN_SCENE_PATH: String = "res://assets/bowling_pack/bowling_pin.glb"
const PIN_TEX_DIR: String = "res://assets/bowling_pack"
const LAYER_WORLD: int = 1
const LAYER_VEHICLES: int = 2
const LAYER_PROPS: int = 4


static func build(parent: Node3D, zones: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Zones"
	parent.add_child(root)
	var mats: Dictionary = _shared_materials()
	_build_islands(root, zones.get("islands", {}) as Dictionary, mats)
	_build_rooftops(root, zones.get("rooftops", {}) as Dictionary, mats)
	_build_skittles(root, zones.get("skittles", {}) as Dictionary, mats)
	_build_drawbridge(root, zones.get("drawbridge", {}) as Dictionary, mats)
	_build_coin_street(root, zones.get("coin_street", {}) as Dictionary, mats)
	_build_paint_workshop(root, zones.get("paint_workshop", {}) as Dictionary, mats)
	EducationTownFunfair.build(root, mats)
	return root


static func _shared_materials() -> Dictionary:
	var water: Material = load(WATER_MAT_PATH) as Material
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.80, 0.14)
	gold.metallic = 0.65
	gold.roughness = 0.28
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.96, 0.98)
	white.roughness = 0.45
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.88, 0.18, 0.16)
	red.roughness = 0.45
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.16, 0.48, 0.92)
	blue.roughness = 0.45
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.18, 0.72, 0.30)
	green.roughness = 0.45
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.14, 0.17, 0.22)
	dark.roughness = 0.6
	return {"water": water, "gold": gold, "white": white, "red": red, "blue": blue, "green": green, "dark": dark}


static func _build_islands(root: Node3D, cfg: Dictionary, mats: Dictionary) -> void:
	if cfg.is_empty():
		return
	var holder := _group(root, "NumberIslands")
	var lp: Vector3 = LayoutSchema.vec3(cfg.get("lake_pos", [-78.0, 0.08, -78.0]))
	var ls: Array = cfg.get("lake_size", [78.0, 78.0]) as Array
	_water_plane(holder, "Lake", lp, Vector2(float(ls[0]), float(ls[1])), mats["water"] as Material)
	for item: Variant in cfg.get("items", []):
		var d: Dictionary = item as Dictionary
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var txt: String = str(d["label"])
		_box_mesh(holder, pos + Vector3(0.0, 2.2, 0.0), Vector3(0.45, 4.4, 0.45), mats["dark"] as Material, false)
		_box_mesh(holder, pos + Vector3(0.0, 4.8, 0.0), Vector3(5.2, 3.6, 0.45), mats["white"] as Material, false)
		_label(holder, txt, pos + Vector3(0.0, 4.8, 0.30), 260, Color(0.10, 0.22, 0.48), 0.0)
		_label(holder, txt, pos + Vector3(0.0, 4.8, -0.30), 260, Color(0.10, 0.22, 0.48), 180.0)


static func _build_rooftops(root: Node3D, cfg: Dictionary, mats: Dictionary) -> void:
	if cfg.is_empty():
		return
	var holder := _group(root, "NumberedRooftops")
	var trims: Array[Material] = [
		mats["green"] as Material, mats["blue"] as Material,
		mats["red"] as Material, mats["gold"] as Material,
	]
	var i: int = 0
	for item: Variant in cfg.get("items", []):
		var d: Dictionary = item as Dictionary
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var txt: String = str(d["label"])
		var mat: Material = trims[i % trims.size()]
		var trim_w: float = float(d.get("size", 20.0)) + 0.6
		_box_mesh(holder, pos + Vector3(0.0, -0.44, 0.0), Vector3(trim_w, 0.72, trim_w), mat, false)
		var flat: Label3D = _label(holder, txt, pos + Vector3(0.0, 0.14, 0.0), 420, Color(0.98, 0.96, 0.88), 0.0)
		flat.rotation_degrees.x = -90.0
		_label(holder, txt, pos + Vector3(0.0, 3.6, 0.0), 320, Color(1.0, 0.92, 0.25), 0.0, true)
		i += 1


static func _build_skittles(root: Node3D, cfg: Dictionary, mats: Dictionary) -> void:
	if cfg.is_empty():
		return
	var holder := _group(root, "NumberSkittles")
	var arch: Vector3 = LayoutSchema.vec3(cfg.get("arch_pos", [-80.0, 0.0, 62.0]))
	_arch(holder, arch, 22.0, 6.2, 0.0, "KRĘGLE · SKITTLES", mats)
	var pin_scene: PackedScene = load(PIN_SCENE_PATH) as PackedScene
	var pin_idx: int = 0
	for item: Variant in cfg.get("items", []):
		var d: Dictionary = item as Dictionary
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var txt: String = str(d["label"])
		var body := BowlingPin.new()
		body.name = "Skittle_%s" % txt
		body.setup(pin_idx, pos + Vector3(0.0, 2.1, 0.0))
		pin_idx += 1
		body.mass = 18.0
		body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = Vector3(0.0, -0.55, 0.0)
		body.collision_layer = LAYER_PROPS
		body.collision_mask = LAYER_WORLD | LAYER_VEHICLES | LAYER_PROPS
		var col := CollisionShape3D.new()
		var cyl_shape := CylinderShape3D.new()
		cyl_shape.radius = 0.64
		cyl_shape.height = 4.2
		col.shape = cyl_shape
		body.add_child(col)
		if pin_scene != null:
			var pin_root: Node3D = pin_scene.instantiate() as Node3D
			var mat := StandardMaterial3D.new()
			var tex_path: String = "%s/pin_%s.png" % [PIN_TEX_DIR, txt]
			var tex: Texture2D = load(tex_path) as Texture2D
			if tex == null:
				tex = load("%s/pin_blank.png" % PIN_TEX_DIR) as Texture2D
			mat.albedo_texture = tex
			mat.roughness = 0.26
			mat.metallic = 0.04
			_apply_material_recursive(pin_root, mat)
			body.add_child(pin_root)
		holder.add_child(body)


static func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for child: Node in node.get_children():
		_apply_material_recursive(child, mat)


static func _build_drawbridge(root: Node3D, cfg: Dictionary, mats: Dictionary) -> void:
	if cfg.is_empty():
		return
	var holder := _group(root, "AnswerDrawbridge")
	var cp: Vector3 = LayoutSchema.vec3(cfg.get("canal_pos", [0.0, 0.06, -68.0]))
	var cs: Array = cfg.get("canal_size", [58.0, 14.0]) as Array
	_water_plane(holder, "Canal", cp, Vector2(float(cs[0]), float(cs[1])), mats["water"] as Material)
	if cfg.has("board_pos"):
		var bp: Vector3 = LayoutSchema.vec3(cfg["board_pos"])
		_label(holder, "BRAMA · MATH GATE", bp, 160, Color(1.0, 1.0, 1.0), 0.0)
		_label(holder, "BRAMA · MATH GATE", bp + Vector3(0.0, 0.0, -2.6), 160, Color(1.0, 1.0, 1.0), 180.0)
	for lane: Variant in cfg.get("lanes", []):
		var d: Dictionary = lane as Dictionary
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var txt: String = str(d["label"])
		_box_mesh(holder, pos + Vector3(0.0, 0.0, -0.18), Vector3(3.4, 2.2, 0.3), mats["dark"] as Material, false)
		_label(holder, txt, pos + Vector3(0.0, 0.0, 0.05), 220, Color(1.0, 0.90, 0.22), 0.0)


static func _build_coin_street(root: Node3D, cfg: Dictionary, mats: Dictionary) -> void:
	if cfg.is_empty():
		return
	var holder := _group(root, "CoinStreet")
	var arch: Vector3 = LayoutSchema.vec3(cfg.get("arch_pos", [44.0, 0.0, 80.0]))
	_arch(holder, arch, 22.0, 6.2, 90.0, "ULICA MONET · COIN STREET", mats)
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 1.35
	coin_mesh.bottom_radius = 1.35
	coin_mesh.height = 0.28
	coin_mesh.radial_segments = 16
	var coin_idx: int = 0
	for item: Variant in cfg.get("coins", []):
		var d: Dictionary = item as Dictionary
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var txt: String = "%d zł" % int(d["value"])
		var coin := Node3D.new()
		coin.position = pos
		coin.set_meta(&"coin_index", coin_idx)
		coin.add_to_group(&"education_coins")
		coin_idx += 1
		var disc := MeshInstance3D.new()
		disc.mesh = coin_mesh
		disc.material_override = mats["gold"] as Material
		disc.rotation_degrees.z = 90.0
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		coin.add_child(disc)
		_label(coin, txt, Vector3(-0.18, 0.0, 0.0), 110, Color(0.24, 0.14, 0.02), 270.0)
		_label(coin, txt, Vector3(0.18, 0.0, 0.0), 110, Color(0.24, 0.14, 0.02), 90.0)
		holder.add_child(coin)


static func _build_paint_workshop(root: Node3D, cfg: Dictionary, mats: Dictionary) -> void:
	if cfg.is_empty():
		return
	var holder := _group(root, "PaintWorkshop")
	var sp: Vector3 = LayoutSchema.vec3(cfg.get("sign_pos", [0.0, 5.2, 81.7]))
	_box_mesh(holder, sp + Vector3(0.0, 0.0, 0.12), Vector3(16.0, 2.0, 0.22), mats["dark"] as Material, false)
	_label(holder, "LAKIERNIA · PAINT SHOP", sp, 130, Color(1.0, 0.92, 0.22), 180.0)
	var pp: Vector3 = LayoutSchema.vec3(cfg.get("price_pos", [-6.7, 2.3, 81.7]))
	_box_mesh(holder, pp + Vector3(0.0, 0.0, 0.12), Vector3(4.9, 2.6, 0.2), mats["dark"] as Material, false)
	var price_lbl: Label3D = _label(holder, "5 zł · 8 zł · 12 zł", pp + Vector3(0.0, 0.50, -0.02), 54, Color(1.0, 1.0, 1.0), 180.0)
	price_lbl.add_to_group(&"paint_shop_price_label")
	var swatches: Array[Material] = [
		mats["red"] as Material, mats["blue"] as Material,
		mats["green"] as Material, mats["gold"] as Material,
	]
	for i: int in swatches.size():
		_box_mesh(holder, pp + Vector3(-1.35 + float(i) * 0.9, -0.45, -0.02),
			Vector3(0.68, 0.68, 0.12), swatches[i], false)


static func _arch(parent: Node3D, pos: Vector3, span: float, height: float, yaw_deg: float, title: String, mats: Dictionary) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	_box_mesh(n, Vector3(-span * 0.5, height * 0.5, 0.0), Vector3(0.8, height, 0.8), mats["dark"] as Material, false)
	_box_mesh(n, Vector3(span * 0.5, height * 0.5, 0.0), Vector3(0.8, height, 0.8), mats["dark"] as Material, false)
	_box_mesh(n, Vector3(0.0, height + 0.6, 0.0), Vector3(span + 1.2, 1.6, 0.9), mats["blue"] as Material, false)
	_label(n, title, Vector3(0.0, height + 0.6, -0.52), 130, Color(1.0, 0.96, 0.85), 180.0)
	_label(n, title, Vector3(0.0, height + 0.6, 0.52), 130, Color(1.0, 0.96, 0.85), 0.0)
	parent.add_child(n)


static func _water_plane(parent: Node3D, node_name: String, pos: Vector3, size: Vector2, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var plane := PlaneMesh.new()
	plane.size = size
	mi.mesh = plane
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var zone := WaterZone.new()
	zone.name = "%sWaterZone" % node_name
	zone.position = pos + Vector3(0.0, 0.45, 0.0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 1.2, size.y)
	col.shape = box
	zone.add_child(col)
	parent.add_child(zone)


static func _box_mesh(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, shadow: bool) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _label(parent: Node3D, text: String, pos: Vector3, font_size: int, color: Color, yaw_deg: float, billboard: bool = false) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = font_size
	lbl.pixel_size = 0.012
	lbl.modulate = color
	lbl.outline_size = 24
	lbl.outline_modulate = Color(0.06, 0.08, 0.12)
	lbl.position = pos
	lbl.rotation_degrees.y = yaw_deg
	if billboard:
		lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	parent.add_child(lbl)
	return lbl


static func _group(parent: Node3D, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	parent.add_child(n)
	return n
