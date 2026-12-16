# Funções estáticas para criar estilos de UI.
# Use isto em vez de criar StyleBoxFlat manualmente em cada cena.
class_name Styles

# Cria um painel com cor de fundo e cantos arredondados.
static func flat(color: Color, radius := 6, padding := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_content_margin_all(padding)
	s.corner_radius_top_left     = radius
	s.corner_radius_top_right    = radius
	s.corner_radius_bottom_left  = radius
	s.corner_radius_bottom_right = radius
	return s

# Cria um painel com borda colorida além do fundo.
static func bordered(bg: Color, border: Color, radius := 8, border_px := 3) -> StyleBoxFlat:
	var s := flat(bg, radius)
	s.border_color        = border
	s.border_width_top    = border_px
	s.border_width_bottom = border_px
	s.border_width_left   = border_px
	s.border_width_right  = border_px
	return s

# Aplica estilo dourado de hover em um Button já existente.
static func gold_button(btn: Button, normal: Color, hover: Color) -> void:
	btn.add_theme_stylebox_override("normal", flat(normal, 6))
	btn.add_theme_stylebox_override("hover",  flat(hover,  6))
	btn.add_theme_color_override("font_color", Color(0.05, 0.03, 0.01))

# Setinha de voltar, sem moldura (usuário 16/12), com a ponta em x = 90, a margem dos textos das
# configurações. A área de toque (64×64) é maior que o desenho. Sem foco: setas e Enter continuam na tela.
static func back_button(on_pressed: Callable) -> Button:
	const GOLD := Color(0.9, 0.75, 0.3)
	var btn := Button.new()
	btn.size       = Vector2(64, 64)
	btn.position   = Vector2(70, 24)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([
		Vector2(20, 32), Vector2(32, 21), Vector2(32, 29), Vector2(46, 29),
		Vector2(46, 35), Vector2(32, 35), Vector2(32, 43)])
	arrow.color = GOLD
	btn.add_child(arrow)
	btn.mouse_entered.connect(func() -> void: arrow.color = GOLD.lightened(0.5))
	btn.mouse_exited.connect(func() -> void: arrow.color = GOLD)
	btn.pressed.connect(on_pressed)
	return btn

## Telas de menu são desenhadas em 1280×720. Com o jogo ocupando a tela toda (aspect expand, sem borda
## preta), a área visível pode ser mais larga ou mais alta: centraliza a tela e estica o fundo.
static func fit_menu(screen: Node2D, bg: ColorRect = null) -> void:
	screen.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   ## no lugar já no primeiro quadro
	var fit := func() -> void:
		var view := screen.get_viewport_rect().size
		screen.position = ((view - Vector2(1280, 720)) / 2.0).round()
		if bg:
			bg.position = -screen.position
			bg.size = view
	screen.get_viewport().size_changed.connect(fit)
	screen.tree_exiting.connect(func() -> void: screen.get_viewport().size_changed.disconnect(fit))
	fit.call()
