## Rotating drive-on Ferris wheel for `arena:education_town` (T-055): twin golden rims (r = 17.5 m)
## turn gently while 6 level `AnimatableBody3D` car gondolas (`sync_to_physics = true`) sweep flush
## with the ground at the bottom (`y ≈ 0.15 m`) and lift cars up to `35 m` above the park.
## Sets `surface_velocity` on every gondola each physics tick so 4-raycast suspension rides cleanly.
## Public: `OMEGA_RAD_S`, `GONDOLA_COUNT`, `gondolas`.
class_name FerrisWheel
extends Node3D

const LAYER_WORLD: int = 1
const LAYER_HAZARDS: int = 64
const MASK_VEHICLES: int = 2
const HUB_Y: float = 20.5
const RADIUS: float = 17.5
const HANG_Y: float = 2.85
const RIM_Z: float = 3.55
const LEG_Z: float = 4.65
const GONDOLA_COUNT: int = 6
const OMEGA_RAD_S: float = 0.13

var gondolas: Array[AnimatableBody3D] = []

var _wheel: Node3D = null
var _angle: float = 0.0
var _prev_global: Array[Vector3] = []
var _vels: Array[Vector3] = []
var _riders: Array = []
var _providers: Array[Callable] = []


func setup(pal: Array[Material], white: Material) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.22, 0.24, 0.28)
	dark.roughness = 0.55
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.90, 0.35)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.72, 0.16)
	glow.emission_energy_multiplier = 2.0
	_build_frame(white, pal[1])
	_build_wheel(pal[1], white, glow)
	_build_gondolas(pal, white, dark, glow)
	_build_boarding_ramps(pal[1])


func _ready() -> void:
	_update_pose(0.0, true)


func _physics_process(delta: float) -> void:
	if _wheel == null:
		return
	_angle = wrapf(_angle + OMEGA_RAD_S * delta, 0.0, TAU)
	_update_pose(delta, false)


func _update_pose(delta: float, init: bool) -> void:
	if _wheel != null:
		_wheel.rotation.z = _angle
	for i: int in gondolas.size():
		var g: AnimatableBody3D = gondolas[i]
		var a: float = _angle + TAU * float(i) / float(GONDOLA_COUNT)
		var local_p := Vector3(cos(a) * RADIUS, HUB_Y + sin(a) * RADIUS - HANG_Y, 0.0)
		g.position = local_p
		var world_p: Vector3 = to_global(local_p)
		var vel: Vector3 = Vector3.ZERO if (init or delta <= 0.0001) else (world_p - _prev_global[i]) / delta
		_vels[i] = vel
		g.set_meta(&"surface_velocity", vel)
		_prev_global[i] = world_p


func _build_frame(white: Material, gold: Material) -> void:
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(1.0, 23.0, 1.0)
	var leg_shape := BoxShape3D.new()
	leg_shape.size = Vector3(1.0, 23.0, 1.0)
	var frame := StaticBody3D.new()
	frame.name = "SupportFrame"
	frame.collision_layer = LAYER_WORLD
	frame.collision_mask = 0
	add_child(frame)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-LEG_Z, LEG_Z]:
			var pos := Vector3(sx * 4.4, 10.6, sz)
			var tilt_z: float = deg_to_rad(22.0 * sx)
			var mi: MeshInstance3D = _mi(frame, leg_mesh, white, pos)
			mi.rotation.z = tilt_z
			var col := CollisionShape3D.new()
			col.shape = leg_shape
			col.position = pos
			col.rotation.z = tilt_z
			frame.add_child(col)
	var axle := CylinderMesh.new()
	axle.top_radius = 0.75
	axle.bottom_radius = 0.75
	axle.height = LEG_Z * 2.0 + 1.2
	var ax_mi: MeshInstance3D = _mi(frame, axle, gold, Vector3(0.0, HUB_Y, 0.0))
	ax_mi.rotation_degrees.x = 90.0


func _build_wheel(gold: Material, white: Material, glow: Material) -> void:
	_wheel = Node3D.new()
	_wheel.name = "Wheel"
	_wheel.position = Vector3(0.0, HUB_Y, 0.0)
	add_child(_wheel)
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS - 0.45
	ring.outer_radius = RADIUS + 0.45
	ring.rings = 32
	ring.ring_segments = 8
	var spoke := BoxMesh.new()
	spoke.size = Vector3(0.36, RADIUS * 2.0, 0.36)
	var bulb := SphereMesh.new()
	bulb.radius = 0.42
	bulb.height = 0.84
	bulb.radial_segments = 8
	bulb.rings = 6
	for sz: float in [-RIM_Z, RIM_Z]:
		var rim: MeshInstance3D = _mi(_wheel, ring, gold, Vector3(0.0, 0.0, sz))
		rim.rotation_degrees.x = 90.0
		for k: int in 6:
			var sp: MeshInstance3D = _mi(_wheel, spoke, white, Vector3(0.0, 0.0, sz))
			sp.rotation_degrees.z = float(k) * 30.0
	for k: int in 12:
		var ang: float = TAU * float(k) / 12.0
		_mi(_wheel, bulb, glow, Vector3(cos(ang) * RADIUS, sin(ang) * RADIUS, -RIM_Z - 0.5))


func _build_gondolas(pal: Array[Material], white: Material, dark: Material, glow: Material) -> void:
	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(5.6, 0.34, 6.6)
	var deck_shape := BoxShape3D.new()
	deck_shape.size = Vector3(5.6, 0.34, 6.6)
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(0.32, 0.56, 6.6)
	var curb_shape := BoxShape3D.new()
	curb_shape.size = Vector3(0.32, 0.56, 6.6)
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.18, HANG_Y, 0.18)
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(5.8, 0.32, 6.8)
	var bar_mesh := CylinderMesh.new()
	bar_mesh.top_radius = 0.14
	bar_mesh.bottom_radius = 0.14
	bar_mesh.height = RIM_Z * 2.0
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.2
	lamp_mesh.height = 0.4
	for i: int in GONDOLA_COUNT:
		var g := AnimatableBody3D.new()
		g.name = "Gondola%d" % i
		g.collision_layer = LAYER_WORLD
		g.collision_mask = 0
		g.sync_to_physics = true
		add_child(g)
		var col := CollisionShape3D.new()
		col.shape = deck_shape
		col.position = Vector3(0.0, -0.17, 0.0)
		g.add_child(col)
		_mi(g, deck_mesh, dark, Vector3(0.0, -0.17, 0.0))
		var accent: Material = pal[i % pal.size()]
		for sx: float in [-2.68, 2.68]:
			_mi(g, curb_mesh, accent, Vector3(sx, 0.28, 0.0))
			var ccol := CollisionShape3D.new()
			ccol.shape = curb_shape
			ccol.position = Vector3(sx, 0.28, 0.0)
			g.add_child(ccol)
			for sz: float in [-3.1, 3.1]:
				_mi(g, post_mesh, white, Vector3(sx, HANG_Y * 0.5, sz))
				_mi(g, lamp_mesh, glow, Vector3(sx, HANG_Y - 0.15, sz))
		_mi(g, roof_mesh, accent, Vector3(0.0, HANG_Y + 0.16, 0.0))
		var bar: MeshInstance3D = _mi(g, bar_mesh, white, Vector3(0.0, HANG_Y + 0.16, 0.0))
		bar.rotation_degrees.x = 90.0
		_attach_carry_zone(g, i)
		gondolas.append(g)
		_prev_global.append(Vector3.ZERO)
		_vels.append(Vector3.ZERO)


func _attach_carry_zone(g: AnimatableBody3D, idx: int) -> void:
	var area := Area3D.new()
	area.name = "CarryZone"
	area.collision_layer = LAYER_HAZARDS
	area.collision_mask = MASK_VEHICLES
	area.monitoring = true
	area.monitorable = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.2, 2.4, 6.4)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, 1.2, 0.0)
	area.add_child(col)
	g.add_child(area)
	var provider: Callable = func() -> Vector3:
		var v: Vector3 = _vels[idx]
		return Vector3(v.x, 0.0, v.z)
	_providers.append(provider)
	var list: Array[ChassisPhysics] = []
	_riders.append(list)
	area.body_entered.connect(func(body: Node3D) -> void:
		var car: ChassisPhysics = body as ChassisPhysics
		if car != null and not list.has(car):
			list.append(car)
			car.set_belt(provider, true)
			car.set_meta(&"camera_orbit_allowed", true))
	area.body_exited.connect(func(body: Node3D) -> void:
		var car: ChassisPhysics = body as ChassisPhysics
		if car != null and list.has(car):
			list.erase(car)
			car.set_belt(provider, false)
			car.set_meta(&"camera_orbit_allowed", false))


func _exit_tree() -> void:
	for i: int in _riders.size():
		var list: Array[ChassisPhysics] = _riders[i] as Array[ChassisPhysics]
		for car: ChassisPhysics in list:
			if is_instance_valid(car):
				car.set_belt(_providers[i], false)
				car.set_meta(&"camera_orbit_allowed", false)
		list.clear()


func _build_boarding_ramps(gold: Material) -> void:
	# Gentle low entry guide strips on the ground framing the boarding bay.
	var strip := BoxMesh.new()
	strip.size = Vector3(0.35, 0.08, 7.6)
	for sx: float in [-3.1, 3.1]:
		_mi(self, strip, gold, Vector3(sx, 0.04, 0.0))


static func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m
