extends Node
## Autoload `Gamepad`: controle (Nintendo, PlayStation, Xbox) detectado sozinho, inclusive ligado no meio
## do jogo (usuário 15/12). Direcional/analógico esquerdo andam e escolhem; confirmar é o botão da DIREITA
## (A no Nintendo, ○ no PlayStation, B no Xbox), também Start; o de BAIXO volta.

const CONFIRM  := JOY_BUTTON_B   # o Godot chama de B o botão da direita em qualquer controle
const CANCEL   := JOY_BUTTON_A
const DEADZONE := 0.25

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_set_button("ui_accept", CONFIRM)
	_set_button("ui_accept", JOY_BUTTON_START)
	_set_button("ui_cancel", CANCEL)
	## WASD também navega nos menus (escolher personagem, botões), além das setas (usuário 16/12)
	for pair in [["ui_up", KEY_W], ["ui_down", KEY_S], ["ui_left", KEY_A], ["ui_right", KEY_D]]:
		var k := InputEventKey.new()
		k.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], k)
	Input.joy_connection_changed.connect(_on_connection)

func _set_button(action: String, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = -1   ## qualquer controle
	e.button_index = button
	InputMap.action_add_event(action, e)

func is_present() -> bool:
	return not Input.get_connected_joypads().is_empty()

## Analógico esquerdo de qualquer controle ligado (o direcional já entra pelas ações ui_*).
func stick() -> Vector2:
	for id in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if v.length() > DEADZONE:
			return v
	return Vector2.ZERO

func _on_connection(_id: int, connected: bool) -> void:
	_notice("Controle conectado" if connected else "Controle desconectado")

func _notice(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size = Vector2(300, 40)
	lbl.position = Vector2(490, 650)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_stylebox_override("normal", Styles.flat(Color(0, 0, 0, 0.7), 6, 8))
	layer.add_child(lbl)
	add_child(layer)
	await get_tree().create_timer(2.0).timeout
	layer.queue_free()
