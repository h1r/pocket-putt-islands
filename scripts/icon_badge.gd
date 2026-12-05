class_name IconBadge
extends Control
## Crisp custom-drawn cartoon vector icons so buttons & player badges look sharp on every desktop and mobile browser.

@export var icon_name: String = "star":
	set(v):
		icon_name = v
		queue_redraw()

@export var primary_color: Color = Color("#FFD026"):
	set(v):
		primary_color = v
		queue_redraw()

@export var active: bool = true:
	set(v):
		active = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.44
	var alpha := 1.0 if active else 0.35

	match icon_name:
		"duck":
			_draw_duck(c, r, alpha)
		"frog":
			_draw_frog(c, r, alpha)
		"dino":
			_draw_dino(c, r, alpha)
		"star":
			_draw_star(c, r, primary_color if active else Color("#D4DBE3"), Color("#C98E10") if active else Color("#9AA6B2"))
		"bumper":
			_draw_bumper(c, r, active)
		"sun":
			_draw_sun(c, r)
		"sunset":
			_draw_sunset(c, r)
		"moon":
			_draw_moon(c, r)
		"play":
			_draw_play(c, r)
		"replay":
			_draw_replay(c, r)
		"cam_left":
			_draw_arrow(c, r, -1.0)
		"cam_right":
			_draw_arrow(c, r, 1.0)
		"home":
			_draw_home(c, r)
		"flag":
			_draw_flag(c, r)
		"trophy":
			_draw_trophy(c, r)


func _draw_duck(c: Vector2, r: float, a: float) -> void:
	var yellow := Color("#FFD43B", a)
	var orange := Color("#FF7A21", a)
	var eye := Color("#1D2433", a)
	var blush := Color("#FF8FA3", a * 0.85)
	draw_circle(c + Vector2(0, r * 0.05), r * 0.86, yellow)
	draw_circle(c + Vector2(0, -r * 0.78), r * 0.24, yellow)
	# Eyes
	draw_circle(c + Vector2(-r * 0.32, -r * 0.14), r * 0.14, eye)
	draw_circle(c + Vector2(r * 0.32, -r * 0.14), r * 0.14, eye)
	draw_circle(c + Vector2(-r * 0.28, -r * 0.19), r * 0.05, Color(1, 1, 1, a))
	draw_circle(c + Vector2(r * 0.36, -r * 0.19), r * 0.05, Color(1, 1, 1, a))
	# Cheeks
	draw_circle(c + Vector2(-r * 0.52, r * 0.12), r * 0.14, blush)
	draw_circle(c + Vector2(r * 0.52, r * 0.12), r * 0.14, blush)
	# Cute orange beak
	var beak := PackedVector2Array([
		c + Vector2(-r * 0.34, r * 0.12),
		c + Vector2(0.0, r * 0.0),
		c + Vector2(r * 0.34, r * 0.12),
		c + Vector2(0.0, r * 0.42),
	])
	draw_colored_polygon(beak, orange)


func _draw_frog(c: Vector2, r: float, a: float) -> void:
	var green := Color("#49D46E", a)
	var cream := Color("#ECFAB9", a)
	var eye := Color("#1D2433", a)
	var blush := Color("#FF8FA3", a * 0.85)
	# Eye bumps
	draw_circle(c + Vector2(-r * 0.44, -r * 0.52), r * 0.34, green)
	draw_circle(c + Vector2(r * 0.44, -r * 0.52), r * 0.34, green)
	# Face
	draw_circle(c + Vector2(0, r * 0.12), r * 0.78, green)
	draw_circle(c + Vector2(0, r * 0.36), r * 0.42, cream)
	# Big cartoon eyes
	for sx: float in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * r * 0.44, -r * 0.52), r * 0.23, Color(1, 1, 1, a))
		draw_circle(c + Vector2(sx * r * 0.44, -r * 0.52), r * 0.13, eye)
		draw_circle(c + Vector2(sx * r * 0.48, -r * 0.57), r * 0.045, Color(1, 1, 1, a))
		draw_circle(c + Vector2(sx * r * 0.52, r * 0.12), r * 0.13, blush)
	draw_arc(c + Vector2(0, r * 0.12), r * 0.32, 0.25, PI - 0.25, 16, eye, maxf(2.0, r * 0.1), true)


func _draw_dino(c: Vector2, r: float, a: float) -> void:
	var teal := Color("#2EC4B6", a)
	var spike := Color("#FFBF3F", a)
	var eye := Color("#1D2433", a)
	var blush := Color("#FF8FA3", a * 0.85)
	# Little yellow crest spikes
	for ox: float in [-0.38, 0.0, 0.38]:
		var pts := PackedVector2Array([
			c + Vector2((ox - 0.18) * r, -r * 0.55),
			c + Vector2(ox * r, -r * 0.98),
			c + Vector2((ox + 0.18) * r, -r * 0.55),
		])
		draw_colored_polygon(pts, spike)
	draw_circle(c + Vector2(0, r * 0.08), r * 0.80, teal)
	for sx: float in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * r * 0.30, -r * 0.08), r * 0.13, eye)
		draw_circle(c + Vector2(sx * r * 0.34, -r * 0.13), r * 0.045, Color(1, 1, 1, a))
		draw_circle(c + Vector2(sx * r * 0.50, r * 0.18), r * 0.13, blush)
	draw_arc(c + Vector2(0, r * 0.22), r * 0.28, 0.2, PI - 0.2, 16, eye, maxf(2.0, r * 0.09), true)


func _draw_star(c: Vector2, r: float, fill: Color, border: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI * 0.5 + i * (TAU / 10.0)
		var rad := r if i % 2 == 0 else r * 0.47
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, fill)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, border, maxf(1.8, r * 0.12), true)


func _draw_bumper(c: Vector2, r: float, is_on: bool) -> void:
	# Cute wooden fence / guardrail shield icon
	var wood := Color("#F59E0B") if is_on else Color("#94A3B8")
	var dark := Color("#B45309") if is_on else Color("#64748B")
	# Two horizontal rails
	draw_rect(Rect2(c.x - r * 0.85, c.y - r * 0.35, r * 1.7, r * 0.24), dark)
	draw_rect(Rect2(c.x - r * 0.85, c.y + r * 0.22, r * 1.7, r * 0.24), dark)
	# Three vertical pickets
	for px: float in [-0.62, 0.0, 0.62]:
		var x: float = c.x + px * r
		var pts := PackedVector2Array([
			Vector2(x - r * 0.20, c.y + r * 0.75),
			Vector2(x - r * 0.20, c.y - r * 0.45),
			Vector2(x, c.y - r * 0.80),
			Vector2(x + r * 0.20, c.y - r * 0.45),
			Vector2(x + r * 0.20, c.y + r * 0.75),
		])
		draw_colored_polygon(pts, wood)


func _draw_sun(c: Vector2, r: float) -> void:
	var col := Color("#FFB703")
	draw_circle(c, r * 0.48, col)
	for i in 8:
		var a := i * TAU / 8.0
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.64, c + Vector2(cos(a), sin(a)) * r * 0.92, col, maxf(2.4, r * 0.16), true)


func _draw_sunset(c: Vector2, r: float) -> void:
	draw_circle(c + Vector2(0, r * 0.08), r * 0.56, Color("#FF7B54"))
	draw_rect(Rect2(c.x - r * 0.9, c.y + r * 0.16, r * 1.8, r * 0.22), Color("#38BDF8"))
	draw_rect(Rect2(c.x - r * 0.65, c.y + r * 0.48, r * 1.3, r * 0.18), Color("#0EA5E9"))


func _draw_moon(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.72, Color("#FDE047"))
	draw_circle(c + Vector2(r * 0.34, -r * 0.18), r * 0.56, Color("#1E293B"))
	draw_circle(c + Vector2(r * 0.52, -r * 0.48), r * 0.12, Color("#FEF08A"))


func _draw_play(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([
		c + Vector2(-r * 0.48, -r * 0.68),
		c + Vector2(r * 0.72, 0.0),
		c + Vector2(-r * 0.48, r * 0.68),
	])
	draw_colored_polygon(pts, primary_color)


func _draw_replay(c: Vector2, r: float) -> void:
	var w := maxf(2.6, r * 0.22)
	draw_arc(c, r * 0.62, 0.4, TAU - 0.55, 24, primary_color, w, true)
	var tip := c + Vector2(cos(-0.55), sin(-0.55)) * r * 0.62
	var pts := PackedVector2Array([
		tip + Vector2(r * 0.16, r * 0.12),
		tip + Vector2(-r * 0.30, -r * 0.02),
		tip + Vector2(r * 0.02, -r * 0.34),
	])
	draw_colored_polygon(pts, primary_color)


func _draw_arrow(c: Vector2, r: float, dir: float) -> void:
	var pts := PackedVector2Array([
		c + Vector2(dir * r * 0.65, 0.0),
		c + Vector2(-dir * r * 0.45, -r * 0.62),
		c + Vector2(-dir * r * 0.22, 0.0),
		c + Vector2(-dir * r * 0.45, r * 0.62),
	])
	draw_colored_polygon(pts, primary_color)


func _draw_home(c: Vector2, r: float) -> void:
	draw_rect(Rect2(c.x - r * 0.56, c.y - r * 0.08, r * 1.12, r * 0.82), Color("#FDE68A"))
	draw_rect(Rect2(c.x - r * 0.56, c.y - r * 0.08, r * 1.12, r * 0.82), Color("#B45309"), false, maxf(1.8, r * 0.1))
	draw_rect(Rect2(c.x - r * 0.18, c.y + r * 0.24, r * 0.36, r * 0.50), Color("#B45309"))
	var roof := PackedVector2Array([
		c + Vector2(0, -r * 0.82),
		c + Vector2(r * 0.84, -r * 0.04),
		c + Vector2(-r * 0.84, -r * 0.04),
	])
	draw_colored_polygon(roof, Color("#EF4444"))


func _draw_flag(c: Vector2, r: float) -> void:
	draw_line(c + Vector2(-r * 0.38, r * 0.8), c + Vector2(-r * 0.38, -r * 0.8), Color("#475569"), maxf(2.5, r * 0.18))
	var f := PackedVector2Array([
		c + Vector2(-r * 0.32, -r * 0.78),
		c + Vector2(r * 0.75, -r * 0.42),
		c + Vector2(-r * 0.32, -r * 0.06),
	])
	draw_colored_polygon(f, Color("#FF4F5E"))


func _draw_trophy(c: Vector2, r: float) -> void:
	var gold := Color("#F59E0B")
	var bright := Color("#FFD43B")
	draw_rect(Rect2(c.x - r * 0.45, c.y + r * 0.56, r * 0.90, r * 0.24), gold)
	draw_rect(Rect2(c.x - r * 0.16, c.y + r * 0.22, r * 0.32, r * 0.38), gold)
	var cup := PackedVector2Array([
		c + Vector2(-r * 0.62, -r * 0.68),
		c + Vector2(r * 0.62, -r * 0.68),
		c + Vector2(r * 0.40, r * 0.24),
		c + Vector2(-r * 0.40, r * 0.24),
	])
	draw_colored_polygon(cup, bright)
