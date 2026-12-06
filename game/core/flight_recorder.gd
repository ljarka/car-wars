## `FlightRecorder` (docs/debug-protocol.md §3, ADR 0007): pre-allocated ring of the last
## `CAPACITY` structured events (`[INP] [PHY] [WPN] [VFX] [NET] [ERR]`) and the Markdown
## diagnostic snippet of §4. Thread-safe (engine error hooks may log from other threads).
## Owned by the `FlightLog` autoload (`game/sim/flight_log.gd`), which feeds it.
## Public: `Category`, `CAPACITY`, `record(category, text, real_ms, tick)`, `record_sim_event()`,
## `count()`, `total_recorded()`, `entries(max_count)`, `clear()`, `format_line(entry)`,
## `format_markdown_report(category, snapshot)`, `category_from_tag(tag)`.
class_name FlightRecorder
extends RefCounted

enum Category { INP, PHY, WPN, VFX, NET, ERR }

const CAPACITY: int = 150
const REPORT_EVENTS: int = 20
const TAGS: PackedStringArray = ["INP", "PHY", "WPN", "VFX", "NET", "ERR"]
const MS_PER_S: int = 1000
const S_PER_MIN: int = 60
const HASH_PREFIX: int = 4
const UNKNOWN: String = "?"

var _ms: PackedInt64Array = PackedInt64Array()
var _ticks: PackedInt64Array = PackedInt64Array()
var _cats: PackedByteArray = PackedByteArray()
var _texts: PackedStringArray = PackedStringArray()
var _next: int = 0
var _count: int = 0
var _total: int = 0
var _mutex: Mutex = Mutex.new()


func _init() -> void:
	_ms.resize(CAPACITY)
	_ticks.resize(CAPACITY)
	_cats.resize(CAPACITY)
	_texts.resize(CAPACITY)


func record(category: Category, text: String, real_ms: int, tick: int) -> void:
	_mutex.lock()
	_ms[_next] = real_ms
	_ticks[_next] = tick
	_cats[_next] = category
	_texts[_next] = text
	_next = (_next + 1) % CAPACITY
	_count = mini(_count + 1, CAPACITY)
	_total += 1
	_mutex.unlock()


## Records a sim event as `kind key=value ...` (keys sorted) under the schema's category.
func record_sim_event(kind: StringName, data: Dictionary, real_ms: int, tick: int) -> void:
	var tag: String = SimEventSchema.CATEGORY.get(kind, "PHY")
	var parts: PackedStringArray = PackedStringArray([String(kind)])
	var keys: Array = data.keys()
	keys.sort()
	for key: Variant in keys:
		parts.append("%s=%s" % [str(key), _fmt(data[key])])
	record(category_from_tag(tag), " ".join(parts), real_ms, tick)


func count() -> int:
	_mutex.lock()
	var n: int = _count
	_mutex.unlock()
	return n


## Events recorded since creation (keeps counting after the ring wraps).
func total_recorded() -> int:
	_mutex.lock()
	var n: int = _total
	_mutex.unlock()
	return n


## The newest `max_count` entries, oldest first: `{real_ms, tick, category, tag, text}`.
func entries(max_count: int = CAPACITY) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_mutex.lock()
	var n: int = mini(max_count, _count)
	for i: int in n:
		var idx: int = (_next - n + i + CAPACITY) % CAPACITY
		out.append({"real_ms": _ms[idx], "tick": _ticks[idx], "category": _cats[idx],
			"tag": TAGS[_cats[idx]], "text": _texts[idx]})
	_mutex.unlock()
	return out


func clear() -> void:
	_mutex.lock()
	_next = 0
	_count = 0
	_mutex.unlock()


## `[mm:ss.mmm] [TAG] text`.
func format_line(entry: Dictionary) -> String:
	var ms: int = entry["real_ms"]
	var minutes: int = ms / (MS_PER_S * S_PER_MIN)
	var seconds: int = (ms / MS_PER_S) % S_PER_MIN
	return "[%02d:%02d.%03d] [%s] %s" % [minutes, seconds, ms % MS_PER_S, entry["tag"], entry["text"]]


## Clipboard snippet of docs/debug-protocol.md §4. `snapshot` keys (all optional, `?` if absent):
## `version commit package device fps frame_ms screen arena round time_scale time_scale_reason
## mode rtt bandwidth sim_schema_hash sim_defaults_hash tuning_diff_keys input`, and `players`:
## Array of `{label, veh, details}` (`veh` a canonical `veh:*` id, `details` pre-formatted).
func format_markdown_report(category: String, snapshot: Dictionary) -> String:
	var s: Callable = func(key: String) -> String: return str(snapshot.get(key, UNKNOWN))
	var lines: PackedStringArray = PackedStringArray(["### Car Wars Diagnostic Report"])
	lines.append("- **Version:** %s (`%s`, package `%s`) | **Device:** %s | **FPS:** %s (`%s ms`)"
		% [s.call("version"), s.call("commit"), s.call("package"), s.call("device"),
		s.call("fps"), s.call("frame_ms")])
	lines.append("- **Screen / Arena:** `%s` / `%s` | **Round:** %s | **TimeScale:** `%s` (`%s`)"
		% [s.call("screen"), s.call("arena"), s.call("round"), s.call("time_scale"),
		s.call("time_scale_reason")])
	lines.append("- **Mode:** `%s` | **RTT:** `%s` | **Bandwidth:** `%s` | **Category:** `%s`"
		% [s.call("mode"), s.call("rtt"), s.call("bandwidth"), category])
	if snapshot.has("net_diag") and str(snapshot["net_diag"]) != "":
		lines.append("- **Net diagnostics:** %s" % str(snapshot["net_diag"]))
	lines.append("- **Session tuning:** `sim_schema_hash=%s` `sim_defaults_hash=%s` `tuning_diff_keys=%s`"
		% [_short_hash(s.call("sim_schema_hash")), _short_hash(s.call("sim_defaults_hash")),
		s.call("tuning_diff_keys")])
	lines.append("- **Input:** %s" % s.call("input"))
	var players: Array = snapshot.get("players", [])
	for p: Variant in players:
		var player: Dictionary = p
		lines.append("- **%s (`%s`):** %s" % [player.get("label", UNKNOWN), player.get("veh", UNKNOWN),
			player.get("details", "")])
	var recent: Array[Dictionary] = entries(REPORT_EVENTS)
	lines.append("- **Events (last %d):**" % REPORT_EVENTS)
	for entry: Dictionary in recent:
		lines.append("  - `%s`" % format_line(entry))
	return "\n".join(lines) + "\n"


static func category_from_tag(tag: String) -> Category:
	var idx: int = TAGS.find(tag)
	return Category.PHY if idx < 0 else idx as Category


static func _short_hash(value: String) -> String:
	return value if value.length() <= HASH_PREFIX else value.substr(0, HASH_PREFIX) + "…"


static func _fmt(value: Variant) -> String:
	if value is Vector3:
		var v: Vector3 = value
		return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]
	if value is float:
		return "%.2f" % value
	return str(value)
