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

const CONFIRM_DIM := Color(0.7, 0.7, 0.7, 0.75)

## Botão de confirmar uma escolha (Iniciar, Selecionar), igual aos da tela inicial: nasce apagado e
## desativado; `light_confirm` acende quando algo é escolhido. Sem foco: Enter/controle é da tela.
static func confirm_button(text: String, on_pressed: Callable, size := Vector2(300, 66), font_size := 23) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = size
	btn.size = btn.custom_minimum_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", font_size)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxTexture.new()
		sb.texture = load("res://backgrounds/button_%s.png" % ("normal" if state == "disabled" else state))
		sb.set_texture_margin_all(12)   ## moldura do mesmo grosso em qualquer tamanho
		if state == "pressed":
			sb.content_margin_top = 4.0
		btn.add_theme_stylebox_override(state, sb)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(c, Color("ffe9a8"))
	btn.add_theme_color_override("font_color", Color("f3cd74"))
	btn.add_theme_color_override("font_disabled_color", Color("b09a6a"))
	btn.add_theme_color_override("font_outline_color", Color("1a0d07"))
	btn.add_theme_constant_override("outline_size", 6)
	btn.pressed.connect(on_pressed)
	light_confirm(btn, false)
	return btn

static func light_confirm(btn: Button, on: bool) -> void:
	if on and not btn.disabled:
		return   ## já aceso
	if btn.has_meta("tw"):
		btn.get_meta("tw").kill()   ## escolha muito rápida: não deixa acender depois de apagado
	btn.disabled = not on
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
	btn.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE   ## apagado, o clique passa para a carta
	if on:
		var tw := btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color.WHITE, 0.2)
		btn.set_meta("tw", tw)
	else:
		btn.modulate = CONFIRM_DIM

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
