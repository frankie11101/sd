extends CanvasLayer

enum Page { HIDDEN, MENU, LOAD }

@export var root: Control
@export var menu: Control
@export var load_view: SaveSlotsView

@export_group("Options")
@export var load_option: CanvasItem
@export var quit_option: CanvasItem
## Optional arrow/frame nodes shown next to the selected option.
@export var load_marker: CanvasItem
@export var quit_marker: CanvasItem
@export var selected_color := Color(1.0, 0.85, 0.4)
@export var normal_color := Color.WHITE
@export_range(0.0, 1.0) var disabled_alpha := 0.3

@export_group("Timing")
@export var fade_time := 1.2
## Ignore input for a moment after it appears, so a button held during the kill can't pick an option.
@export var input_guard_ms := 800

var _page := Page.HIDDEN
var _selected := 0 # 0 = Load Game, 1 = Quit Game
var _has_saves := false
var _opened_at := 0
var _tween: Tween


#func _ready() -> void:
	#process_mode = Node.PROCESS_MODE_ALWAYS
	#root.hide()
	#load_view.hide()
	#SaveManager.about_to_load.connect(_on_loading)


func show_death() -> void:
	if _page != Page.HIDDEN:
		return
	DialogueManager.lock()
	InteractPrompt.set_shown(false)

	_has_saves = SaveManager.any_save()
	_selected = 0 if _has_saves else 1
	_show_menu()

	root.modulate.a = 0.0
	root.show()
	_opened_at = Time.get_ticks_msec()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(root, "modulate:a", 1.0, fade_time)


func _on_loading() -> void:
	_page = Page.HIDDEN
	root.hide()


func _show_menu() -> void:
	_page = Page.MENU
	load_view.hide()
	menu.show()
	_refresh_menu()


func _refresh_menu() -> void:
	_style(load_option, load_marker, _selected == 0, _has_saves)
	_style(quit_option, quit_marker, _selected == 1, true)


func _style(option: CanvasItem, marker: CanvasItem, selected: bool, enabled: bool) -> void:
	option.modulate = selected_color if selected else normal_color
	if not enabled:
		option.modulate.a = disabled_alpha
	if marker:
		marker.visible = selected and enabled


func _choose() -> void:
	if _selected == 0:
		if not _has_saves:
			return
		_page = Page.LOAD
		menu.hide()
		load_view.opened()
		load_view.show()
	else:
		get_tree().quit()


func _process(_delta: float) -> void:
	if _page == Page.HIDDEN or Time.get_ticks_msec() - _opened_at < input_guard_ms:
		return

	if _page == Page.MENU:
		if (Input.is_action_just_pressed("ui_up") or Input.is_action_just_pressed("ui_down")) and _has_saves:
			_selected = 1 - _selected
			_refresh_menu()
		elif Input.is_action_just_pressed("interact"):
			_choose()
	else:
		if Input.is_action_just_pressed("jump"):
			_show_menu()
		elif Input.is_action_just_pressed("interact"):
			load_view.accept()
		elif Input.is_action_just_pressed("ui_left"):
			load_view.navigate(Vector2i.LEFT)
		elif Input.is_action_just_pressed("ui_right"):
			load_view.navigate(Vector2i.RIGHT)
		elif Input.is_action_just_pressed("ui_up"):
			load_view.navigate(Vector2i.UP)
		elif Input.is_action_just_pressed("ui_down"):
			load_view.navigate(Vector2i.DOWN)
