## City panorama (T-038): the Rooftop Helipad dusk skyline (Warsaw: `tools/assets/skyline_warsaw/`).
extends "_canvas.gd"


## A building block with a faint window grid (low contrast: it is far away). Used by `_land.gd`.
func _block(x: int, w: int, h: int, c: Color, win: float) -> void:
	var top: int = H - h
	_rect(x, top, w, h, c)
	var wc: Color = c.darkened(win)
	for yy: int in range(top + 3, H - 2, 5):
		for xx: int in range(x + 2, x + w - 2, 4):
			_px(xx, yy, wc)
			_px(xx + 1, yy, wc)


# --- Rooftop Helipad (dusk city seen from a roof) -----------------------------------------

func _paint_rooftop() -> void:
	var far: Color = Color(0.3, 0.22, 0.34)
	var near: Color = Color(0.17, 0.13, 0.22)
	var lit: Color = Color(1.0, 0.78, 0.48)
	for layer: int in 2:
		var c: Color = far if layer == 0 else near
		var x: int = 0
		while x < W:
			var w: int = _rng.randi_range(24, 90) if layer == 0 else _rng.randi_range(36, 120)
			var h: int = _rng.randi_range(80, 300) if layer == 0 else _rng.randi_range(60, 220)
			if _rng.randf() < 0.15:
				h += 90
			_rect(x, H - h, w, h, c.darkened(_rng.randf_range(0.0, 0.12)))
			var density: float = 0.12 if layer == 0 else 0.22
			for yy: int in range(H - h + 4, H - 2, 6 if layer == 0 else 8):
				for xx: int in range(x + 3, x + w - 3, 5 if layer == 0 else 6):
					if _rng.randf() < density:
						var wc: Color = lit.darkened(_rng.randf_range(0.0, 0.35))
						_rect(xx, yy, 2, 2 if layer == 0 else 3, wc)
			if h > 200:
				_rect(x + w / 2, H - h - 26, 2, 26, c)
				_rect(x + w / 2 - 1, H - h - 28, 4, 3, Color(1.0, 0.15, 0.1))
			x += w + _rng.randi_range(-12, 30 if layer == 0 else 70)
