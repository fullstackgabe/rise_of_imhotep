extends Node2D

const BG_SCALE := 3.6     # faixas de 480×200 px × 3.6: altura exata de 720
const VIEW_W   := 1280.0 / BG_SCALE   # largura visível em px da arte (~356)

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
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Sfx.play_music("music_menu")   ## música calma de menu; a partida troca para "music"
	_add_background()
	_add_title()
	_add_start_button()

func _process(delta: float) -> void:
	_t += delta
	for l in _layers:
		var s: Sprite2D = l[0]
		var w := float(s.texture.get_width())
		## Rolagem suave: a região anda em px inteiros da arte e o resto (fração) vira um
		## deslocamento do sprite em px de tela. Antes só a região andava, de 3,6 em 3,6 px
		## de tela, e nas velocidades baixas parecia travando (usuário, 14/12/2026).
		var off := fmod(_t * float(l[1]), w)
		var whole := floorf(off)
		s.region_rect.position.x = whole
		s.position.x = -roundf((off - whole) * BG_SCALE)

func _add_background() -> void:
	for d in LAYERS:
		var tex := load("res://backgrounds/%s.png" % d[0]) as Texture2D
		if tex == null:
			continue
		var s := Sprite2D.new()
		s.texture        = tex
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.scale          = Vector2(BG_SCALE, BG_SCALE)
		s.centered       = false
		s.region_enabled = true
		s.region_rect    = Rect2(0, 0, ceilf(VIEW_W) + 1.0, tex.get_height())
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
	add_child(title)

	var sub := Label.new()
	sub.text                   = "Quanto tempo você aguenta?"
	sub.horizontal_alignment   = HORIZONTAL_ALIGNMENT_CENTER
	sub.size                   = Vector2(1280, 40)
	sub.position               = Vector2(0, 280)
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
	add_child(sub)

func _add_start_button() -> void:
	var btn := Button.new()
	btn.text     = "INICIAR JOGO"
	btn.size     = Vector2(220, 60)
	btn.position = Vector2(530, 400)
	btn.add_theme_font_size_override("font_size", 28)
	Styles.gold_button(btn, Color(0.7, 0.5, 0.1), Color(0.9, 0.65, 0.15))
	btn.pressed.connect(_go_to_char_select)
	add_child(btn)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_go_to_char_select()

func _go_to_char_select() -> void:
	pass   ## sem clique no Iniciar Jogo (usuário 14/12)
	get_tree().change_scene_to_file("res://char_select.tscn")
