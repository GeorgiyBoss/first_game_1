extends Node2D

var screen_w: float = 1080.0
var screen_h: float = 1920.0
var time: float = 0.0
var bubbles: Array[Dictionary] = []

func _ready() -> void:
	z_index = -10
	_update_screen_size()
	for i in range(28):
		bubbles.append({
			"x": randf_range(20.0, screen_w - 20.0),
			"y": randf_range(0.0, screen_h),
			"r": randf_range(4.0, 16.0),
			"speed": randf_range(25.0, 75.0),
			"phase": randf_range(0.0, TAU),
			"wobble": randf_range(8.0, 22.0)
		})

func _update_screen_size() -> void:
	var rect = get_viewport_rect().size
	screen_w = max(rect.x, 1080.0)
	screen_h = max(rect.y, 1920.0)

func _process(delta: float) -> void:
	_update_screen_size()
	time += delta
	for b in bubbles:
		b["y"] -= b["speed"] * delta
		if b["y"] < -30.0:
			b["y"] = screen_h + 30.0
			b["x"] = randf_range(20.0, screen_w - 20.0)
	queue_redraw()

func _draw() -> void:
	# 1. Глубоководный градиент на всю реальную высоту экрана
	var bg_pts = PackedVector2Array([
		Vector2(0, 0),
		Vector2(screen_w, 0),
		Vector2(screen_w, screen_h),
		Vector2(0, screen_h)
	])
	var bg_cols = PackedColorArray([
		Color(0.04, 0.24, 0.38),
		Color(0.04, 0.24, 0.38),
		Color(0.01, 0.05, 0.12),
		Color(0.01, 0.05, 0.12)
	])
	draw_polygon(bg_pts, bg_cols)

	# 2. Колышущиеся лучи света сверху
	for i in range(4):
		var sway = sin(time * (0.4 + i * 0.12) + i * 1.7) * 55.0
		var top_x = 140.0 + i * 260.0 + sway * 0.3
		var bot_x = top_x + 140.0 + sway
		var ray_pts = PackedVector2Array([
			Vector2(top_x - 45.0, 0.0),
			Vector2(top_x + 45.0, 0.0),
			Vector2(bot_x + 150.0, screen_h * 0.65),
			Vector2(bot_x - 150.0, screen_h * 0.65)
		])
		var ray_cols = PackedColorArray([
			Color(0.35, 0.85, 1.0, 0.11),
			Color(0.35, 0.85, 1.0, 0.11),
			Color(0.35, 0.85, 1.0, 0.0),
			Color(0.35, 0.85, 1.0, 0.0)
		])
		draw_polygon(ray_pts, ray_cols)

	# 3. Силуэт морского дна (привязан к самому низу экрана)
	var floor_pts = PackedVector2Array([
		Vector2(0, screen_h),
		Vector2(0, screen_h - 190),
		Vector2(screen_w * 0.2, screen_h - 230),
		Vector2(screen_w * 0.45, screen_h - 180),
		Vector2(screen_w * 0.7, screen_h - 240),
		Vector2(screen_w, screen_h - 200),
		Vector2(screen_w, screen_h)
	])
	draw_colored_polygon(floor_pts, Color(0.01, 0.04, 0.09, 0.9))

	# 4. Всплывающие пузырьки
	for b in bubbles:
		var bx = b["x"] + sin(time * 1.4 + b["phase"]) * b["wobble"]
		var by = b["y"]
		var r = b["r"]
		draw_circle(Vector2(bx, by), r, Color(0.5, 0.9, 1.0, 0.12))
		draw_arc(Vector2(bx, by), r, 0.0, TAU, 16, Color(0.7, 0.95, 1.0, 0.28), 1.5)
		draw_circle(Vector2(bx - r * 0.3, by - r * 0.3), r * 0.22, Color(1, 1, 1, 0.35))
