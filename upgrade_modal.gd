extends CanvasLayer

var _level := 1

# --- Cores de tema de cada carta ---
const SPEED_COLOR := Color(0.35, 0.62, 1.00, 1)
const FORCE_COLOR := Color(1.00, 0.55, 0.18, 1)
const RES_COLOR   := Color(0.25, 0.82, 0.38, 1)
const FIRE_COLOR  := Color(0.72, 0.30, 1.00, 1)
const VALUE_COLOR := Color(1.0, 0.95, 0.82)
const REGEN_COLOR := Color(0.95, 0.22, 0.25, 1)

const CARDS := ["SpeedCard", "ForceCard", "FireCard", "ResCard", "RegenCard"]   ## mesma ordem de `_confirm`

# --- Estilo das cartas ---

func _make_card_style(accent: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = accent.darkened(0.68)
	s.border_color = accent
	s.border_width_left   = 2
	s.border_width_top    = 2
	s.border_width_right  = 2
	s.border_width_bottom = 2
	s.corner_radius_top_left     = 8
	s.corner_radius_top_right    = 8
	s.corner_radius_bottom_right = 8
	s.corner_radius_bottom_left  = 8
	s.content_margin_left   = 8
	s.content_margin_right  = 8
	s.content_margin_top    = 20
	s.content_margin_bottom = 24
	return s

func _apply_card_theme(idx: int, accent: Color) -> void:
	var card := _cards[idx]
	var normal := _make_card_style(accent)
	var picked := normal.duplicate() as StyleBoxFlat
	picked.set_border_width_all(4)
	picked.bg_color = accent.darkened(0.5)
	_styles.append([normal, picked])
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for n in card.find_children("*", "Control", true, false):
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE   ## a carta inteira recebe o clique
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			## o botão é pequeno: em volta dele (TOUCH_PAD) o toque também vale, se a carta já está escolhida
			if _selected == idx and _btns[idx].get_global_rect().grow(TOUCH_PAD).has_point(card.get_global_transform() * event.position):
				_confirm()
			else:
				_select(idx))

## Selecionar na cor da própria carta (usuário 22/12); apagado = só um fundo escuro.
func _tint_button(btn: Button, accent: Color) -> void:
	btn.add_theme_stylebox_override("normal",   Styles.flat(accent.darkened(0.25), 8, 6))
	btn.add_theme_stylebox_override("hover",    Styles.flat(accent.darkened(0.1), 8, 6))
	btn.add_theme_stylebox_override("pressed",  Styles.flat(accent.darkened(0.4), 8, 6))
	btn.add_theme_stylebox_override("disabled", Styles.flat(Color(0, 0, 0, 0.22), 8, 6))
	## texto discreto: sem contorno, claro só quando aceso
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(c, VALUE_COLOR)
	btn.add_theme_color_override("font_disabled_color", Color(accent.lightened(0.4), 0.6))
	btn.add_theme_constant_override("outline_size", 0)

# --- Escolha: igual à dos personagens (usuário 22/12): clique, toque ou setas/controle marcam a carta;
# o Selecionar da própria carta, Enter ou o confirmar do controle aplicam. Nada vem marcado. ---

const TOUCH_PAD     := 16.0
const NOT_PICKED    := Color(0.55, 0.5, 0.5)

var _cards: Array[Control] = []
var _styles := []       ## [normal, escolhida] de cada carta
var _selected := -1     ## -1 = nenhuma
var _btns: Array[Button] = []

func _select(idx: int) -> void:
	_selected = idx
	for i in _cards.size():
		_cards[i].add_theme_stylebox_override("panel", _styles[i][1 if i == idx else 0])
		_cards[i].modulate = Color.WHITE if (idx < 0 or i == idx) else NOT_PICKED
		Styles.light_confirm(_btns[i], i == idx)

## Por quadro, não por evento: o analógico manda vários eventos e a escolha ficaria piscando.
func _process(_delta: float) -> void:
	if not visible:
		return
	var n := _cards.size()
	if Input.is_action_just_pressed("ui_left"):
		_select(n - 1 if _selected < 0 else (_selected - 1 + n) % n)
	elif Input.is_action_just_pressed("ui_right"):
		_select((_selected + 1) % n)

func _input(event: InputEvent) -> void:
	if visible and _selected >= 0 and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_confirm()

func _confirm() -> void:
	if not visible or _selected < 0:
		return
	[_take_speed, _take_force, _take_fire_rate, _take_res, _take_regen][_selected].call()

# --- Ciclo de vida ---

## Espaço depois de cada parte da carta: nome e bônus juntos, o resto separado em blocos.
const GAPS := {"Icon": 10.0, "Name": 2.0, "Bonus": 10.0, "Desc": 12.0, "Value": 18.0}

func _ready() -> void:
	## faixa única com o que veio de graça no nível (usuário 22/12: soltos no fundo ficavam feios)
	var strip := Styles.flat(Color(1, 1, 1, 0.06), 8, 8)
	strip.content_margin_left = 20
	strip.content_margin_right = 20
	get_node("Control/Panel/Margin/VBox/Header/Box").add_theme_stylebox_override("panel", strip)
	add_to_group("upgrade_modal")
	visible = false

	# Ícones pixel art (gerados pelo PixelLab)
	_card_icon("SpeedCard").texture  = load("res://icons/icon_speed.png")
	_card_icon("ForceCard").texture  = load("res://icons/icon_force.png")
	_card_icon("ResCard").texture    = load("res://icons/icon_resistance.png")
	_card_icon("FireCard").texture   = load("res://icons/icon_fire_rate.png")
	_card_icon("RegenCard").texture  = load("res://icons/icon_regen.png")

	_scale_icon("FireCard", 1.3)
	_scale_icon("ForceCard", 0.8)

	## largura fixa e centralizadas
	var cards: HBoxContainer = get_node("Control/Panel/Margin/VBox/Cards")
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in cards.get_children():
		c.size_flags_horizontal = Control.SIZE_FILL
		c.custom_minimum_size.x = 200.0

	# Temas de cor por carta
	var colors := [SPEED_COLOR, FORCE_COLOR, FIRE_COLOR, RES_COLOR, REGEN_COLOR]
	for i in CARDS.size():
		_cards.append(cards.get_node(CARDS[i]))
		_apply_card_theme(i, colors[i])
		var arrow: Control = _cards[i].get_node("VBox/Value/Arrow")
		arrow.draw.connect(_draw_arrow.bind(arrow))
		## um Selecionar em cada carta; só o da escolhida acende (usuário 22/12)
		var btn := Styles.confirm_button("Selecionar", _confirm, Vector2(152, 44), 17)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_tint_button(btn, colors[i])
		var box := _cards[i].get_node("VBox")
		box.add_child(btn)
		for after in GAPS:
			var gap := Control.new()
			gap.custom_minimum_size.y = GAPS[after]
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.get_node(after).add_sibling(gap)
		_btns.append(btn)

func _card_icon(card_name: String) -> TextureRect:
	return get_node("Control/Panel/Margin/VBox/Cards/" + card_name + "/VBox/Icon")

## Muda só o desenho: o espaço de 64×64 fica igual, então os textos das cartas continuam alinhados.
## Num filho, porque o VBox devolve a escala dos próprios filhos para 1.
func _scale_icon(card_name: String, k: float) -> void:
	var slot := _card_icon(card_name)
	var art := TextureRect.new()
	art.texture = slot.texture
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = slot.custom_minimum_size
	art.pivot_offset = art.size / 2.0
	art.scale = Vector2.ONE * k
	slot.texture = null
	slot.add_child(art)

## Linha "antes → depois". A seta é desenhada: a fonte do jogo não tem "→" (na web sairia um quadradinho).
func _set_value(card_name: String, before: String, after: String) -> void:
	var row := get_node("Control/Panel/Margin/VBox/Cards/" + card_name + "/VBox/Value")
	row.get_node("Before").text = before
	row.get_node("After").text = after

func _draw_arrow(arrow: Control) -> void:
	var y := roundf(arrow.size.y / 2.0) + 1.0
	arrow.draw_line(Vector2(0, y), Vector2(11, y), VALUE_COLOR, 2.0)
	arrow.draw_colored_polygon(PackedVector2Array([Vector2(9, y - 5), Vector2(16, y), Vector2(9, y + 5)]), VALUE_COLOR)

func _card_bonus(card_name: String) -> Label:
	return get_node("Control/Panel/Margin/VBox/Cards/" + card_name + "/VBox/Bonus")

## "antes → depois" de cada carta (usuário 22/12). O depois sai das próprias funções de upgrade,
## aplicadas e desfeitas, para nunca divergir do que a carta faz.
func _show_values() -> void:
	var st := PlayerStats
	var speed := st.speed
	var dmg := st.bullet_dmg
	var res := st.resistance
	var fire := st.fire_rate
	var hp := st.regen_hp
	var rate := st.regen_rate
	st.upgrade_speed(_level)
	st.upgrade_force(_level)
	st.upgrade_resistance(_level)
	st.upgrade_fire_rate(_level)
	st.upgrade_regen(_level)
	_set_value("SpeedCard", "%.0f" % [speed], "%.0f" % [st.speed])
	_set_value("ForceCard", "%d" % [dmg], "%d" % [st.bullet_dmg])
	_set_value("ResCard", "%d" % [res], "%d" % [st.resistance])
	var places := 2 if st.fire_rate >= 0.1 else 3
	_set_value("FireCard", _num(fire, places, true) + "s", _num(st.fire_rate, places, true) + "s")
	_set_value("RegenCard", "%d em %ss" % [hp, _num(rate, 1)], "%d em %ss" % [st.regen_hp, _num(st.regen_rate, 1)])
	st.speed = speed
	st.bullet_dmg = dmg
	st.resistance = res
	st.fire_rate = fire
	st.regen_hp = hp
	st.regen_rate = rate

## Número com vírgula; `fixed` mantém as casas (0,20), senão tira o ",0" que sobra.
func _num(v: float, places: int, fixed := false) -> String:
	var t := String.num(v, places).pad_decimals(places)
	return (t if fixed else t.trim_suffix(".0")).replace(".", ",")

func show_modal(level: int) -> void:
	_level = level
	get_node("Control/Panel/Margin/VBox/Header/LevelBadge").text = "NÍVEL %d" % level
	## o que já veio com o nível, cada ganho com a sua cor (usuário 22/12)
	var gains := get_node("Control/Panel/Margin/VBox/Header/Box/Gains")
	gains.get_node("Hp").text    = "+%d de vida máxima" % Balance.i("auto_hp")
	gains.get_node("Speed").text = "+%d de velocidade" % Balance.i("auto_speed")
	gains.get_node("Regen").text = "+%d de cura" % Balance.i("auto_regen")
	var t := PlayerStats.tier(level)
	_card_bonus("SpeedCard").text = "+%d de velocidade" % Balance.i("up_speed", t)
	_card_bonus("ForceCard").text = "+%d de dano por bala" % Balance.i("up_force", t)
	_card_bonus("ResCard").text   = "+%d defesa, +%d vida" % [Balance.i("up_res", t), Balance.i("up_res_hp", t)]
	_card_bonus("FireCard").text  = "-%d%% de tempo entre tiros" % Balance.i("up_fire", t)
	_card_bonus("RegenCard").text = "+%d cura, -%d%% de espera" % [Balance.i("up_regen", t), Balance.i("up_regen_cut", t)]
	_show_values()
	_select(-1)
	visible = true
	get_tree().paused = true
	Sfx.pause_music(true)   ## sem música enquanto escolhe a melhoria (usuário 14/12)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

# --- Aplicar cada carta ---

func _take_speed() -> void:
	PlayerStats.upgrade_speed(_level)
	_close()

func _take_force() -> void:
	PlayerStats.upgrade_force(_level)
	_close()

func _take_res() -> void:
	PlayerStats.upgrade_resistance(_level)
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.add_max_hp(Balance.i("up_res_hp", PlayerStats.tier(_level)))
	_close()

func _take_fire_rate() -> void:
	PlayerStats.upgrade_fire_rate(_level)
	_close()

func _take_regen() -> void:
	PlayerStats.upgrade_regen(_level)
	_close()

func _close() -> void:
	visible = false
	get_tree().paused = false
	Sfx.pause_music(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.open_next_upgrade()   ## subiu mais de um nível de uma vez
