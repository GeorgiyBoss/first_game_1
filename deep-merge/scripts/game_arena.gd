extends Node2D

const CREATURE_SCENE = preload("res://scenes/creature.tscn")

const SPAWN_Y = 350.0
const WALL_LEFT = 120.0
const WALL_RIGHT = 960.0
const DANGER_Y = 500.0

const POINTS = [2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048]

const SAVE_PATH = "user://savegame.cfg"

var best_score: int = 0
var pearls: int = 0

@onready var best_score_label: Label = $UI/BestScoreLabel
@onready var pearls_label: Label = $UI/PearlsLabel

var creature_textures: Dictionary = {}
var current_level: int = 0
var next_level: int = 0
var score: int = 0
var can_drop: bool = true
var is_game_over: bool = false
var aim_x: float = 540.0
var danger_timer: float = 0.0

# Запас бустеров на раунд
var whirlpool_count: int = 3
var lightning_count: int = 3
var geyser_count: int = 3
var is_lightning_mode: bool = false

@onready var score_label: Label = $UI/ScoreLabel
@onready var restart_button: Button = $UI/RestartButton
@onready var whirlpool_btn: Button = $UI/BoostersBar/WhirlpoolBtn
@onready var lightning_btn: Button = $UI/BoostersBar/LightningBtn
@onready var geyser_btn: Button = $UI/BoostersBar/GeyserBtn

func _ready() -> void:
	_load_progress()
	restart_button.pressed.connect(_on_restart_pressed)
	whirlpool_btn.pressed.connect(_on_whirlpool_pressed)
	lightning_btn.pressed.connect(_on_lightning_pressed)
	geyser_btn.pressed.connect(_on_geyser_pressed)
	
	current_level = randi_range(0, 3)
	next_level = randi_range(0, 3)
	_update_booster_buttons()

func _process(delta: float) -> void:
	if is_game_over:
		return
		
	var r = Creature.RADII[current_level]
	aim_x = clamp(get_global_mouse_position().x, WALL_LEFT + r + 8.0, WALL_RIGHT - r - 8.0)
	
	# Проверка переполнения аквариума
	var over_line = false
	for child in get_children():
		if child is Creature and child.age > 1.5:
			if child.global_position.y - Creature.RADII[child.level] < DANGER_Y:
				over_line = true
				break
				
	if over_line:
		danger_timer += delta
		if danger_timer >= 2.5:
			_trigger_game_over()
	else:
		danger_timer = 0.0
		
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if is_game_over:
		return
		
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if is_lightning_mode:
			_try_strike_lightning(get_global_mouse_position())
		elif can_drop:
			_drop_creature()

func _draw() -> void:
	# Стенки аквариума
	draw_rect(Rect2(120, 450, 840, 1130), Color(0.2, 0.7, 1.0, 0.3), false, 6.0)
	
	# Линия опасности
	var danger_alpha = 0.2 if danger_timer == 0.0 else 0.85
	draw_line(Vector2(WALL_LEFT, DANGER_Y), Vector2(WALL_RIGHT, DANGER_Y), Color(1.0, 0.25, 0.25, danger_alpha), 4.0)
	
	# Превью следующего шара
	# Превью следующего шара
	var next_pos = Vector2(930, 120)
	draw_circle(next_pos, 70, Color(0.2, 0.7, 1.0, 0.15))
	draw_arc(next_pos, 70, 0, TAU, 32, Color(0.4, 0.85, 1.0, 0.5), 3.0)
	_draw_creature_preview(next_pos, next_level, min(Creature.RADII[next_level], 55))
	
	# Прицел (скрываем, пока активен режим выбора цели для Молнии)
	if can_drop and not is_game_over and not is_lightning_mode:
		draw_line(Vector2(aim_x, SPAWN_Y), Vector2(aim_x, 1580), Color(1, 1, 1, 0.25), 3.0)
		var r = Creature.RADII[current_level]
		_draw_creature_preview(Vector2(aim_x, SPAWN_Y), current_level, r)

func _drop_creature() -> void:
	can_drop = false
	_spawn_creature(Vector2(aim_x, SPAWN_Y), current_level)
	
	await get_tree().create_timer(0.4).timeout
	if not is_game_over:
		current_level = next_level
		next_level = randi_range(0, 3)
		can_drop = true

func _spawn_creature(pos: Vector2, lvl: int) -> void:
	var c = CREATURE_SCENE.instantiate()
	c.level = lvl
	c.global_position = pos
	c.merged.connect(_on_creature_merged)
	call_deferred("add_child", c)

func _on_creature_merged(pos: Vector2, next_lvl: int) -> void:
	var pts = POINTS[next_lvl]
	score += pts
	score_label.text = "Очки: " + str(score)
	
	var need_save = false
	if score > best_score:
		best_score = score
		best_score_label.text = "Рекорд: " + str(best_score)
		need_save = true
		
	# Начисляем жемчуг за слияние крупных существ (от уровня 4 и выше)
	if next_lvl >= 4:
		pearls += next_lvl - 3
		pearls_label.text = "Жемчуг: " + str(pearls)
		need_save = true
		
	if need_save:
		_save_progress()
		
	_spawn_creature(pos, next_lvl)
	_spawn_merge_effects(pos, next_lvl, pts)

# --- МЕХАНИКА БУСТЕРОВ ---

func _update_booster_buttons() -> void:
	whirlpool_btn.text = "Сеть (" + str(whirlpool_count) + ")"
	whirlpool_btn.disabled = whirlpool_count <= 0 or is_game_over
	
	if is_lightning_mode:
		lightning_btn.text = "Кликни шар!"
	else:
		lightning_btn.text = "Молния (" + str(lightning_count) + ")"
	lightning_btn.disabled = lightning_count <= 0 or is_game_over
	
	geyser_btn.text = "Гейзер (" + str(geyser_count) + ")"
	geyser_btn.disabled = geyser_count <= 0 or is_game_over

func _on_whirlpool_pressed() -> void:
	if whirlpool_count <= 0 or is_game_over:
		return
	
	# Ищем всю мелочь (уровни 0 и 1)
	var targets: Array[Creature] = []
	for child in get_children():
		if child is Creature and not child.is_merging and child.level <= 1:
			targets.append(child)
			
	# Если мелочи нет — не тратим бустер
	if targets.is_empty():
		return
		
	whirlpool_count -= 1
	is_lightning_mode = false
	for c in targets:
		c.is_merging = true
		c.queue_free()
		
	_update_booster_buttons()

func _on_lightning_pressed() -> void:
	if lightning_count <= 0 or is_game_over:
		return
	# Повторное нажатие отменяет выбор цели
	is_lightning_mode = not is_lightning_mode
	_update_booster_buttons()

func _try_strike_lightning(click_pos: Vector2) -> void:
	for child in get_children():
		if child is Creature and not child.is_merging:
			var r = Creature.RADII[child.level]
			if child.global_position.distance_to(click_pos) <= r + 15.0:
				if child.level < Creature.RADII.size() - 1:
					var pos = child.global_position
					var next_lvl = child.level + 1
					child.is_merging = true
					child.queue_free()
					_on_creature_merged(pos, next_lvl)
					lightning_count -= 1
					is_lightning_mode = false
					_update_booster_buttons()
					return

func _on_geyser_pressed() -> void:
	if geyser_count <= 0 or is_game_over:
		return
	geyser_count -= 1
	is_lightning_mode = false
	for child in get_children():
		if child is Creature:
			var push = Vector2(randf_range(-220.0, 220.0), randf_range(-1100.0, -800.0))
			child.apply_central_impulse(push)
	_update_booster_buttons()

func _trigger_game_over() -> void:
	is_game_over = true
	can_drop = false
	is_lightning_mode = false
	restart_button.visible = true
	_update_booster_buttons()

func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()

func _spawn_merge_effects(pos: Vector2, lvl: int, pts: int) -> void:
	# 1. Всплеск подводных пузырьков (летят вверх)
	var particles = CPUParticles2D.new()
	particles.global_position = pos
	particles.emitting = true
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.amount = 14
	particles.lifetime = 0.65
	particles.direction = Vector2(0, -1)
	particles.spread = 180.0
	particles.gravity = Vector2(0, -250) # Пузырьки всплывают вверх
	particles.initial_velocity_min = 90.0
	particles.initial_velocity_max = 220.0
	particles.scale_amount_min = 6.0
	particles.scale_amount_max = 14.0
	particles.color = Creature.COLORS[lvl].lightened(0.3)
	add_child(particles)
	get_tree().create_timer(1.0).timeout.connect(particles.queue_free)

	# 2. Всплывающий текст с очками (+8, +16...)
	var popup = Label.new()
	popup.text = "+" + str(pts)
	popup.global_position = pos - Vector2(30, 30)
	popup.add_theme_font_size_override("font_size", 42)
	popup.add_theme_color_override("font_color", Color.WHITE)
	popup.add_theme_color_override("font_outline_color", Color(0.05, 0.15, 0.3))
	popup.add_theme_constant_override("outline_size", 6)
	add_child(popup)

	var tween = create_tween().set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 90.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(popup.queue_free)

func _draw_creature_preview(pos: Vector2, lvl: int, radius: float) -> void:
	if not creature_textures.has(lvl):
		var path = "res://assets/creatures/%d.png" % lvl
		creature_textures[lvl] = load(path) if ResourceLoader.exists(path) else null
		
	var tex: Texture2D = creature_textures[lvl]
	if tex:
		var size = Vector2(radius * 2.1, radius * 2.1)
		draw_texture_rect(tex, Rect2(pos - size * 0.5, size), false)
	else:
		draw_circle(pos, radius, Creature.COLORS[lvl])
		draw_circle(pos + Vector2(-radius * 0.28, -radius * 0.28), radius * 0.22, Color(1, 1, 1, 0.35))
		draw_arc(pos, radius, 0, TAU, 32, Color(1, 1, 1, 0.7), 2.5)

func _load_progress() -> void:
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		best_score = config.get_value("player", "best_score", 0)
		pearls = config.get_value("player", "pearls", 0)
	best_score_label.text = "Рекорд: " + str(best_score)
	pearls_label.text = "Жемчуг: " + str(pearls)

func _save_progress() -> void:
	var config = ConfigFile.new()
	config.set_value("player", "best_score", best_score)
	config.set_value("player", "pearls", pearls)
	config.save(SAVE_PATH)
