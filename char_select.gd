extends Node2D

# Lista de personagens disponíveis para seleção.
const CHARS := [
	{ "id": "rick",   "name": "Jack Harlow",  "desc": "Veio pelo ouro.\nFicou pela briga.", "sand_from": Vector2(40, 300), "oasis": true, "hero_dx": -30.0, "color": Color(0.3, 0.55, 1.0) },
	{ "id": "evelyn", "name": "Nadia Farouk",  "desc": "Leu o aviso na tumba.\nEntrou mesmo assim.", "sand_from": Vector2(40, 300), "hero_dx": 0.0, "color": Color(1.0, 0.25, 0.25) },
]

var _selected_index := -1  # personagem destacado; -1 = nenhum (nada vem pré-selecionado, usuário 16/12)
var _starting       := false
var _pictures       := []  # imagem de cada cartão (escurece no que não está escolhido)
var _panel_styles   := []  # StyleBoxFlat de cada painel, para atualizar a borda

func _ready() -> void:
	Sfx.play_music("music_menu")   ## continua do título sem reiniciar
	_build_ui()
	_update_selection()

# --- Construção da interface ---

func _build_ui() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_add_background()
	_add_title()
	_add_character_panels()
	_add_hint_label()
	_add_back_button()
	_add_confirm_button()

func _add_background() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.01)
	add_child(bg)
	Styles.fit_menu(self, bg)

func _add_title() -> void:
	var lbl := Label.new()
	lbl.text               = "ESCOLHER PERSONAGEM"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size               = Vector2(1280, 70)
	lbl.position           = Vector2(0, 26)
	lbl.add_theme_font_size_override("font_size", 44)
	lbl.add_theme_color_override("font_color", Color(0.9, 0.75, 0.3))
	lbl.add_theme_color_override("font_outline_color", Color("3a1a0c"))
	lbl.add_theme_constant_override("outline_size", 8)
	add_child(lbl)

func _add_character_panels() -> void:
	# Posiciona os painéis lado a lado, centrados na tela
	var positions := [Vector2(300, 140), Vector2(660, 140)]
	for i in CHARS.size():
		_create_panel(i, positions[i])

func _add_hint_label() -> void:
	var lbl := Label.new()
	lbl.text                 = "Escolha seu personagem"   ## sem instrução de tecla (usuário 16/12)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size                 = Vector2(1280, 36)
	lbl.position             = Vector2(0, 94)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(0.65, 0.55, 0.38))
	add_child(lbl)


## Setinha de voltar ao título (usuário 15/12); Esc faz o mesmo.
func _add_back_button() -> void:
	var back := Styles.back_button(_go_back)
	back.position.y = 29.0   ## na linha do título
	add_child(back)

var _confirm_btn: Button
var _confirm_tw: Tween

## Botão Iniciar no estilo dos botões da tela inicial. Sempre à vista; desativado e apagado até
## escolher alguém (usuário 16/12), aí acende suave.
func _add_confirm_button() -> void:
	var btn := Button.new()
	btn.text = "INICIAR"
	btn.size = Vector2(300, 66)
	btn.position = CONFIRM_POS
	btn.pivot_offset = btn.size / 2.0
	btn.focus_mode = Control.FOCUS_NONE   ## Enter já confirma pelo _unhandled_input
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 23)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxTexture.new()
		sb.texture = load("res://backgrounds/button_%s.png" % ("normal" if state == "disabled" else state))
		if state == "pressed":
			sb.content_margin_top = 4.0
		btn.add_theme_stylebox_override(state, sb)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(c, Color("ffe9a8"))
	btn.add_theme_color_override("font_color", Color("f3cd74"))
	btn.add_theme_color_override("font_disabled_color", Color("b09a6a"))
	btn.add_theme_color_override("font_outline_color", Color("1a0d07"))
	btn.add_theme_constant_override("outline_size", 6)
	btn.pressed.connect(_start_game)
	btn.disabled = true
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	btn.modulate = DIM
	add_child(btn)
	_confirm_btn = btn

const CONFIRM_POS := Vector2(490, 612)
const DIM := Color(0.7, 0.7, 0.7, 0.75)

func _update_confirm() -> void:
	if _confirm_btn == null or _selected_index < 0 or not _confirm_btn.disabled:
		return
	_confirm_btn.disabled = false
	_confirm_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_confirm_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_confirm_tw.tween_property(_confirm_btn, "modulate", Color.WHITE, 0.2)

func _go_back() -> void:
	get_tree().change_scene_to_file("res://title_screen.tscn")

# Cria o painel visual de um personagem (sprite + nome + descrição).
func _create_panel(idx: int, pos: Vector2) -> void:
	var data: Dictionary = CHARS[idx]

	# Container do painel com borda
	var border_color := Color(0.4, 0.3, 0.1)
	var panel_sty    := Styles.bordered(Color(0.12, 0.08, 0.04), border_color, 8, 3)
	var panel        := Panel.new()
	panel.size     = CARD
	panel.position = pos
	panel.add_theme_stylebox_override("panel", panel_sty)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND   ## mãozinha, igual aos botões do menu (usuário 16/12)
	add_child(panel)

	_add_picture(panel, data)
	_add_label(panel, data["name"], 324, 26, data["color"])
	_add_label(panel, data["desc"], 366, 18, Color(0.85, 0.76, 0.6))

	## Só clique/toque (ou teclas/controle para o lado) marca; passar o mouse não (usuário 16/12).
	## Quem inicia é o botão Iniciar, Enter ou controle.
	panel.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_select(idx))

	# Guarda o style para poder atualizar a borda ao selecionar
	_panel_styles.append(panel_sty)

## Personagem em pixels nítidos sobre o deserto da tela inicial (usuário 16/12: antes pequeno e borrado, no preto).
const CARD      := Vector2(320, 440)
const PIC       := Rect2(6, 6, 308, 304)   ## imagem dentro do cartão
const HERO_K    := 4.0
const FEET_Y    := 256.0                   ## pé do personagem, na imagem

func _add_picture(panel: Control, data: Dictionary) -> void:
	var pic := Control.new()
	pic.position = PIC.position
	pic.size = PIC.size
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(pic)
	_pictures.append(pic)
	var oasis: bool = data.get("oasis", false)
	## Jack num oásis com coqueiros, Nadia nas pirâmides: os dois cartões não ficam repetidos (usuário 16/12)
	_add_ground(pic, data["sand_from"])
	if oasis:
		_add_sprite_at(pic, "res://props/oasis_card.png", PROP_K, LAKE_POS)
	else:
		_add_pyramid(pic)
		for part in ["buried", "sand"]:   ## granada meio enterrada, como na partida
			_add_sprite_at(pic, "res://props/grenade_%s.png" % part, GRENADE_K, GRENADE_POS)
	var tex: Texture2D = load("res://characters/%s/south.png" % data["id"])
	var used := tex.get_image().get_used_rect()
	var middle := PIC.size.x / 2.0 + float(data.get("hero_dx", 0.0))
	var shadow := Polygon2D.new()
	shadow.color = Color8(101, 50, 17, 102)   ## mesmo tom das sombras da partida
	shadow.polygon = PackedVector2Array([Vector2(-60, -6), Vector2(-36, -12), Vector2(84, -12), Vector2(102, -6),
		Vector2(102, 0), Vector2(84, 6), Vector2(-36, 6), Vector2(-60, 0)])
	shadow.position = Vector2(middle, FEET_Y)
	shadow.scale = Vector2.ONE * HERO_K / 6.0
	pic.add_child(shadow)
	var hero := _sprite(pic, tex, HERO_K)
	hero.position = Vector2(middle - used.get_center().x * HERO_K, FEET_Y - used.end.y * HERO_K).round()
	if oasis:
		_add_palms(pic)

## Os dois cartões no mesmo estilo (usuário 17/12): céu com o sol e dunas ao longe (artes do título),
## chão com a areia da partida e o cenário na proporção da partida (jogador ×2 → aqui ×4), cortado pela moldura.
## Jack: lago e coqueiro (×2,5 na partida → ×5). Nadia: pirâmide do título ao fundo e granada na areia (usuário 22/12).
func _add_ground(pic: Control, sand_from: Vector2) -> void:
	for layer in ["sky", "dunes_far"]:
		var bg := _sprite(pic, load("res://backgrounds/title_%s.png" % layer), SKY_K)
		bg.region_enabled = true
		bg.region_rect = Rect2(SKY_FROM, PIC.size / SKY_K)
	var sand := _sprite(pic, load("res://tiles/sand.png"), SAND_K)
	sand.region_enabled = true
	sand.region_rect = Rect2(sand_from, Vector2(PIC.size.x, PIC.size.y - GROUND_Y) / SAND_K)
	sand.position.y = GROUND_Y

func _add_sprite_at(pic: Control, path: String, k: float, pos: Vector2) -> Sprite2D:
	var s := _sprite(pic, load(path), k)
	s.position = pos
	return s

## Uma das pirâmides do título, no mesmo pixel do céu, com a base um pouco abaixo do horizonte.
func _add_pyramid(pic: Control) -> void:
	var pyr := _add_sprite_at(pic, "res://backgrounds/title_pyramids.png", SKY_K, PYR_POS)
	pyr.region_enabled = true
	pyr.region_rect = PYR_FROM

## Coqueiro na frente, de pé fora do quadro: só tronco e copa aparecem.
func _add_palms(pic: Control) -> void:
	for p in PALMS:
		var palm := _sprite(pic, load("res://props/palm.png"), PROP_K)
		palm.position = p[0]
		palm.flip_h = p[1]

const PROP_K   := 5.0
const SKY_K    := 3.0                ## sol menor que o do título
const SKY_FROM := Vector2(208, 70)   ## sol no alto à direita
const SAND_K   := 6.0                ## areia da partida ×3 com o jogador ×2
const GROUND_Y := 145.0
const LAKE_POS := Vector2(75, 27)
const PYR_FROM := Rect2(391, 72, 89, 57)   ## recorte em title_pyramids.png
const PYR_POS  := Vector2(-88, 5)
const GRENADE_K   := 1.15
const GRENADE_POS := Vector2(224, 180)
const PALMS := [   ## [posição, espelhado]
	[Vector2(-160, -111), false],
]

func _sprite(parent: Node, tex: Texture2D, k: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.scale = Vector2.ONE * k
	parent.add_child(s)
	return s

func _add_label(panel: Control, text: String, y: float, font_size: int, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(0, y)
	lbl.size = Vector2(CARD.x, 0)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	panel.add_child(lbl)

# --- Seleção por teclado e controle ---

## Por quadro, não por evento: o analógico manda vários eventos e a seleção ficaria piscando.
func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_left"):
		_select(CHARS.size() - 1 if _selected_index < 0 else (_selected_index - 1 + CHARS.size()) % CHARS.size())
	elif Input.is_action_just_pressed("ui_right"):
		_select((_selected_index + 1) % CHARS.size())

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and _selected_index >= 0:
		_start_game()
	elif event.is_action_pressed("ui_cancel"):
		_go_back()

func _select(idx: int) -> void:
	if idx != _selected_index:
		pass   ## som ao trocar de personagem removido (usuário 14/12: "tá ruim")
	_selected_index = idx
	_update_selection()
	_update_confirm()

# Destaca o painel selecionado com borda dourada.
func _update_selection() -> void:
	for i in _panel_styles.size():
		## sem escolha, os dois aparecem normais; escolhido um, o outro escurece
		_pictures[i].modulate = Color.WHITE if (i == _selected_index or _selected_index < 0) else Color(0.55, 0.5, 0.5)
		var sty: StyleBoxFlat = _panel_styles[i]
		if i == _selected_index:
			sty.border_color        = Color(0.9, 0.75, 0.2)
			sty.border_width_top    = 4
			sty.border_width_bottom = 4
			sty.border_width_left   = 4
			sty.border_width_right  = 4
		else:
			sty.border_color        = Color(0.4, 0.3, 0.1)
			sty.border_width_top    = 3
			sty.border_width_bottom = 3
			sty.border_width_left   = 3
			sty.border_width_right  = 3

func _start_game() -> void:
	if _starting or _selected_index < 0:
		return
	_starting = true
	## (clique removido junto com o da seleção, 14/12)
	PlayerStats.reset()
	PlayerStats.selected_character = CHARS[_selected_index]["id"]
	## Montar o mundo trava alguns instantes: mostra "Carregando…" antes (usuário 16/12)
	_show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://main.tscn")

func _show_loading() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.01, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)
	var lbl := Label.new()
	lbl.text = "Carregando..."
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.add_theme_font_size_override("font_size", 42)
	lbl.add_theme_color_override("font_color", Color(0.9, 0.75, 0.3))
	lbl.add_theme_color_override("font_outline_color", Color("1a0d07"))
	lbl.add_theme_constant_override("outline_size", 6)
	bg.add_child(lbl)
