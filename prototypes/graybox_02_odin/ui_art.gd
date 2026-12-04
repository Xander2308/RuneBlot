class_name UiArt
extends RefCounted
## "Carved, not printed": procedural wood, fonts and burnt-in power icons for the battle HUD.

const GOLD := Color(1.0, 0.78, 0.38)
const GOLD_HOT := Color(1.0, 0.9, 0.6)
const EMBER := Color(1.0, 0.45, 0.15)
const INK := Color(0.12, 0.07, 0.04)
const BONE := Color(0.93, 0.87, 0.74)

static var _title: Font
static var _body: Font
static var _wood: ImageTexture

static func title_font() -> Font:
	if _title == null:
		_title = load("res://assets/fonts/cinzel-700.woff2")
	return _title

static func body_font() -> Font:
	if _body == null:
		_body = load("res://assets/fonts/alegreya-sans-700.woff2")
	return _body

## Dark oiled wood with grain, a bevelled edge and rounded corners (used as a 9-patch).
static func wood() -> ImageTexture:
	if _wood:
		return _wood
	var w := 192
	var h := 192
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 4
	n.frequency = 0.04
	n.fractal_octaves = 3
	var r := 18.0
	for y in h:
		for x in w:
			# stretched noise = long grain along x
			var g := n.get_noise_2d(x * 0.18, y * 2.2) * 0.5 + 0.5
			var ring := sin(g * 22.0) * 0.5 + 0.5
			var c := Color(0.2, 0.12, 0.07).lerp(Color(0.33, 0.21, 0.12), g * 0.7 + ring * 0.3)
			# rounded-rect mask + bevel
			var dx := maxf(maxf(r - x, x - (w - 1 - r)), 0.0)
			var dy := maxf(maxf(r - y, y - (h - 1 - r)), 0.0)
			var d := sqrt(dx * dx + dy * dy)
			var edge := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			if dx > 0.0 and dy > 0.0:
				edge = r - d
			var a := clampf(r - d + 0.5, 0.0, 1.0) if (dx > 0.0 and dy > 0.0) else 1.0
			if edge < 3.0:
				c = c.darkened(0.55)        # dark outer lip
			elif edge < 7.0:
				c = c.lightened(0.12)       # catch-light on the bevel
			c.a = a
			img.set_pixel(x, y, c)
	_wood = ImageTexture.create_from_image(img)
	return _wood

static func wood_style() -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = wood()
	s.texture_margin_left = 24
	s.texture_margin_right = 24
	s.texture_margin_top = 24
	s.texture_margin_bottom = 24
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

## Burnt-in power icon, drawn into `ci` centred at c with size s (Thors Blitz, Wurzeln, Walküren).
static func draw_icon(ci: CanvasItem, p: int, c: Vector2, s: float, col: Color) -> void:
	match p:
		0:  # lightning bolt
			var pts := PackedVector2Array([
				c + Vector2(0.12, -0.5) * s, c + Vector2(-0.22, 0.05) * s, c + Vector2(0.0, 0.05) * s,
				c + Vector2(-0.12, 0.5) * s, c + Vector2(0.24, -0.08) * s, c + Vector2(0.02, -0.08) * s])
			ci.draw_colored_polygon(pts, col)
		1:  # world tree: trunk, crown arcs, roots
			ci.draw_line(c + Vector2(0, 0.35) * s, c + Vector2(0, -0.1) * s, col, s * 0.09)
			ci.draw_arc(c + Vector2(0, -0.18) * s, s * 0.28, PI * 1.05, PI * 1.95, 14, col, s * 0.08)
			ci.draw_arc(c + Vector2(0, -0.1) * s, s * 0.16, PI * 1.1, PI * 1.9, 10, col, s * 0.07)
			for k in [-1.0, 1.0]:
				ci.draw_polyline(PackedVector2Array([c + Vector2(0, 0.3) * s, c + Vector2(0.18 * k, 0.4) * s, c + Vector2(0.34 * k, 0.48) * s]), col, s * 0.07)
		2:  # valkyrie wings around a spear
			ci.draw_line(c + Vector2(0, -0.48) * s, c + Vector2(0, 0.46) * s, col, s * 0.06)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.5) * s, c + Vector2(-0.07, -0.34) * s, c + Vector2(0.07, -0.34) * s]), col)
			for k in [-1.0, 1.0]:
				for f in 3:
					var y := -0.18 + f * 0.13
					ci.draw_line(c + Vector2(0.05 * k, y) * s, c + Vector2((0.42 - f * 0.08) * k, y - 0.14) * s, col, s * 0.07)
		_:
			ci.draw_circle(c, s * 0.3, col)

## Small round "rune coin" with the key number.
static func draw_key(ci: CanvasItem, c: Vector2, r: float, text: String, lit: bool) -> void:
	ci.draw_circle(c, r, INK.lightened(0.05))
	ci.draw_arc(c, r, 0, TAU, 24, GOLD if lit else GOLD.darkened(0.5), 2.0, true)
	var f := title_font()
	var fs := int(r * 1.2)
	var sz := f.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	ci.draw_string(f, c + Vector2(-sz.x / 2.0, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GOLD if lit else GOLD.darkened(0.4))
