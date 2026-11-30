## Canonical identity of the prototype car (docs/debug-protocol.md §2): `REF_ID = "veh:prototype"`,
## stats under `vehicles.prototype.*` (tuning). Read by the sandbox / DBG report.
class_name PrototypeCarInfo
extends RefCounted

const REF_ID: String = "veh:prototype"
const SCENE: String = "res://vehicles/prototype/prototype_car.tscn"
const TUNING_PREFIX: String = "vehicles.prototype."
