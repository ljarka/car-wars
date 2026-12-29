## Mario-style aquapark warp slide tube for `arena:education_town` (T-055): drive into either
## flanged pipe portal to swoosh along a giant translucent rainbow corkscrew slide high over the
## park and launch out the other end. Uses `ChassisPhysics.ControlMode.PUPPET` during transit
## (ADR 0002) and batches the whole tube + rainbow ribs into 2 draw calls.
## Public: `slide_speed_mps`, `exit_speed_mps`, `tube_radius_m`, `is_riding(car)`.
class_name WarpSlidePipe
extends Node3D

const LAYER_VEHICLES: int = 2
const TUBE_SEGMENTS: int = 12
const TUBE_STEPS: int = 72
const COOLDOWN_S: float = 2.4

@export var slide_speed_mps: float = 36.0
@export var exit_speed_mps: float = 22.0
@export var tube_radius_m: float = 3.1

var _curve: Curve3D = null
var _length: float = 1.0
var _riders: Array[Dictionary] = []
var _cooldowns: Dictionary = {}
var _slide_sfx: AudioStreamPlayer = null
var _portal_sfx: AudioStreamPlayer = null


func _ready() -> void:
	_build_curve()
	_build_tube_mesh()
	_build_rainbow_ribs()
	_build_portal(0.0, true, Color(0.14, 0.78, 0.28), "RURA · WARP")
	_build_portal(_length, false, Color(1.0, 0.72, 0.12), "RURA · WARP")
	_slide_sfx = AudioStreamPlayer.new()
	_slide_sfx.bus = AudioCatalog.SFX_BUS
	_slide_sfx.stream = AudioCatalog.load_stream(AudioCatalog.BOOST_IGNITE, true)
	_slide_sfx.volume_db = -3.0
	add_child(_slide_sfx)
	_portal_sfx = AudioStreamPlayer.new()
	_portal_sfx.bus = AudioCatalog.SFX_BUS
	_portal_sfx.volume_db = -2.0
	add_child(_portal_sfx)


func is_riding(car: ChassisPhysics) -> bool:
	for r: Dictionary in _riders:
		if r["car"] == car:
			return true
	return false


func _build_curve() -> void:
	_curve = Curve3D.new()
	_curve.bake_interval = 1.0
	var pts: Array[Vector3] = [
		Vector3(-28.0, 2.1, -18.0),
		Vector3(-34.0, 6.5, -28.0),
		Vector3(-18.0, 20.0, -38.0),
		Vector3(12.0, 25.0, -24.0),
		Vector3(26.0, 22.0, 4.0),
		Vector3(6.0, 17.0, 26.0),
		Vector3(-12.0, 13.0, 24.0),
		Vector3(6.0, 9.0, 44.0),
		Vector3(26.0, 4.2, 50.0),
		Vector3(38.0, 2.1, 50.0),
	]
	for i: int in pts.size():
		var prev: Vector3 = pts[maxi(0, i - 1)]
		var next: Vector3 = pts[mini(pts.size() - 1, i + 1)]
		var tan_v: Vector3 = (next - prev) * 0.24
		_curve.add_point(pts[i], -tan_v if i > 0 else Vector3.ZERO, tan_v if i < pts.size() - 1 else Vector3.ZERO)
	_length = maxf(_curve.get_baked_length(), 1.0)


func _frame_at(dist: float) -> Transform3D:
	var d0: float = clampf(dist, 0.0, _length)
	var p: Vector3 = _curve.sample_baked(d0)
	var p_next: Vector3 = _curve.sample_baked(minf(_length, d0 + 0.6))
	var p_prev: Vector3 = _curve.sample_baked(maxf(0.0, d0 - 0.6))
	var fwd: Vector3 = (p_next - p_prev).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var up: Vector3 = right.cross(fwd).normalized()
	return Transform3D(Basis(right, up, -fwd), p)


func _build_tube_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for s: int in TUBE_STEPS + 1:
		var xf: Transform3D = _frame_at(_length * float(s) / float(TUBE_STEPS))
		var ring := PackedVector3Array()
		for k: int in TUBE_SEGMENTS:
			var ang: float = TAU * float(k) / float(TUBE_SEGMENTS)
			var local_p := Vector3(cos(ang) * tube_radius_m, sin(ang) * tube_radius_m, 0.0)
			ring.append(xf * local_p)
		rings.append(ring)
	for s: int in TUBE_STEPS:
		var r0: PackedVector3Array = rings[s]
		var r1: PackedVector3Array = rings[s + 1]
		for k: int in TUBE_SEGMENTS:
			var kn: int = (k + 1) % TUBE_SEGMENTS
			st.add_vertex(r0[k])
			st.add_vertex(r1[k])
			st.add_vertex(r1[kn])
			st.add_vertex(r0[k])
			st.add_vertex(r1[kn])
			st.add_vertex(r0[kn])
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.82, 0.96, 0.48)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.15
	mat.metallic = 0.1
	var mi := MeshInstance3D.new()
	mi.name = "SlideTube"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_rainbow_ribs() -> void:
	var colors: Array[Color] = [
		Color(0.96, 0.24, 0.24), Color(1.0, 0.72, 0.12), Color(0.20, 0.82, 0.36),
		Color(0.18, 0.56, 0.98), Color(0.72, 0.30, 0.96), Color(0.98, 0.36, 0.66),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rib_count: int = int(_length / 7.5)
	for i: int in range(1, rib_count):
		var dist: float = float(i) * 7.5
		var col: Color = colors[i % colors.size()]
		var xf0: Transform3D = _frame_at(dist - 0.38)
		var xf1: Transform3D = _frame_at(dist + 0.38)
		var r: float = tube_radius_m + 0.26
		for k: int in TUBE_SEGMENTS:
			var a0: float = TAU * float(k) / float(TUBE_SEGMENTS)
			var a1: float = TAU * float((k + 1) % TUBE_SEGMENTS) / float(TUBE_SEGMENTS)
			var v00: Vector3 = xf0 * Vector3(cos(a0) * r, sin(a0) * r, 0.0)
			var v01: Vector3 = xf0 * Vector3(cos(a1) * r, sin(a1) * r, 0.0)
			var v10: Vector3 = xf1 * Vector3(cos(a0) * r, sin(a0) * r, 0.0)
			var v11: Vector3 = xf1 * Vector3(cos(a1) * r, sin(a1) * r, 0.0)
			for v: Vector3 in [v00, v10, v11, v00, v11, v01]:
				st.set_color(col)
				st.add_vertex(v)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.32
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "RainbowRibs"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_portal(dist: float, forward: bool, color: Color, title: String) -> void:
	var xf: Transform3D = _frame_at(dist)
	var holder := Node3D.new()
	holder.transform = xf
	add_child(holder)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = tube_radius_m - 0.15
	torus.outer_radius = tube_radius_m + 0.85
	torus.rings = 20
	torus.ring_segments = 10
	rim.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.25
	rim.material_override = mat
	rim.rotation_degrees.x = 90.0
	holder.add_child(rim)
	var lbl := Label3D.new()
	lbl.text = title
	lbl.font_size = 150
	lbl.pixel_size = 0.012
	lbl.modulate = Color(1.0, 0.96, 0.25)
	lbl.outline_size = 24
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.position = Vector3(0.0, tube_radius_m + 2.2, 0.0)
	holder.add_child(lbl)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = LAYER_VEHICLES
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = tube_radius_m * 0.92
	col.shape = sph
	area.add_child(col)
	area.body_entered.connect(func(body: Node) -> void: _on_portal_entered(body, forward))
	holder.add_child(area)


func _on_portal_entered(body: Node, forward: bool) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if car == null or is_riding(car):
		return
	var id: int = car.get_instance_id()
	if float(_cooldowns.get(id, 0.0)) > 0.0:
		return
	var prev_mode: ChassisPhysics.ControlMode = car.control_mode
	car.set_meta(&"in_warp_pipe", true)
	car.control_mode = ChassisPhysics.ControlMode.PUPPET
	HapticsDirector.play(&"landing_thud")
	_play_portal(AudioCatalog.WATER_SPLASH, 1.15)
	if _slide_sfx != null and not _slide_sfx.playing:
		_slide_sfx.pitch_scale = 1.3
		_slide_sfx.play()
	_riders.append({
		"car": car, "prev_mode": prev_mode,
		"dist": 0.0 if forward else _length, "dir": 1.0 if forward else -1.0,
	})


func _physics_process(delta: float) -> void:
	for id: int in _cooldowns.keys():
		var left: float = float(_cooldowns[id]) - delta
		if left <= 0.0:
			_cooldowns.erase(id)
		else:
			_cooldowns[id] = left
	var i: int = _riders.size() - 1
	while i >= 0:
		var r: Dictionary = _riders[i]
		var car: ChassisPhysics = r["car"] as ChassisPhysics
		if car == null or not is_instance_valid(car):
			_riders.remove_at(i)
			i -= 1
			continue
		var dir: float = float(r["dir"])
		var dist: float = float(r["dist"]) + dir * slide_speed_mps * delta
		if dist >= _length or dist <= 0.0:
			var end_d: float = _length if dir > 0.0 else 0.0
			var xf_end: Transform3D = _frame_at(end_d)
			var exit_fwd: Vector3 = (-xf_end.basis.z * dir).normalized()
			var exit_xf := Transform3D(Basis.looking_at(exit_fwd, Vector3.UP),
				xf_end.origin + exit_fwd * 4.5 + Vector3.UP * 0.4)
			car.global_transform = exit_xf
			car.set_meta(&"in_warp_pipe", false)
			car.control_mode = r["prev_mode"] as ChassisPhysics.ControlMode
			car.linear_velocity = exit_fwd * exit_speed_mps
			car.angular_velocity = Vector3.ZERO
			_cooldowns[car.get_instance_id()] = COOLDOWN_S
			HapticsDirector.play(&"landing_thud")
			_play_portal(AudioCatalog.COUNTDOWN_GO, 1.15)
			_riders.remove_at(i)
		else:
			r["dist"] = dist
			var xf: Transform3D = _frame_at(dist)
			var travel_fwd: Vector3 = (-xf.basis.z * dir).normalized()
			var car_basis: Basis = Basis.looking_at(travel_fwd, Vector3.UP)
			car.global_transform = Transform3D(car_basis, xf.origin + Vector3.DOWN * 0.8)
			if _slide_sfx != null:
				_slide_sfx.pitch_scale = 1.25 + clampf(xf.origin.y / 28.0, 0.0, 1.0) * 0.45
		i -= 1
	if _riders.is_empty() and _slide_sfx != null and _slide_sfx.playing:
		_slide_sfx.stop()


func _play_portal(path: String, pitch: float) -> void:
	if _portal_sfx == null:
		return
	_portal_sfx.stream = AudioCatalog.load_stream(path)
	_portal_sfx.pitch_scale = pitch
	_portal_sfx.play()
