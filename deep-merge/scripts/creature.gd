extends RigidBody2D
class_name Creature

signal merged(pos: Vector2, next_level: int)

@export var level: int = 0
var is_merging: bool = false
var age: float = 0.0

# Радиусы и цвета для всех 11 уровней (от Планктона до Кита)
const RADII = [28, 38, 50, 64, 80, 98, 118, 140, 165, 192, 220]
const COLORS = [
	Color("#40E0D0"), # 0: Планктон
	Color("#FF99B6"), # 1: Креветка
	Color("#FF7F27"), # 2: Неоновая рыбка
	Color("#FFD700"), # 3: Рыба-фугу
	Color("#B266FF"), # 4: Морская звезда
	Color("#33CCFF"), # 5: Медуза
	Color("#2ECC71"), # 6: Удильщик
	Color("#E91E63"), # 7: Осьминог
	Color("#00BFA5"), # 8: Черепаха
	Color("#3F51B5"), # 9: Скат Манта
	Color("#E0F7FA")  # 10: Хрустальный Кит
]

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

func _process(delta: float) -> void:
	age += delta
	
func _ready() -> void:
	# Создаем уникальную форму для каждого шара, чтобы они не меняли размер друг другу
	var circle = CircleShape2D.new()
	circle.radius = RADII[level]
	collision_shape.shape = circle
	
	# Подключаем сигнал столкновения
	body_entered.connect(_on_body_entered)
	queue_redraw()

func _draw() -> void:
	# Временная графика: цветной круг с легкой обводкой
	var r = RADII[level]
	draw_circle(Vector2.ZERO, r, COLORS[level])
	draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color.WHITE, 3.0)

func _on_body_entered(body: Node) -> void:
	if is_merging:
		return
	if body is Creature and not body.is_merging:
		if body.level == level and level < RADII.size() - 1:
			# Слияние запускает только один объект (у кого ID меньше), чтобы не было дублей
			if get_instance_id() < body.get_instance_id():
				is_merging = true
				body.is_merging = true
				var mid_pos = (global_position + body.global_position) * 0.5
				merged.emit(mid_pos, level + 1)
				body.queue_free()
				queue_free()
