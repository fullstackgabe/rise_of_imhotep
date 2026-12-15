extends CanvasLayer
## Casinha embaixo do botão de som, só na partida: pausa e pergunta se quer voltar para a tela inicial
## (usuário 15/12; as configurações ficam só na tela inicial). Também abre com Esc, Tab ou Select/View.

const GOLD := Color(0.9, 0.75, 0.3)

var _btn: Button
var _modal: Control
var _stay: Button
var _cursor_mode := Input.MOUSE_MODE_HIDDEN

func _ready() -> void:
	layer = 45   ## acima do HUD, abaixo do botão de som
	process_mode = Node.PROCESS_MODE_ALWAYS
	_btn = Button.new()
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.size = Vector2(48, 48)
	_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_btn.offset_left = -60.0; _btn.offset_right = -12.0
	_btn.offset_top = 34.0;   _btn.offset_bottom = 82.0   ## embaixo do botão de som
	var over := Styles.flat(Color(0, 0, 0, 0.65), 24, 0)
	_btn.add_theme_stylebox_override("normal", Styles.flat(Color(0, 0, 0, 0.45), 24, 0))
	_btn.add_theme_stylebox_override("hover", over)
	_btn.add_theme_stylebox_override("pressed", over)
	_btn.draw.connect(func() -> void:
		var col := Color(1, 0.95, 0.8)
		_btn.draw_colored_polygon(PackedVector2Array([Vector2(24, 11), Vector2(38, 24), Vector2(10, 24)]), col)
		_btn.draw_rect(Rect2(14, 24, 20, 12), col)
		_btn.draw_rect(Rect2(21, 28, 6, 8), Color(0.15, 0.1, 0.05)))
	_btn.pressed.connect(_open.bind(false))
	add_child(_btn)

func _process(_delta: float) -> void:
	_btn.visible = not get_tree().paused   ## some na escolha de upgrade e no fim de jogo

## Em `_input`: no `_unhandled_input` a interface às vezes engolia o Tab (troca de foco).
func _input(event: InputEvent) -> void:
	var toggle: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_TAB]) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK)
	if _modal:
		if toggle or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close()
		elif get_viewport().gui_get_focus_owner() == null and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
			get_viewport().set_input_as_handled()
			_stay.grab_focus()
	elif toggle and not get_tree().paused:
		get_viewport().set_input_as_handled()
		_open(true)

## `by_keys`: aberto por teclado/controle já marca "Continuar jogando"; por mouse ou toque, nada marcado.
func _open(by_keys: bool) -> void:
	if _modal or get_tree().paused:
		return
	_cursor_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_modal = ColorRect.new()
	_modal.color = Color(0, 0, 0, 0.65)
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_modal)
	var box := Panel.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -280.0; box.offset_right = 280.0
	box.offset_top = -115.0;  box.offset_bottom = 115.0
	box.add_theme_stylebox_override("panel", Styles.bordered(Color(0.1, 0.07, 0.03), Color(0.5, 0.37, 0.12), 10, 3))
	_modal.add_child(box)
	_label(box, "Voltar para a tela inicial?", 30, 30, GOLD)
	_label(box, "Você vai perder o progresso desta partida.", 84, 18, Color(0.92, 0.86, 0.72))
	_stay = _button(box, "Continuar jogando", 30, Color(0.3, 0.21, 0.07), _close)
	var leave := _button(box, "Sair da partida", 290, Color(0.6, 0.15, 0.1), _leave)
	_stay.focus_neighbor_right = leave.get_path()
	leave.focus_neighbor_left = _stay.get_path()
	if by_keys:
		_stay.grab_focus()

func _label(parent: Node, text: String, y: float, font: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.position = Vector2(0, y)
	l.size = Vector2(560, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)

func _button(parent: Node, text: String, x: float, color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x, 144)
	b.size = Vector2(240, 56)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", Styles.flat(color, 6))
	b.add_theme_stylebox_override("hover", Styles.flat(color.lightened(0.15), 6))
	b.add_theme_stylebox_override("pressed", Styles.flat(color.darkened(0.2), 6))
	b.add_theme_stylebox_override("focus", Styles.bordered(Color.TRANSPARENT, Color.WHITE, 6, 3))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _close() -> void:
	_modal.queue_free()
	_modal = null
	get_tree().paused = false
	Input.mouse_mode = _cursor_mode

func _leave() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://title_screen.tscn")
