extends Node2D

const CREATURE_SCENE = preload("res://scenes/creature.tscn")

const SPAWN_Y = 350.0
const WALL_LEFT = 120.0
const WALL_RIGHT = 960.0
const WALL_TOP = 450.0
const WALL_BOTTOM = 1580.0
const DANGER_Y = 500.0

# Вертикальные границы рабочей зоны касания (защита от случайных бросков по UI)
const PLAY_AREA_TOP = 200.0
const PLAY_AREA_BOTTOM = 1620.0

const POINTS = [2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048]
const PEARL_REWARDS = [0, 0, 0, 0, 0, 0, 1, 2, 3, 5, 10]

# Настройки скорости падения (множитель гравитации)
const FALL_SPEED_NAMES = ["Медленно", "Обычная", "Быстро"]
const FALL_SPEED_SCALES = [0.7, 1.0, 1.4]

const SAVE_PATH = "user://savegame.cfg"

# Цены в жемчуге и награды за рекламу
const COST_WHIRLPOOL = 5
const COST_LIGHTNING = 8
const COST_GEYSER = 6
const COST_REVIVE = 15
const AD_PEARLS_REWARD = 10
const AD_PEARLS_FALLBACK = 3
const AD_PEARLS_LIMIT = 2
const AD_PEARLS_WINDOW = 300.0 # 5 минут в секундах

var best_score: int = 0
var pearls: int = 0
var is_new_record: bool = false
var fall_speed_index: int = 1
var ad_pearls_timestamps: Array[float] = []

@onready var best_score_label: Label = $UI/BestScoreLabel
@onready var pearls_label: Label = $UI/PearlsLabel
@onready var score_label: Label = $UI/ScoreLabel
@onready var restart_button: Button = $UI/RestartButton
@onready var whirlpool_btn: Button = $UI/BoostersBar/WhirlpoolBtn
@onready var lightning_btn: Button = $UI/BoostersBar/LightningBtn
@onready var geyser_btn: Button = $UI/BoostersBar/GeyserBtn
@onready var sfx = $SFX

var creature_textures: Dictionary = {}
var current_level: int = 0
var next_level: int = 0
var score: int = 0
var can_drop: bool = true
var is_aiming: bool = false
var is_game_over: bool = false
var is_paused: bool = false
var is_settings_open: bool = false
var aim_x: float = 540.0
var danger_timer: float = 0.0

# Запас бустеров на раунд
var whirlpool_count: int = 3
var lightning_count: int = 3
var geyser_count: int = 3
var is_lightning_mode: bool = false

# Программный UI (настройки, пауза, реклама, Game Over)
var settings_btn: Button
var pause_btn: Button
var free_pearls_btn: Button
var settings_overlay: ColorRect
var sound_btn: Button
var vibration_btn: Button
var speed_btn: Button
var pause_overlay: ColorRect
var gameover_overlay: ColorRect
var gameover_title: Label
var gameover_stats: Label
var revive_ad_button: Button
var revive_button: Button

func _ready() -> void:
	_load_progress()
	restart_button.visible = false
	restart_button.pressed.connect(_on_restart_pressed)
	whirlpool_btn.pressed.connect(_on_whirlpool_pressed)
	lightning_btn.pressed.connect(_on_lightning_pressed)
	geyser_btn.pressed.connect(_on_geyser_pressed)
	
	_build_extra_ui()
	_style_all_buttons()
	
	current_level = randi_range(0, 3)
	next_level = randi_range(0, 3)
	_update_booster_buttons()
	_update_free_pearls_button()
	
	AdsManager.show_banner()

func _apply_glass_button(btn: Button, accent: Color, radius: int = 20, font_size: int = 28) -> void:
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.28, 0.78)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(radius)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 4)

	var hover = normal.duplicate()
	hover.bg_color = Color(accent.r * 0.32, accent.g * 0.32, accent.b * 0.4, 0.88)
	hover.border_color = accent.lightened(0.25)

	var pressed = normal.duplicate()
	pressed.bg_color = Color(accent.r * 0.45, accent.g * 0.45, accent.b * 0.55, 0.95)
	pressed.shadow_size = 2
	pressed.shadow_offset = Vector2(0, 1)

	var disabled = normal.duplicate()
	disabled.bg_color = Color(0.08, 0.12, 0.18, 0.45)
	disabled.border_color = Color(0.35, 0.45, 0.55, 0.35)
	disabled.shadow_size = 0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.9, 0.98, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.7, 0.8, 0.5))

func _style_all_buttons() -> void:
	_apply_glass_button(whirlpool_btn, Color(0.15, 0.82, 0.88), 22, 26)
	_apply_glass_button(lightning_btn, Color(1.0, 0.78, 0.22), 22, 26)
	_apply_glass_button(geyser_btn, Color(0.28, 0.65, 1.0), 22, 26)

	_apply_glass_button(settings_btn, Color(0.35, 0.78, 1.0), 18, 24)
	_apply_glass_button(pause_btn, Color(0.35, 0.78, 1.0), 18, 24)
	_apply_glass_button(free_pearls_btn, Color(1.0, 0.78, 0.22), 16, 22)

func _build_extra_ui() -> void:
	# 1. Верхние кнопки: Настройки, Пауза и +Жемчуг за рекламу
	settings_btn = Button.new()
	settings_btn.text = "Настройки"
	settings_btn.position = Vector2(510, 52)
	settings_btn.size = Vector2(165, 70)
	settings_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	settings_btn.pressed.connect(_on_settings_toggled)
	$UI.add_child(settings_btn)

	pause_btn = Button.new()
	pause_btn.text = "Пауза"
	pause_btn.position = Vector2(690, 52)
	pause_btn.size = Vector2(135, 70)
	pause_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_btn.pressed.connect(_on_pause_toggled)
	$UI.add_child(pause_btn)

	free_pearls_btn = Button.new()
	free_pearls_btn.position = Vector2(510, 132)
	free_pearls_btn.size = Vector2(315, 56)
	free_pearls_btn.pressed.connect(_on_free_pearls_pressed)
	$UI.add_child(free_pearls_btn)

	# Общий стиль для карточек
	var card_style = StyleBoxFlat.new()
	card_style.bg_color = Color(0.04, 0.13, 0.24, 0.96)
	card_style.border_color = Color(0.3, 0.82, 1.0, 0.75)
	card_style.set_border_width_all(4)
	card_style.set_corner_radius_all(30)
	card_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	card_style.shadow_size = 18

	# 2. Оверлей Настроек
	settings_overlay = ColorRect.new()
	settings_overlay.color = Color(0.0, 0.03, 0.08, 0.76)
	settings_overlay.size = Vector2(1080, 2600)
	settings_overlay.visible = false
	settings_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	$UI.add_child(settings_overlay)

	var settings_card = Panel.new()
	settings_card.position = Vector2(165, 520)
	settings_card.size = Vector2(750, 650)
	settings_card.add_theme_stylebox_override("panel", card_style)
	settings_overlay.add_child(settings_card)

	var settings_title = Label.new()
	settings_title.text = "НАСТРОЙКИ"
	settings_title.position = Vector2(0, 40)
	settings_title.size = Vector2(750, 70)
	settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_title.add_theme_font_size_override("font_size", 48)
	settings_card.add_child(settings_title)

	sound_btn = Button.new()
	sound_btn.position = Vector2(105, 145)
	sound_btn.size = Vector2(540, 92)
	sound_btn.pressed.connect(_on_sound_toggled)
	_apply_glass_button(sound_btn, Color(0.25, 0.78, 1.0), 22, 32)
	settings_card.add_child(sound_btn)

	vibration_btn = Button.new()
	vibration_btn.position = Vector2(105, 260)
	vibration_btn.size = Vector2(540, 92)
	vibration_btn.pressed.connect(_on_vibration_toggled)
	_apply_glass_button(vibration_btn, Color(0.25, 0.78, 1.0), 22, 32)
	settings_card.add_child(vibration_btn)

	speed_btn = Button.new()
	speed_btn.position = Vector2(105, 375)
	speed_btn.size = Vector2(540, 92)
	speed_btn.pressed.connect(_on_fall_speed_pressed)
	_apply_glass_button(speed_btn, Color(0.2, 0.85, 0.7), 22, 32)
	settings_card.add_child(speed_btn)

	var close_settings_btn = Button.new()
	close_settings_btn.text = "Закрыть"
	close_settings_btn.position = Vector2(175, 515)
	close_settings_btn.size = Vector2(400, 90)
	close_settings_btn.pressed.connect(_on_settings_toggled)
	_apply_glass_button(close_settings_btn, Color(1.0, 0.78, 0.22), 22, 34)
	settings_card.add_child(close_settings_btn)

	_update_settings_buttons()

	# 3. Оверлей Паузы
	pause_overlay = ColorRect.new()
	pause_overlay.color = Color(0.0, 0.03, 0.08, 0.72)
	pause_overlay.size = Vector2(1080, 2600)
	pause_overlay.visible = false
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	$UI.add_child(pause_overlay)

	var pause_card = Panel.new()
	pause_card.position = Vector2(190, 650)
	pause_card.size = Vector2(700, 440)
	pause_card.add_theme_stylebox_override("panel", card_style)
	pause_overlay.add_child(pause_card)

	var pause_title = Label.new()
	pause_title.text = "ПАУЗА"
	pause_title.position = Vector2(0, 45)
	pause_title.size = Vector2(700, 70)
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 52)
	pause_card.add_child(pause_title)

	var resume_btn = Button.new()
	resume_btn.text = "Продолжить"
	resume_btn.position = Vector2(120, 160)
	resume_btn.size = Vector2(460, 95)
	resume_btn.pressed.connect(_on_pause_toggled)
	_apply_glass_button(resume_btn, Color(0.2, 0.85, 0.7), 22, 34)
	pause_card.add_child(resume_btn)

	var pause_restart_btn = Button.new()
	pause_restart_btn.text = "Начать заново"
	pause_restart_btn.position = Vector2(120, 285)
	pause_restart_btn.size = Vector2(460, 95)
	pause_restart_btn.pressed.connect(_on_restart_pressed)
	_apply_glass_button(pause_restart_btn, Color(0.35, 0.72, 1.0), 22, 34)
	pause_card.add_child(pause_restart_btn)

	# 4. Оверлей Game Over
	gameover_overlay = ColorRect.new()
	gameover_overlay.color = Color(0.0, 0.03, 0.08, 0.78)
	gameover_overlay.size = Vector2(1080, 2600)
	gameover_overlay.visible = false
	$UI.add_child(gameover_overlay)

	var go_card = Panel.new()
	go_card.position = Vector2(165, 500)
	go_card.size = Vector2(750, 700)
	go_card.add_theme_stylebox_override("panel", card_style)
	gameover_overlay.add_child(go_card)

	gameover_title = Label.new()
	gameover_title.text = "ИГРА ОКОНЧЕНА"
	gameover_title.position = Vector2(0, 35)
	gameover_title.size = Vector2(750, 75)
	gameover_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gameover_title.add_theme_font_size_override("font_size", 48)
	go_card.add_child(gameover_title)

	gameover_stats = Label.new()
	gameover_stats.position = Vector2(0, 125)
	gameover_stats.size = Vector2(750, 165)
	gameover_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gameover_stats.add_theme_font_size_override("font_size", 36)
	go_card.add_child(gameover_stats)

	revive_ad_button = Button.new()
	revive_ad_button.text = "Продолжить (Реклама)"
	revive_ad_button.position = Vector2(125, 315)
	revive_ad_button.size = Vector2(500, 95)
	revive_ad_button.pressed.connect(_on_revive_ad_pressed)
	_apply_glass_button(revive_ad_button, Color(0.2, 0.88, 0.55), 22, 32)
	go_card.add_child(revive_ad_button)

	revive_button = Button.new()
	revive_button.position = Vector2(125, 435)
	revive_button.size = Vector2(500, 95)
	revive_button.pressed.connect(_on_revive_pressed)
	_apply_glass_button(revive_button, Color(1.0, 0.78, 0.22), 22, 32)
	go_card.add_child(revive_button)

	var go_restart_btn = Button.new()
	go_restart_btn.text = "Играть снова"
	go_restart_btn.position = Vector2(125, 555)
	go_restart_btn.size = Vector2(500, 95)
	go_restart_btn.pressed.connect(_on_restart_pressed)
	_apply_glass_button(go_restart_btn, Color(0.25, 0.75, 1.0), 22, 34)
	go_card.add_child(go_restart_btn)

# --- НАСТРОЙКИ И ПАУЗА ---

func _update_settings_buttons() -> void:
	sound_btn.text = "Звук: Выкл" if sfx.muted else "Звук: Вкл"
	vibration_btn.text = "Вибрация: Вкл" if sfx.vibration_enabled else "Вибрация: Выкл"
	speed_btn.text = "Падение: " + FALL_SPEED_NAMES[fall_speed_index]

func _on_settings_toggled() -> void:
	if is_game_over:
		return
	is_aiming = false
	is_settings_open = not is_settings_open
	if is_settings_open:
		is_paused = false
		pause_overlay.visible = false
	settings_overlay.visible = is_settings_open
	get_tree().paused = is_settings_open or is_paused

func _on_sound_toggled() -> void:
	sfx.muted = not sfx.muted
	_update_settings_buttons()
	_save_progress()

func _on_vibration_toggled() -> void:
	sfx.vibration_enabled = not sfx.vibration_enabled
	_update_settings_buttons()
	_save_progress()
	if sfx.vibration_enabled:
		Input.vibrate_handheld(30)

func _on_fall_speed_pressed() -> void:
	fall_speed_index = (fall_speed_index + 1) % FALL_SPEED_SCALES.size()
	var scale_val = FALL_SPEED_SCALES[fall_speed_index]
	for child in get_children():
		if child is Creature:
			child.gravity_scale = scale_val
	_update_settings_buttons()
	_save_progress()

func _on_pause_toggled() -> void:
	if is_game_over or is_settings_open:
		return
	is_aiming = false
	is_paused = not is_paused
	get_tree().paused = is_paused
	pause_overlay.visible = is_paused

func _clamp_aim_x(raw_x: float) -> float:
	var r = Creature.RADII[current_level]
	return clamp(raw_x, WALL_LEFT + r + 8.0, WALL_RIGHT - r - 8.0)

func _process(delta: float) -> void:
	_update_free_pearls_button()
	
	if is_game_over or is_paused or is_settings_open:
		return
	
	aim_x = _clamp_aim_x(aim_x)
	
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
	if is_game_over or is_paused or is_settings_open:
		return
		
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos = get_global_mouse_position()
		if event.pressed:
			if pos.y < PLAY_AREA_TOP or pos.y > PLAY_AREA_BOTTOM:
				return
			if is_lightning_mode:
				_try_strike_lightning(pos)
			elif can_drop:
				is_aiming = true
				aim_x = _clamp_aim_x(pos.x)
		else:
			if is_aiming and can_drop:
				is_aiming = false
				_drop_creature()
	elif event is InputEventMouseMotion and is_aiming and can_drop:
		aim_x = _clamp_aim_x(get_global_mouse_position().x)

func _draw() -> void:
	_draw_aquarium_glass()
	
	var danger_alpha = 0.25 if danger_timer == 0.0 else 0.9
	draw_dashed_line(
		Vector2(WALL_LEFT + 14.0, DANGER_Y),
		Vector2(WALL_RIGHT - 14.0, DANGER_Y),
		Color(1.0, 0.3, 0.3, danger_alpha),
		4.0,
		18.0
	)
	
	var next_pos = Vector2(930, 120)
	draw_circle(next_pos, 72, Color(0.08, 0.32, 0.52, 0.35))
	draw_arc(next_pos, 72, 0, TAU, 36, Color(0.45, 0.88, 1.0, 0.65), 3.5)
	draw_arc(next_pos, 64, -2.5, -1.2, 16, Color(1.0, 1.0, 1.0, 0.35), 3.0)
	_draw_creature_preview(next_pos, next_level, min(Creature.RADII[next_level], 55))
	
	if can_drop and not is_game_over and not is_lightning_mode:
		if is_aiming:
			draw_dashed_line(Vector2(aim_x, SPAWN_Y), Vector2(aim_x, WALL_BOTTOM - 8.0), Color(0.85, 0.97, 1.0, 0.4), 3.0, 14.0)
		var r = Creature.RADII[current_level]
		_draw_creature_preview(Vector2(aim_x, SPAWN_Y), current_level, r)

	var evo_y = 1770.0
	var count = Creature.RADII.size()
	var step = 840.0 / float(count)
	for i in range(count):
		var ex = WALL_LEFT + step * (i + 0.5)
		var icon_r = lerpf(15.0, 26.0, float(i) / float(count - 1))
		_draw_creature_preview(Vector2(ex, evo_y), i, icon_r)

func _draw_aquarium_glass() -> void:
	var tank_rect = Rect2(WALL_LEFT, WALL_TOP, WALL_RIGHT - WALL_LEFT, WALL_BOTTOM - WALL_TOP)
	draw_rect(tank_rect, Color(0.06, 0.28, 0.46, 0.18), true)
	
	var wall_pts = PackedVector2Array([
		Vector2(WALL_LEFT, WALL_TOP),
		Vector2(WALL_LEFT, WALL_BOTTOM),
		Vector2(WALL_RIGHT, WALL_BOTTOM),
		Vector2(WALL_RIGHT, WALL_TOP)
	])
	draw_polyline(wall_pts, Color(0.25, 0.8, 1.0, 0.16), 18.0, true)
	draw_polyline(wall_pts, Color(0.45, 0.88, 1.0, 0.55), 7.0, true)
	draw_polyline(wall_pts, Color(0.85, 0.98, 1.0, 0.75), 2.5, true)
	
	draw_line(Vector2(WALL_LEFT - 4.0, WALL_BOTTOM + 6.0), Vector2(WALL_RIGHT + 4.0, WALL_BOTTOM + 6.0), Color(0.2, 0.65, 0.9, 0.45), 10.0)
	draw_line(Vector2(WALL_LEFT + 14.0, WALL_TOP + 60.0), Vector2(WALL_LEFT + 14.0, WALL_BOTTOM - 90.0), Color(0.85, 0.98, 1.0, 0.18), 5.0)
	draw_line(Vector2(WALL_LEFT + 26.0, WALL_TOP + 120.0), Vector2(WALL_LEFT + 26.0, WALL_TOP + 420.0), Color(1.0, 1.0, 1.0, 0.12), 3.0)
	draw_line(Vector2(WALL_RIGHT - 14.0, WALL_TOP + 90.0), Vector2(WALL_RIGHT - 14.0, WALL_BOTTOM - 140.0), Color(0.85, 0.98, 1.0, 0.12), 4.0)
	draw_circle(Vector2(WALL_LEFT, WALL_TOP), 6.0, Color(0.7, 0.95, 1.0, 0.75))
	draw_circle(Vector2(WALL_RIGHT, WALL_TOP), 6.0, Color(0.7, 0.95, 1.0, 0.75))

func _drop_creature() -> void:
	can_drop = false
	_spawn_creature(Vector2(aim_x, SPAWN_Y), current_level)
	sfx.play_drop()
	
	await get_tree().create_timer(0.4).timeout
	if not is_game_over:
		current_level = next_level
		next_level = randi_range(0, 3)
		aim_x = _clamp_aim_x(aim_x)
		can_drop = true

func _spawn_creature(pos: Vector2, lvl: int) -> void:
	var c = CREATURE_SCENE.instantiate()
	c.level = lvl
	c.gravity_scale = FALL_SPEED_SCALES[fall_speed_index]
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
		is_new_record = true
		best_score_label.text = "Рекорд: " + str(best_score)
		need_save = true
		
	var earned_pearls = PEARL_REWARDS[next_lvl]
	if earned_pearls > 0:
		pearls += earned_pearls
		pearls_label.text = "Жемчуг: " + str(pearls)
		_update_booster_buttons()
		need_save = true
		
	if need_save:
		_save_progress()
		
	_spawn_creature(pos, next_lvl)
	_spawn_merge_effects(pos, next_lvl, pts)
	sfx.play_merge(next_lvl)

# --- МЕХАНИКА БУСТЕРОВ, РЕКЛАМЫ И ЭКОНОМИКИ ---

func _spend_pearls(amount: int) -> bool:
	if pearls < amount:
		return false
	pearls -= amount
	pearls_label.text = "Жемчуг: " + str(pearls)
	_save_progress()
	return true

func _update_free_pearls_button() -> void:
	var now = Time.get_ticks_msec() / 1000.0
	while not ad_pearls_timestamps.is_empty() and now - ad_pearls_timestamps[0] >= AD_PEARLS_WINDOW:
		ad_pearls_timestamps.pop_front()
		
	if ad_pearls_timestamps.size() >= AD_PEARLS_LIMIT:
		var wait_sec = int(ceil(AD_PEARLS_WINDOW - (now - ad_pearls_timestamps[0])))
		var mins = wait_sec / 60
		var secs = wait_sec % 60
		free_pearls_btn.text = "Через %d:%02d" % [mins, secs]
		free_pearls_btn.disabled = true
	else:
		var left = AD_PEARLS_LIMIT - ad_pearls_timestamps.size()
		free_pearls_btn.text = "+%d ж. (Реклама %d/%d)" % [AD_PEARLS_REWARD, left, AD_PEARLS_LIMIT]
		free_pearls_btn.disabled = is_game_over

func _on_free_pearls_pressed() -> void:
	if is_game_over or is_paused or is_settings_open or ad_pearls_timestamps.size() >= AD_PEARLS_LIMIT:
		return
	is_aiming = false
	AdsManager.show_rewarded(
		func():
			_grant_ad_pearls(AD_PEARLS_REWARD, "+%d ж." % AD_PEARLS_REWARD),
		func():
			_grant_ad_pearls(AD_PEARLS_FALLBACK, "Нет рекламы: +%d ж." % AD_PEARLS_FALLBACK)
	)

func _grant_ad_pearls(amount: int, msg: String) -> void:
	ad_pearls_timestamps.append(Time.get_ticks_msec() / 1000.0)
	pearls += amount
	pearls_label.text = "Жемчуг: " + str(pearls)
	_save_progress()
	_update_booster_buttons()
	_update_free_pearls_button()
	sfx.play_booster()
	_show_toast(msg)

func _show_toast(msg: String) -> void:
	var toast = Label.new()
	toast.text = msg
	toast.position = Vector2(140, 220)
	toast.size = Vector2(800, 60)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 34)
	toast.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	toast.add_theme_color_override("font_outline_color", Color(0.05, 0.12, 0.22))
	toast.add_theme_constant_override("outline_size", 6)
	$UI.add_child(toast)
	
	var tween = create_tween().set_parallel(true)
	tween.tween_property(toast, "position:y", toast.position.y - 50.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(toast, "modulate:a", 0.0, 1.4)
	tween.chain().tween_callback(toast.queue_free)

func _update_booster_buttons() -> void:
	if whirlpool_count > 0:
		whirlpool_btn.text = "Сеть (" + str(whirlpool_count) + ")"
		whirlpool_btn.disabled = is_game_over
	else:
		whirlpool_btn.text = "Сеть (+" + str(COST_WHIRLPOOL) + " ж.)"
		whirlpool_btn.disabled = is_game_over or pearls < COST_WHIRLPOOL

	if is_lightning_mode:
		lightning_btn.text = "Кликни шар!"
		lightning_btn.disabled = is_game_over
	elif lightning_count > 0:
		lightning_btn.text = "Молния (" + str(lightning_count) + ")"
		lightning_btn.disabled = is_game_over
	else:
		lightning_btn.text = "Молния (+" + str(COST_LIGHTNING) + " ж.)"
		lightning_btn.disabled = is_game_over or pearls < COST_LIGHTNING

	if geyser_count > 0:
		geyser_btn.text = "Гейзер (" + str(geyser_count) + ")"
		geyser_btn.disabled = is_game_over
	else:
		geyser_btn.text = "Гейзер (+" + str(COST_GEYSER) + " ж.)"
		geyser_btn.disabled = is_game_over or pearls < COST_GEYSER

func _on_whirlpool_pressed() -> void:
	if is_game_over or is_paused or is_settings_open:
		return
	is_aiming = false
	if whirlpool_count <= 0:
		if _spend_pearls(COST_WHIRLPOOL):
			whirlpool_count += 1
			sfx.play_booster()
			_update_booster_buttons()
		return
	
	var targets: Array[Creature] = []
	for child in get_children():
		if child is Creature and not child.is_merging and child.level <= 1:
			targets.append(child)
			
	if targets.is_empty():
		return
		
	whirlpool_count -= 1
	is_lightning_mode = false
	for c in targets:
		c.is_merging = true
		c.queue_free()
		
	sfx.play_booster()
	_update_booster_buttons()

func _on_lightning_pressed() -> void:
	if is_game_over or is_paused or is_settings_open:
		return
	is_aiming = false
	if lightning_count <= 0:
		if _spend_pearls(COST_LIGHTNING):
			lightning_count += 1
			sfx.play_booster()
			_update_booster_buttons()
		return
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
	if is_game_over or is_paused or is_settings_open:
		return
	is_aiming = false
	if geyser_count <= 0:
		if _spend_pearls(COST_GEYSER):
			geyser_count += 1
			sfx.play_booster()
			_update_booster_buttons()
		return
	geyser_count -= 1
	is_lightning_mode = false
	for child in get_children():
		if child is Creature:
			child.linear_velocity = Vector2(randf_range(-200.0, 200.0), randf_range(-750.0, -520.0))
	sfx.play_booster()
	_update_booster_buttons()

func _trigger_game_over() -> void:
	is_game_over = true
	is_aiming = false
	can_drop = false
	is_lightning_mode = false
	
	gameover_title.text = "НОВЫЙ РЕКОРД!" if is_new_record else "ИГРА ОКОНЧЕНА"
	gameover_stats.text = "Очки: %d\nРекорд: %d\nЖемчуг: %d" % [score, best_score, pearls]
	revive_button.text = "Продолжить (%d ж.)" % COST_REVIVE
	revive_button.disabled = pearls < COST_REVIVE
	gameover_overlay.visible = true
	
	sfx.play_game_over()
	_update_booster_buttons()

func _do_revive() -> void:
	for child in get_children():
		if child is Creature and child.global_position.y < DANGER_Y + 350.0:
			child.is_merging = true
			child.queue_free()
	is_game_over = false
	danger_timer = 0.0
	can_drop = true
	gameover_overlay.visible = false
	sfx.play_booster()
	_update_booster_buttons()

func _on_revive_pressed() -> void:
	if _spend_pearls(COST_REVIVE):
		_do_revive()

func _on_revive_ad_pressed() -> void:
	AdsManager.show_rewarded(_do_revive)

func _on_restart_pressed() -> void:
	get_tree().paused = false
	AdsManager.show_interstitial(func():
		get_tree().reload_current_scene()
	)

func _spawn_merge_effects(pos: Vector2, lvl: int, pts: int) -> void:
	var particles = CPUParticles2D.new()
	particles.global_position = pos
	particles.emitting = true
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.amount = 14
	particles.lifetime = 0.65
	particles.direction = Vector2(0, -1)
	particles.spread = 180.0
	particles.gravity = Vector2(0, -250)
	particles.initial_velocity_min = 90.0
	particles.initial_velocity_max = 220.0
	particles.scale_amount_min = 6.0
	particles.scale_amount_max = 14.0
	particles.color = Creature.COLORS[lvl].lightened(0.3)
	add_child(particles)
	get_tree().create_timer(1.0).timeout.connect(particles.queue_free)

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
		var size = Vector2(radius * 2.55, radius * 2.55)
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
		sfx.muted = config.get_value("settings", "muted", false)
		sfx.vibration_enabled = config.get_value("settings", "vibration", true)
		fall_speed_index = clamp(config.get_value("settings", "fall_speed", 1), 0, FALL_SPEED_SCALES.size() - 1)
	best_score_label.text = "Рекорд: " + str(best_score)
	pearls_label.text = "Жемчуг: " + str(pearls)

func _save_progress() -> void:
	var config = ConfigFile.new()
	config.set_value("player", "best_score", best_score)
	config.set_value("player", "pearls", pearls)
	config.set_value("settings", "muted", sfx.muted)
	config.set_value("settings", "vibration", sfx.vibration_enabled)
	config.set_value("settings", "fall_speed", fall_speed_index)
	config.save(SAVE_PATH)
