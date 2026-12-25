## One-line summary of the carried weapons for the HUD weapon card (split from `BattleHud`, T-059),
## e.g. `[MINA:3]  MA:∞`; the active one is in brackets.
## Public (static): `format(loadout) -> String` ("" with the default Machine Gun only).
class_name WeaponSlotsText
extends RefCounted


static func format(lo: WeaponLoadout) -> String:
	if lo == null or lo.inventory.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for i: int in lo.inventory.size():
		var e: Dictionary = lo.inventory[i]
		var tag: String = "%s:%d" % [_short(int(e["id"]), 4), int(e["ammo"])]
		parts.append("[%s]" % tag if i == lo.active_index else tag)
	var mg: String = _short(WeaponRegistry.DEFAULT_WEAPON, 2)
	parts.append("[%s:∞]" % mg if lo.active_index < 0 else "%s:∞" % mg)
	return "  ".join(parts)


static func _short(weapon_id: int, letters: int) -> String:
	return str(TranslationServer.translate(WeaponRegistry.label_key(weapon_id))).substr(0, letters).to_upper()
