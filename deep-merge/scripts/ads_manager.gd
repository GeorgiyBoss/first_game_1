extends Node

# Переключи в false, когда подключишь реальный плагин AdMob (Poing Studios Godot AdMob)
const TEST_MODE: bool = true
const SIMULATE_NO_AD: bool = false # Поставь true, чтобы проверить выдачу +3 ж. без рекламы

# Пауза между полноэкранными роликами (в секундах)
const INTERSTITIAL_COOLDOWN: float = 120.0

var last_interstitial_time: float = -999.0
var _test_layer: CanvasLayer
var _banner_panel: Panel

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if TEST_MODE:
		_setup_test_layer()

func _setup_test_layer() -> void:
	_test_layer = CanvasLayer.new()
	_test_layer.layer = 100
	add_child(_test_layer)

# --- 1. БАННЕР (внизу экрана) ---
func show_banner() -> void:
	if TEST_MODE:
		if _banner_panel == null:
			_banner_panel = Panel.new()
			_banner_panel.size = Vector2(1080, 110)
			_banner_panel.position = Vector2(0, 1810)
			var style = StyleBoxFlat.new()
			style.bg_color = Color(0.05, 0.08, 0.12, 0.92)
			style.border_color = Color(0.3, 0.7, 1.0, 0.4)
			style.border_width_top = 2
			_banner_panel.add_theme_stylebox_override("panel", style)
			
			var lbl = Label.new()
			lbl.text = "[ ТЕСТОВЫЙ БАННЕР ADMOB ]"
			lbl.size = _banner_panel.size
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 26)
			lbl.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0, 0.7))
			_banner_panel.add_child(lbl)
			_test_layer.add_child(_banner_panel)
		_banner_panel.visible = true
		return
	
	# Сюда позже вставляется вызов реального AdMob Banner

func hide_banner() -> void:
	if TEST_MODE and _banner_panel != null:
		_banner_panel.visible = false

# --- 2. ПОЛНОЭКРАННАЯ РЕКЛАМА (Interstitial) ---
func show_interstitial(on_closed: Callable) -> void:
	var now = Time.get_ticks_msec() / 1000.0
	if now - last_interstitial_time < INTERSTITIAL_COOLDOWN:
		on_closed.call()
		return
		
	last_interstitial_time = now
	if TEST_MODE:
		_show_test_fullscreen("ПОЛНОЭКРАННАЯ РЕКЛАМА\n(Interstitial)", 2.0, on_closed)
		return
		
	# Сюда позже вставляется вызов реального AdMob Interstitial
	on_closed.call()

# --- 3. РЕКЛАМА ЗА НАГРАДУ (Rewarded) ---
func show_rewarded(on_rewarded: Callable, on_unavailable: Callable = Callable()) -> void:
	if TEST_MODE:
		if SIMULATE_NO_AD:
			if on_unavailable.is_valid():
				on_unavailable.call()
			return
		_show_test_fullscreen("ВИДЕО ЗА НАГРАДУ\n(Rewarded Ad)", 2.5, on_rewarded)
		return
		
	# Сюда позже вставляется вызов реального AdMob Rewarded
	if on_unavailable.is_valid():
		on_unavailable.call()

func _show_test_fullscreen(title: String, duration: float, callback: Callable) -> void:
	var bg = ColorRect.new()
	bg.color = Color(0.02, 0.04, 0.08, 0.96)
	bg.size = Vector2(1080, 2600)
	_test_layer.add_child(bg)
	
	var lbl = Label.new()
	lbl.text = title + "\n\nЗакроется через %.1f сек..." % duration
	lbl.position = Vector2(40, 750)
	lbl.size = Vector2(1000, 300)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 42)
	bg.add_child(lbl)
	
	await get_tree().create_timer(duration).timeout
	bg.queue_free()
	callback.call()
