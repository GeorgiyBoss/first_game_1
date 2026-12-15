extends Node2D

const CREATURE_SCENE = preload("res://scenes/creature.tscn")

const SPAWN_Y = 350.0
const WALL_LEFT = 120.0
const WALL_RIGHT = 960.0
const DANGER_Y = 500.0 # Линия переполнения

const POINTS = [2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048]

var current_level: int = 0
var next_level: int = 0
var score: int = 0
var can_drop: bool = true
var is_game_over: bool = false
var aim_x: float = 540.0
var danger_timer: float = 0.0

@onready var score_label: Label = $UI/ScoreLabel
@onready var restart_button: Button = $UI/RestartButton

func _ready() -> void:
	restart_button.pressed.connect(_on_restart_pressed)
	current_level = randi_range(0, 3)
	next_level = randi_range(0, 3)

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

func _input(event: InputEvent) -> void:
	if not can_drop or is_game_over:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drop_creature()

func _draw() -> void:
	# Стенки аквариума
	draw_rect(Rect2(120, 450, 840, 1130), Color(0.2, 0.7, 1.0, 0.3), false, 6.0)
	
	# Линия опасности (становится ярче, если шар лежит выше неё)
	var danger_alpha = 0.2 if danger_timer == 0.0 else 0.85
	draw_line(Vector2(WALL_LEFT, DANGER_Y), Vector2(WALL_RIGHT, DANGER_Y), Color(1.0, 0.25, 0.25, danger_alpha), 4.0)
	
	# Превью следующего шара в правом верхнем углу
	var next_pos = Vector2(930, 120)
	draw_circle(next_pos, 70, Color(0.2, 0.7, 1.0, 0.15))
	draw_arc(next_pos, 70, 0, TAU, 32, Color(0.4, 0.85, 1.0, 0.5), 3.0)
	draw_circle(next_pos, min(Creature.RADII[next_level], 55), Creature.COLORS[next_level])
	
	if can_drop and not is_game_over:
		draw_line(Vector2(aim_x, SPAWN_Y), Vector2(aim_x, 1580), Color(1, 1, 1, 0.25), 3.0)
		var r = Creature.RADII[current_level]
		draw_circle(Vector2(aim_x, SPAWN_Y), r, Creature.COLORS[current_level])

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
	score += POINTS[next_lvl]
	score_label.text = "Очки: " + str(score)
	_spawn_creature(pos, next_lvl)

func _trigger_game_over() -> void:
	is_game_over = true
	can_drop = false
	restart_button.visible = true

func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()
