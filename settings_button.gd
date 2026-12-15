extends CanvasLayer
## Engrenagem embaixo do botão de som, só na partida: pausa e abre as configurações por cima do jogo; ao
## fechar, o que mudou já vale (usuário 15/12: "na hora de testar ajustar as variáveis até ficar perfeito").
## Também abre com Esc, Tab ou Select/View do controle.

var _screen: Node2D
var _before := {}
var _cursor_mode := Input.MOUSE_MODE_HIDDEN

func _ready() -> void:
	layer = 45   ## acima do HUD, abaixo do botão de som
	process_mode = Node.PROCESS_MODE_ALWAYS
	var b := Button.new()
	b.name = "Gear"
	b.focus_mode = Control.FOCUS_NONE   ## (sem tooltip: com ele aberto, o 1º Esc só fechava a dica)
	b.size = Vector2(48, 48)
	b.position = Vector2(1220, 394)
	var sb := Styles.flat(Color(0, 0, 0, 0.45), 24, 0)
	var over := Styles.flat(Color(0, 0, 0, 0.65), 24, 0)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", over)
	b.add_theme_stylebox_override("pressed", over)
	b.draw.connect(func() -> void:
		var c := Vector2(24, 24)
		var col := Color(1, 0.95, 0.8)
		for k in 8:
			var d := Vector2.from_angle(TAU * k / 8.0)
			b.draw_line(c + d * 8.0, c + d * 14.0, col, 5.0)
		b.draw_arc(c, 7.5, 0.0, TAU, 24, col, 5.0))
	b.pressed.connect(open)
	add_child(b)

## Em `_input`: no `_unhandled_input` a interface às vezes engolia o Tab (troca de foco).
func _input(event: InputEvent) -> void:
	if _screen or get_tree().paused:
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_TAB]
	var pad: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK
	if key or pad:
		get_viewport().set_input_as_handled()
		open()

func open() -> void:
	if _screen or get_tree().paused:
		return   ## escolhendo upgrade ou fim de jogo
	_before = Balance.snapshot()
	_cursor_mode = Input.mouse_mode
	get_tree().paused = true
	_screen = preload("res://settings_screen.gd").new()
	_screen.closed.connect(_on_closed)
	add_child(_screen)

func _on_closed() -> void:
	_screen.queue_free()
	_screen = null
	get_tree().paused = false
	Input.mouse_mode = _cursor_mode
	_apply()

## Leva as mudanças para a partida em andamento. Atributo inicial soma só a diferença, para não perder
## as cartas já escolhidas.
func _apply() -> void:
	for key in ["speed", "bullet_dmg", "resistance", "regen_hp"]:
		PlayerStats.set(key, PlayerStats.get(key) + Balance.f(key) - _before[key])
	PlayerStats.regen_rate *= Balance.f("regen_rate") / _before["regen_rate"]
	PlayerStats.fire_rate  *= _before["shots"] / Balance.f("shots")
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.change_max_hp(Balance.i("hp") - int(_before["hp"]))
	var wm = get_tree().get_first_node_in_group("wave_manager")
	if wm:
		wm.apply_balance(_before)
