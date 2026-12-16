extends Node2D

const ART_H := 200.0      # altura das faixas do fundo em px da arte
var _bg_scale := 3.6      # a faixa cobre a altura da tela (720 → 3,6)

## Fundo em camadas que se repetem sozinhas na horizontal (tools/title_layers.py desenha
## tudo com x módulo a largura, então não há emenda) e rolam sempre para a esquerda, cada
## uma numa velocidade (parallax). Céu e sol ficam parados. Substituiu em 14/12/2026 o
## egypt_landscape.png que ia e voltava (a imagem tinha morros nas bordas e não emendava).
## [arquivo, velocidade em px da arte por segundo] — usuário: 40% ficou lento demais, pediu mais rápido → ~70% da 1ª versão
const LAYERS := [
	["title_sky", 0.0],
	["title_clouds", 1.4],
	["title_pyramids", 2.8],
	["title_dunes_far", 4.2],
	["title_dunes_near", 7.7],
	["title_hills", 12.6],
]

var _layers: Array = []   # [Sprite2D, velocidade]
var _t := 0.0

func _ready() -> void:
	## a interpolação da física (ligada para a partida) atrasava o fundo em relação ao recorte: piscava e pulava (usuário 16/12)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Sfx.play_music("music_menu")   ## música calma de menu; a partida troca para "music"
	Styles.fit_menu(self)
	_add_background()
	get_viewport().size_changed.connect(_fit_background)
	_fit_background()
	_process(0.0)   ## fundo no lugar já no primeiro quadro (em tela larga saía deslocado, usuário 16/12)
	_add_title()
	_add_start_button()

func _process(delta: float) -> void:
	_t += delta
	for l in _layers:
		var s: Sprite2D = l[0]
		var w := float(s.texture.get_width())
		## Anda em px inteiros da TELA: assim o desenho todo desliza junto, sem colunas mudando de largura.
		s.region_rect.position.x = roundf(fmod(_t * float(l[1]), w) * _bg_scale) / _bg_scale
		s.position = -position

## O fundo cobre a tela toda, de qualquer formato.
func _fit_background() -> void:
	var view := get_viewport_rect().size
	_bg_scale = view.y / ART_H
	for l in _layers:
		var s: Sprite2D = l[0]
		s.scale = Vector2(_bg_scale, _bg_scale)
		s.region_rect.size.x = ceilf(view.x / _bg_scale) + 1.0

func _add_background() -> void:
	for d in LAYERS:
		var tex := load("res://backgrounds/%s.png" % d[0]) as Texture2D
		if tex == null:
			continue
		var s := Sprite2D.new()
		s.texture        = tex
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.centered       = false
		s.region_enabled = true
		s.region_rect    = Rect2(0, 0, 1, tex.get_height())
		add_child(s)
		_layers.append([s, d[1]])

func _add_title() -> void:
	var title := Label.new()
	title.text                     = "HORDAS DO DESERTO"
	title.horizontal_alignment     = HORIZONTAL_ALIGNMENT_CENTER
	title.size                     = Vector2(1280, 100)
	title.position                 = Vector2(0, 180)
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color",        Color(0.9, 0.75, 0.3))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_color_override("font_outline_color", Color("3a1a0c"))
	title.add_theme_constant_override("outline_size", 8)   ## destaca das pirâmides
	title.add_theme_constant_override("shadow_outline_size", 8)
	add_child(title)

	var sub := Label.new()
	sub.text                   = "Você abriu a tumba. Agora aguente."
	sub.horizontal_alignment   = HORIZONTAL_ALIGNMENT_CENTER
	sub.size                   = Vector2(1280, 40)
	sub.position               = Vector2(0, 280)
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color.WHITE)   ## branco (usuário 16/12)
	## contorno: sem ele a frase some quando as pirâmides passam atrás (usuário 15/12)
	sub.add_theme_color_override("font_outline_color", Color(0.2, 0.08, 0.04))
	sub.add_theme_constant_override("outline_size", 8)
	add_child(sub)

var _start_btn: Button

## Nada vem selecionado (usuário 15/12): a primeira seta/direcional marca "Iniciar jogo"; Enter ou
## confirmar sem nada marcado já inicia.
func _unhandled_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() != null:
		return
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()
		_start_btn.grab_focus()
	elif event.is_action_pressed("ui_accept"):
		_go_to_char_select()

func _add_start_button() -> void:
	var start := _menu_button("INICIAR JOGO", 400, _go_to_char_select)
	var config := _menu_button("CONFIGURAÇÕES", 480, _go_to_settings)
	for side in [SIDE_TOP, SIDE_BOTTOM]:   ## sem pai Control o Godot não acha o vizinho sozinho
		start.set_focus_neighbor(side, start.get_path_to(config))
		config.set_focus_neighbor(side, config.get_path_to(start))
	_start_btn = start

func _menu_button(text: String, y: float, action: Callable) -> Button:
	var btn := Button.new()
	btn.text     = text
	btn.size     = Vector2(300, 66)   ## tamanho exato da arte (tools/menu_button.py)
	btn.position = Vector2(490, y)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 23)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxTexture.new()
		sb.texture = load("res://backgrounds/button_%s.png" % ("hover" if state == "focus" else state))
		if state == "pressed":
			sb.content_margin_top = 4.0   ## o texto afunda junto
		btn.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(c, Color("ffe9a8") if c != "font_color" else Color("f3cd74"))
	btn.add_theme_color_override("font_outline_color", Color("1a0d07"))
	btn.add_theme_constant_override("outline_size", 6)
	btn.pressed.connect(action)
	add_child(btn)
	return btn

func _go_to_settings() -> void:
	get_tree().change_scene_to_file("res://settings_screen.tscn")

func _go_to_char_select() -> void:
	get_tree().change_scene_to_file("res://char_select.tscn")
