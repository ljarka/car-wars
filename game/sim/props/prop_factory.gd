## Builds the arena prop for one `ArenaBuilder.prop_specs` entry (`CombatRig`): guardrail, lamp
## post, gas station, hay bale, or a barrel / gas pump (`DestructibleProp`). Added under `parent`.
## Public (static): `make(parent, spec, id, hidden_pad, cars, hulls, explosions, authority)`,
## `blast_cars(origin, cars, hulls, radius, max_dmg, max_impulse, source)`,
## `neighbour_blast_damage(prop_destroyed_data, at, extra_radius_m)`.
class_name PropFactory
extends RefCounted


static func make(parent: Node, spec: Dictionary, id: int, hidden_pad: PickupPad, cars: Array[ChassisPhysics],
		hulls: Array[DamageHull], explosions: ExplosionPool, authority: Node) -> Node:
	var kind: String = str(spec["kind"])
	var pos: Vector3 = spec["pos"] as Vector3
	var yaw: float = float(spec.get("yaw_deg", 0.0))
	match kind:
		"guardrail":
			var g := BreakableGuardrail.new()
			parent.add_child(g)
			g.setup(id, pos, yaw, float(spec.get("length_m", 4.0)), cars, authority)
			return g
		"gas_station":
			var st := DestructibleStation.new()
			parent.add_child(st)
			st.setup(id, pos, yaw, cars, hulls, explosions, authority)
			return st
		"lamp_post":
			var lamp := KnockableLamp.new()
			parent.add_child(lamp)
			lamp.setup(id, pos, yaw, authority)
			return lamp
		"hay_bale":
			var h := SmashableHayBale.new()
			parent.add_child(h)
			h.setup(id, pos, yaw, authority)
			return h
	var p := DestructibleProp.new()
	parent.add_child(p)
	p.setup(kind, id, pos, cars, hulls, explosions, authority, hidden_pad)
	return p


## Damages (falloff `weapons.prop_min_falloff`) and throws every live car within `radius` of `origin`.
static func blast_cars(origin: Vector3, cars: Array[ChassisPhysics], hulls: Array[DamageHull], radius: float,
		max_dmg: int, max_impulse: float, source: String) -> void:
	var min_falloff: float = Tuning.get_float("weapons.prop_min_falloff")
	for i: int in cars.size():
		var c: ChassisPhysics = cars[i]
		if c == null or not is_instance_valid(c):
			continue
		var diff: Vector3 = c.global_position - origin
		if diff.length() > radius:
			continue
		var falloff: float = DestructibleProp.blast_falloff(diff.length(), radius, min_falloff)
		if i < hulls.size() and hulls[i] != null and hulls[i].is_alive():
			hulls[i].apply_damage(int(round(float(max_dmg) * falloff)), source, origin)
		c.apply_external_impulse(DestructibleProp.blast_velocity(diff, max_impulse * falloff) * c.mass)


## Damage a big prop at `at` takes from a barrel / gas pump `prop_destroyed` event (0 = other kind or
## out of range); `extra_radius_m` stretches the blast to reach the prop's edge, not its origin.
static func neighbour_blast_damage(data: Dictionary, at: Vector3, extra_radius_m: float) -> int:
	var pkind: String = str(data.get("kind", ""))
	if pkind != "fuel_barrel" and pkind != "gas_pump":
		return 0
	var key: String = "weapons.%s_" % ("pump" if pkind == "gas_pump" else "barrel")
	var dist: float = (data.get("pos", Vector3.INF) as Vector3).distance_to(at)
	var radius: float = Tuning.get_float(key + "radius_m") + extra_radius_m
	if dist > radius:
		return 0
	return int(round(Tuning.get_int(key + "damage") * DestructibleProp.blast_falloff(dist, radius,
		Tuning.get_float("weapons.prop_min_falloff"))))
