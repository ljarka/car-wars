## Shared arena builder (T-015, ADR 0008 item 2): places an arena from its validated `layout.json`
## (`LayoutSchema`) — ground, terrain primitives (box / ramp wedge / cylinder, primitive collision on
## `world`, shared `world_surface` materials), prefab scenes, and visual-only scenery — and reads
## the gameplay data the arena hands to `CombatRig` / bots. Same layout on Host and Guest = same
## static world (nothing to replicate).
## Public (static): `LAYER_WORLD`, `build(parent, layout) -> Node3D`, `spawn_points(layout)`,
## `pad_specs(layout)`, `prop_specs(layout)`, `waypoints(layout) -> WaypointPath`,
## `debug_draw(parent, path) -> Node3D` (graph lines + node ids, for captures).
class_name ArenaBuilder
extends RefCounted

const LAYER_WORLD: int = 1
const PLAYABLE_COLLIDER_BOUND_M: float = 84.0
## Primitive colliders (local-space before `node.scale`) for solid playable-area scenery.
const SCENERY_COLLIDERS: Dictionary = {
	"farm_kit/silo.glb": ["cyl", 2.4, 14.0, Vector3(0.0, 7.0, 0.0)],
	"farm_kit/windmill.glb": ["cyl", 1.35, 12.5, Vector3(0.0, 6.25, 0.0)],
	"farm_kit/hay_bale.glb": ["box", Vector3(1.24, 1.5, 1.5), Vector3(0.0, 0.75, 0.0)],
	"foliage/oak_tree.glb": ["cyl", 0.65, 5.5, Vector3(0.0, 2.75, 0.0)],
	"foliage/pine_tree.glb": ["cyl", 0.55, 6.0, Vector3(0.0, 3.0, 0.0)],
	"foliage/joshua_tree.glb": ["cyl", 0.5, 5.0, Vector3(0.0, 2.5, 0.0)],
	"arena_kit/saguaro_a.glb": ["cyl", 0.38, 5.5, Vector3(0.0, 2.75, 0.0)],
	"arena_kit/saguaro_b.glb": ["cyl", 0.38, 6.0, Vector3(0.0, 3.0, 0.0)],
	"arena_kit/saguaro_c.glb": ["cyl", 0.38, 5.0, Vector3(0.0, 2.5, 0.0)],
	"arena_kit/billboard.glb": ["box", Vector3(9.2, 8.0, 1.4), Vector3(0.0, 4.0, 0.3)],
	"kenney_racing-kit/billboard.glb": ["box", Vector3(1.0, 1.0, 0.45), Vector3(0.44, 0.5, -0.2)],
	"kenney_racing-kit/lightPostLarge.glb": ["cyl", 0.12, 0.8, Vector3(0.0, 0.4, 0.03)],
	"kenney_racing-kit/lightPostModern.glb": ["cyl", 0.08, 0.78, Vector3(0.0, 0.39, 0.05)],
	"kenney_racing-kit/radarEquipment.glb": ["box", Vector3(0.6, 0.55, 0.42), Vector3(0.45, 0.275, -0.41)],
	"kenney_city-kit-industrial/water-tower.glb": ["cyl", 0.85, 2.3, Vector3(0.0, 1.15, 0.0)],
}


static func build(parent: Node3D, layout: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Arena"
	parent.add_child(root)
	var ground: Dictionary = layout.get("ground", {"size_m": 400.0, "material": "ground"})
	var gs: float = float(ground.get("size_m", 400.0))
	_box(root, "Ground", Vector3(0.0, -0.5, 0.0), Vector3(gs, 1.0, gs), 0.0, str(ground.get("material", "ground")))
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	root.add_child(terrain)
	var i: int = 0
	for t: Variant in layout.get("terrain", []):
		var d: Dictionary = t
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var size: Vector3 = LayoutSchema.vec3(d["size"])
		var yaw: float = float(d.get("yaw_deg", 0.0))
		var mat: String = str(d["material"])
		var hidden: bool = bool(d.get("hidden", false))
		match str(d["type"]):
			"box":
				_box(terrain, "Box%d" % i, pos, size, yaw, mat, hidden)
			"cylinder":
				_cylinder(terrain, "Cylinder%d" % i, pos, size, mat, hidden)
			"ramp":
				_ramp(terrain, "Ramp%d" % i, pos, size, yaw, mat, hidden)
		i += 1
	_place(root, "Prefabs", layout.get("prefabs", []), true)
	_place(root, "Scenery", layout.get("scenery", []), false)
	return root


static func spawn_points(layout: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	for s: Variant in layout.get("spawns", []):
		var d: Dictionary = s
		var slot: int = int(d["slot"])
		if slot >= 0 and slot < out.size():
			out[slot] = Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.get("yaw_deg", 0.0)))),
					LayoutSchema.vec3(d["pos"]))
	return out


## `CombatRig` pad specs in `id` order (the pad index is the snapshot / event `pad_index`).
static func pad_specs(layout: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Variant in _by_id(layout.get("pads", [])):
		out.append({"kind": str(p["kind"]), "pos": LayoutSchema.vec3(p["pos"])})
	return out


## `CombatRig` prop specs in `id` order: `{id, kind, pos, yaw_deg, length_m, drop}`.
static func prop_specs(layout: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Variant in _by_id(layout.get("props", [])):
		out.append({"id": int(p["id"]), "kind": str(p["kind"]), "pos": LayoutSchema.vec3(p["pos"]),
			"yaw_deg": float(p.get("yaw_deg", 0.0)), "length_m": float(p.get("length_m", 4.0)),
			"drop": str(p.get("drop", ""))})
	return out


static func waypoints(layout: Dictionary) -> WaypointPath:
	return WaypointPath.from_layout(layout.get("waypoints", {}))


static func debug_draw(parent: Node3D, path: WaypointPath) -> Node3D:
	var root := Node3D.new()
	root.name = "WaypointDebug"
	parent.add_child(root)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var colors: Dictionary = {"drive": Color(0.3, 1.0, 0.4), "ramp": Color(1.0, 0.85, 0.2), "jump": Color(1.0, 0.3, 0.9)}
	for e: Dictionary in path.edges():
		im.surface_set_color(colors.get(str(e["type"]), Color.WHITE))
		im.surface_add_vertex((path.nodes[e["a"]] as Vector3) + Vector3.UP * 0.6)
		im.surface_set_color(Color.WHITE)
		im.surface_add_vertex((path.nodes[e["b"]] as Vector3) + Vector3.UP * 0.6)
	im.surface_end()
	var lines := MeshInstance3D.new()
	lines.mesh = im
	root.add_child(lines)
	for id: int in path.nodes:
		var label := Label3D.new()
		label.text = str(id)
		label.font_size = 96
		label.pixel_size = 0.03
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.modulate = Color(1.0, 1.0, 1.0)
		label.outline_size = 18
		label.position = (path.nodes[id] as Vector3) + Vector3.UP * 2.0
		root.add_child(label)
	return root


static func _by_id(items: Array) -> Array:
	var copy: Array = items.duplicate()
	copy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	return copy


static func _place(root: Node3D, group: String, items: Array, prefab: bool) -> void:
	var holder := Node3D.new()
	holder.name = group
	root.add_child(holder)
	for it: Variant in items:
		var d: Dictionary = it
		var path: String = LayoutSchema.PREFABS[str(d["scene"])] if prefab else str(d["scene"])
		var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		node.position = pos
		node.rotation_degrees.y = float(d.get("yaw_deg", 0.0))
		var sc: Variant = d.get("scale", 1.0)
		node.scale = LayoutSchema.vec3(sc) if sc is Array else Vector3.ONE * float(sc)
		holder.add_child(node)
		if not prefab:
			var default_shadow: bool = Vector2(pos.x, pos.z).length() <= 85.0 and not _is_light_scenery(path)
			if not bool(d.get("cast_shadow", default_shadow)):
				_disable_shadows(node)
			if absf(pos.x) <= PLAYABLE_COLLIDER_BOUND_M and absf(pos.z) <= PLAYABLE_COLLIDER_BOUND_M:
				_add_scenery_collider(holder, path, pos, node.rotation_degrees.y, node.scale)


static func _add_scenery_collider(holder: Node3D, path: String, pos: Vector3, yaw_deg: float, sc: Vector3) -> void:
	for token: String in SCENERY_COLLIDERS:
		if not path.ends_with(token):
			continue
		var spec: Array = SCENERY_COLLIDERS[token]
		var shape: Shape3D = null
		var offset: Vector3 = Vector3.ZERO
		if str(spec[0]) == "cyl":
			var cyl := CylinderShape3D.new()
			cyl.radius = float(spec[1]) * maxf(sc.x, sc.z)
			cyl.height = float(spec[2]) * sc.y
			shape = cyl
			offset = (spec[3] as Vector3) * sc
		else:
			var box := BoxShape3D.new()
			box.size = (spec[1] as Vector3) * sc
			shape = box
			offset = (spec[2] as Vector3) * sc
		var body := StaticBody3D.new()
		body.collision_layer = LAYER_WORLD
		body.collision_mask = 0
		body.position = pos
		body.rotation_degrees.y = yaw_deg
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = offset
		body.add_child(col)
		holder.add_child(body)
		return


static func _is_light_scenery(path: String) -> bool:
	for token: String in ["bush_", "desert_bush", "planter_bush", "ranch_fence", "hay_bale",
			"pole_line", "saguaro_", "solar-panel", "lightPost"]:
		if path.contains(token):
			return true
	return false


static func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_disable_shadows(child)


static func _body(parent: Node3D, node_name: String, shape: Shape3D, mesh: Mesh, mat: String, hidden: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	if not hidden:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = load(LayoutSchema.MATERIALS[mat]) as Material
		body.add_child(mi)
	parent.add_child(body)
	return body


static func _box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, yaw: float, mat: String, hidden: bool = false) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var mesh := BoxMesh.new()
	mesh.size = size
	var body: StaticBody3D = _body(parent, node_name, shape, mesh, mat, hidden)
	body.position = pos
	body.rotation_degrees.y = yaw


## `pos` = centre of the base, `size` = [diameter, height, diameter].
static func _cylinder(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: String, hidden: bool = false) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = size.x * 0.5
	shape.height = size.y
	var mesh := CylinderMesh.new()
	mesh.top_radius = size.x * 0.5
	mesh.bottom_radius = size.x * 0.5
	mesh.height = size.y
	var body: StaticBody3D = _body(parent, node_name, shape, mesh, mat, hidden)
	body.position = pos + Vector3.UP * size.y * 0.5


## Wedge: low edge centred at `pos`, rising `size.y` over `size.z` along local -Z, `size.x` wide.
static func _ramp(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, yaw: float, mat: String, hidden: bool = false) -> void:
	var w: float = size.x * 0.5
	var a := Vector3(-w, 0.0, 0.0)
	var b := Vector3(w, 0.0, 0.0)
	var c := Vector3(w, size.y, -size.z)
	var d := Vector3(-w, size.y, -size.z)
	var e := Vector3(-w, 0.0, -size.z)
	var f := Vector3(w, 0.0, -size.z)
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([a, b, c, d, e, f])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [a, d, c, a, c, b, f, c, d, f, d, e, b, c, f, e, d, a]:  # clockwise = front
		st.add_vertex(v)
	st.generate_normals()
	var body: StaticBody3D = _body(parent, node_name, shape, st.commit(), mat, hidden)
	body.position = pos
	body.rotation_degrees.y = yaw
