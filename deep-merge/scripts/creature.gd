extends RigidBody2D
class_name Creature

signal merged(pos: Vector2, next_level: int)

@export var level: int = 0
var is_merging: bool = false
var age: float = 0.0
var visual_scale: Vector2 = Vector2.ONE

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
@onready var sprite: Sprite2D = $Sprite2D

var base_sprite_scale: Vector2 = Vector2.ONE
var has_sprite: bool = false

func _process(delta: float) -> void:
	age += delta
	if not has_sprite and visual_scale != Vector2.ONE:
		queue_redraw()

func _ready() -> void:
	var r = RADII[level]
	var circle = CircleShape2D.new()
	circle.radius = r
	collision_shape.shape = circle
	body_entered.connect(_on_body_entered)

	# Пробуем загрузить спрайт res://assets/creatures/0.png ... 10.png
	var path = "res://assets/creatures/%d.png" % level
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		sprite.texture = tex
		var max_side = max(tex.get_width(), tex.get_height())
		# Масштабируем картинку ровно под диаметр коллайдера (+5% запаса на мягкие края)
		var s = (r * 2.1) / max_side
		base_sprite_scale = Vector2(s, s)
		has_sprite = true
		
		# Пружинистая анимация для спрайта
		sprite.scale = base_sprite_scale * 0.3
		var tween = create_tween()
		tween.tween_property(sprite, "scale", base_sprite_scale * Vector2(1.15, 0.85), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(sprite, "scale", base_sprite_scale, 0.15).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else:
		# Запасная анимация для цветного круга
		visual_scale = Vector2(0.3, 0.3)
		var tween = create_tween()
		tween.tween_property(self, "visual_scale", Vector2(1.15, 0.85), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "visual_scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _draw() -> void:
	if has_sprite:
		return
	draw_set_transform(Vector2.ZERO, 0.0, visual_scale)
	var r = RADII[level]
	draw_circle(Vector2.ZERO, r, COLORS[level])
	draw_circle(Vector2(-r * 0.28, -r * 0.28), r * 0.22, Color(1, 1, 1, 0.35))
	draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color(1, 1, 1, 0.7), 2.5)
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
