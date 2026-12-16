extends Node

# Если true — даже на Android будет показываться наша тестовая заглушка вместо AdMob
const FORCE_TEST_UI: bool = false
const SIMULATE_NO_AD: bool = false # Только для теста выдачи +3 ж. на ПК

# Пауза между полноэкранными роликами (в секундах)
const INTERSTITIAL_COOLDOWN: float = 120.0

# Официальные ТЕСТОВЫЕ ID блоков Google AdMob (перед релизом заменить на боевые!)
const BANNER_ID: String = "ca-app-pub-3940256099942544/6300978111"
const INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

var _use_real_admob: bool = false
var _is_initialized: bool = false
var _pending_show_banner: bool = false
var last_interstitial_time: float = -999.0

# Объекты реального AdMob
var _ad_view: AdView
var _interstitial_ad: InterstitialAd
var _rewarded_ad: RewardedAd
var _interstitial_callback: Callable
var _rewarded_callback: Callable

# Тестовый слой для ПК
var _test_layer: CanvasLayer
var _banner_panel: Panel

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_use_real_admob = (OS.get_name() == "Android") and not FORCE_TEST_UI
	
	if _use_real_admob:
		var init_listener := OnInitializationCompleteListener.new()
		init_listener.on_initialization_complete = func(_status) -> void:
			_is_initialized = true
			_load_interstitial()
			_load_rewarded()
			if _pending_show_banner:
				_pending_show_banner = false
				show_banner()
		MobileAds.initialize(init_listener)
	else:
		_setup_test_layer()

func _setup_test_layer() -> void:
	_test_layer = CanvasLayer.new()
	_test_layer.layer = 100
	add_child(_test_layer)

# --- 1. БАННЕР (внизу экрана) ---
func show_banner() -> void:
	if not _use_real_admob:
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
	
	if not _is_initialized:
		_pending_show_banner = true
		return
	
	if _ad_view == null:
		_ad_view = AdView.new(BANNER_ID, AdSize.BANNER, AdPosition.BOTTOM)
		_ad_view.load_ad(AdRequest.new())
	else:
		_ad_view.show()

func hide_banner() -> void:
	if not _use_real_admob:
		if _banner_panel != null:
			_banner_panel.visible = false
		return
	_pending_show_banner = false
	if _ad_view != null:
		_ad_view.hide()

# --- 2. ПОЛНОЭКРАННАЯ РЕКЛАМА (Interstitial) ---
func _load_interstitial() -> void:
	if not _is_initialized:
		return
	var load_cb = InterstitialAdLoadCallback.new()
	load_cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_interstitial_ad = ad
		var fs_cb = FullScreenContentCallback.new()
		fs_cb.on_ad_dismissed_full_screen_content = func() -> void:
			_interstitial_ad = null
			_load_interstitial()
			if _interstitial_callback.is_valid():
				var cb = _interstitial_callback
				_interstitial_callback = Callable()
				cb.call()
		fs_cb.on_ad_failed_to_show_full_screen_content = func(_err) -> void:
			_interstitial_ad = null
			_load_interstitial()
			if _interstitial_callback.is_valid():
				var cb = _interstitial_callback
				_interstitial_callback = Callable()
				cb.call()
		_interstitial_ad.full_screen_content_callback = fs_cb
	load_cb.on_ad_failed_to_load = func(_err) -> void:
		_interstitial_ad = null
	InterstitialAdLoader.new().load(INTERSTITIAL_ID, AdRequest.new(), load_cb)

func show_interstitial(on_closed: Callable) -> void:
	var now = Time.get_ticks_msec() / 1000.0
	if now - last_interstitial_time < INTERSTITIAL_COOLDOWN:
		on_closed.call()
		return
		
	last_interstitial_time = now
	if not _use_real_admob:
		_show_test_fullscreen("ПОЛНОЭКРАННАЯ РЕКЛАМА\n(Interstitial)", 2.0, on_closed)
		return
		
	if _is_initialized and _interstitial_ad != null:
		_interstitial_callback = on_closed
		_interstitial_ad.show()
	else:
		_load_interstitial()
		on_closed.call()

# --- 3. РЕКЛАМА ЗА НАГРАДУ (Rewarded) ---
func _load_rewarded() -> void:
	if not _is_initialized:
		return
	var load_cb = RewardedAdLoadCallback.new()
	load_cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_rewarded_ad = ad
		var fs_cb = FullScreenContentCallback.new()
		fs_cb.on_ad_dismissed_full_screen_content = func() -> void:
			_rewarded_ad = null
			_load_rewarded()
		fs_cb.on_ad_failed_to_show_full_screen_content = func(_err) -> void:
			_rewarded_ad = null
			_load_rewarded()
		_rewarded_ad.full_screen_content_callback = fs_cb
	load_cb.on_ad_failed_to_load = func(_err) -> void:
		_rewarded_ad = null
	RewardedAdLoader.new().load(REWARDED_ID, AdRequest.new(), load_cb)

func show_rewarded(on_rewarded: Callable, on_unavailable: Callable = Callable()) -> void:
	if not _use_real_admob:
		if SIMULATE_NO_AD:
			if on_unavailable.is_valid():
				on_unavailable.call()
			return
		_show_test_fullscreen("ВИДЕО ЗА НАГРАДУ\n(Rewarded Ad)", 2.5, on_rewarded)
		return
		
	if _is_initialized and _rewarded_ad != null:
		_rewarded_callback = on_rewarded
		var listener = OnUserEarnedRewardListener.new()
		listener.on_user_earned_reward = func(_rewarded_item) -> void:
			if _rewarded_callback.is_valid():
				var cb = _rewarded_callback
				_rewarded_callback = Callable()
				cb.call()
		_rewarded_ad.show(listener)
	else:
		_load_rewarded()
		if on_unavailable.is_valid():
			on_unavailable.call()

# Имитация рекламного ролика для тестов на ПК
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
