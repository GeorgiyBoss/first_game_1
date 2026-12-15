extends Node2D

const CREATURE_SCENE = preload("res://scenes/creature.tscn")

const SPAWN_Y = 350.0
const WALL_LEFT = 120.0
const WALL_RIGHT = 960.0
#const MIN_X = 160.0
#const MAX_X = 920.0

var current_level: int = 0
var can_drop: bool = true
var aim_x: float = 540.0

func _ready() -> void:
	_pick_next_creature()

func _process(_delta: float) -> void:
	var r = Creature.RADII[current_level]
	aim_x = clamp(get_global_mouse_position().x, WALL_LEFT + r + 8.0, WALL_RIGHT - r - 8.0)
	queue_redraw()
	
func _input(event: InputEvent) -> void:
	if not can_drop:
		return
	# Сброс по клику мыши или отпусканию пальца на экране
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drop_creature()

func _draw() -> void:
	# Рисуем видимые стенки аквариума
	draw_rect(Rect2(120, 450, 840, 1130), Color(0.2, 0.7, 1.0, 0.3), false, 6.0)
	
	if can_drop:
		# Пунктирная линия прицела и превью текущего шара
		draw_line(Vector2(aim_x, SPAWN_Y), Vector2(aim_x, 1580), Color(1, 1, 1, 0.25), 3.0)
		var r = Creature.RADII[current_level]
		draw_circle(Vector2(aim_x, SPAWN_Y), r, Creature.COLORS[current_level])

func _drop_creature() -> void:
	can_drop = false
	_spawn_creature(Vector2(aim_x, SPAWN_Y), current_level)
	
	# Короткая пауза перед следующим броском
	await get_tree().create_timer(0.4).timeout
	_pick_next_creature()
	can_drop = true

func _spawn_creature(pos: Vector2, lvl: int) -> void:
	var c = CREATURE_SCENE.instantiate()
	c.level = lvl
	c.global_position = pos
	c.merged.connect(_on_creature_merged)
	call_deferred("add_child", c)

func _on_creature_merged(pos: Vector2, next_level: int) -> void:
	_spawn_creature(pos, next_level)

func _pick_next_creature() -> void:
	# Выпадают только первые 4 уровня (от Планктона до Фугу)
	current_level = randi_range(0, 3)
