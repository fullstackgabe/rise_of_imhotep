extends CanvasLayer

var _level := 1

# --- Cores de tema de cada carta ---
const SPEED_COLOR := Color(0.35, 0.62, 1.00, 1)
const FORCE_COLOR := Color(1.00, 0.55, 0.18, 1)
const RES_COLOR   := Color(0.25, 0.82, 0.38, 1)
const FIRE_COLOR  := Color(0.72, 0.30, 1.00, 1)
const REGEN_COLOR := Color(0.15, 0.85, 0.70, 1)

# --- Estilo das cartas e botões ---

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
	s.content_margin_left   = 16
	s.content_margin_right  = 16
	s.content_margin_top    = 16
	s.content_margin_bottom = 16
	return s

func _make_btn_style(color: Color, darken := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color.darkened(darken)
	s.corner_radius_top_left     = 5
	s.corner_radius_top_right    = 5
	s.corner_radius_bottom_right = 5
	s.corner_radius_bottom_left  = 5
	s.content_margin_left   = 8
	s.content_margin_right  = 8
	s.content_margin_top    = 7
	s.content_margin_bottom = 7
	return s

func _apply_card_theme(card_name: String, accent: Color) -> void:
	var card := get_node("Control/Panel/Margin/VBox/Cards/" + card_name)
	card.add_theme_stylebox_override("panel", _make_card_style(accent))
	var btn: Button = card.get_node("VBox/Btn")
	btn.add_theme_stylebox_override("normal",  _make_btn_style(accent))
	btn.add_theme_stylebox_override("hover",   _make_btn_style(accent, -0.18))
	btn.add_theme_stylebox_override("pressed", _make_btn_style(accent, 0.22))
	btn.add_theme_color_override("font_color", Color.WHITE)
	## carta escolhida no controle/teclado: botão com moldura branca e carta com borda clara
	btn.add_theme_stylebox_override("focus", Styles.bordered(Color(0, 0, 0, 0), Color.WHITE, 5, 3))
	var normal: StyleBox = card.get_theme_stylebox("panel")
	var focused := normal.duplicate() as StyleBoxFlat
	focused.border_color = Color.WHITE
	focused.bg_color = accent.darkened(0.5)
	btn.focus_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", focused))
	btn.focus_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", normal))

# --- Ciclo de vida ---

func _ready() -> void:
	add_to_group("upgrade_modal")
	visible = false

	# Ícones pixel art (gerados pelo PixelLab)
	_card_icon("SpeedCard").texture  = load("res://icons/icon_speed.png")
	_card_icon("ForceCard").texture  = load("res://icons/icon_force.png")
	_card_icon("ResCard").texture    = load("res://icons/icon_resistance.png")
	_card_icon("FireCard").texture   = load("res://icons/icon_fire_rate.png")
	_card_icon("RegenCard").texture  = load("res://icons/icon_regen.png")

	## largura fixa e centralizadas: quando sobram poucas cartas elas não esticam
	var cards: HBoxContainer = get_node("Control/Panel/Margin/VBox/Cards")
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in cards.get_children():
		c.size_flags_horizontal = Control.SIZE_FILL
		c.custom_minimum_size.x = 200.0

	# Temas de cor por carta
	_apply_card_theme("SpeedCard", SPEED_COLOR)
	_apply_card_theme("ForceCard", FORCE_COLOR)
	_apply_card_theme("ResCard",   RES_COLOR)
	_apply_card_theme("FireCard",  FIRE_COLOR)
	_apply_card_theme("RegenCard", REGEN_COLOR)

func _card_icon(card_name: String) -> TextureRect:
	return get_node("Control/Panel/Margin/VBox/Cards/" + card_name + "/VBox/Icon")

func _card_value(card_name: String) -> Label:
	return get_node("Control/Panel/Margin/VBox/Cards/" + card_name + "/VBox/Value")

func _card_bonus(card_name: String) -> Label:
	return get_node("Control/Panel/Margin/VBox/Cards/" + card_name + "/VBox/Bonus")

func show_modal(level: int) -> void:
	_level = level
	get_node("Control/Panel/Margin/VBox/Header/LevelBadge").text = "NÍVEL %d" % level
	get_node("Control/Panel/Margin/VBox/Header/Subtitle").text = \
		"Você ganhou +%d vida máxima, +%d velocidade e +%d cura. Escolha mais um bônus:" \
		% [Balance.i("auto_hp"), Balance.i("auto_speed"), Balance.i("auto_regen")]
	var t := PlayerStats.tier(level)
	_card_bonus("SpeedCard").text = "+%d velocidade" % Balance.i("up_speed", t)
	_card_bonus("ForceCard").text = "+%d dano por bala" % Balance.i("up_force", t)
	_card_bonus("ResCard").text   = "-%d dano, +%d vida" % [Balance.i("up_res", t), Balance.i("up_res_hp", t)]
	_card_bonus("FireCard").text  = "-%d%% tempo entre tiros" % Balance.i("up_fire", t)
	_card_bonus("RegenCard").text = "+%d cura, -%d%% tempo" % [Balance.i("up_regen", t), Balance.i("up_regen_cut", t)]
	_card_value("SpeedCard").text  = "Atual: %.0f"  % PlayerStats.speed
	_card_value("ForceCard").text  = "Atual: %d"    % PlayerStats.bullet_dmg
	_card_value("ResCard").text    = "Atual: %d"    % PlayerStats.resistance
	_card_value("FireCard").text   = "Atual: %.2fs" % PlayerStats.fire_rate
	_card_value("RegenCard").text  = "Atual: %d a cada %.1fs" % [PlayerStats.regen_hp, PlayerStats.regen_rate]
	var cards := {"speed": "SpeedCard", "force": "ForceCard", "resistance": "ResCard", "fire_rate": "FireCard", "regen": "RegenCard"}
	for key in cards:
		## no máximo (5 vezes) a carta some e ficam só as disponíveis (usuário 15/12)
		get_node("Control/Panel/Margin/VBox/Cards/" + cards[key]).visible = PlayerStats.can_pick(key)
	visible = true
	get_tree().paused = true
	Sfx.pause_music(true)   ## sem música enquanto escolhe a melhoria (usuário 14/12)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if Gamepad.is_present():
		_focus_first()

func _focus_first() -> void:
	for c in get_node("Control/Panel/Margin/VBox/Cards").get_children():
		var btn: Button = c.get_node("VBox/Btn")
		if c.visible:
			btn.grab_focus()
			return

## Teclado (ou controle ligado agora): a primeira seta marca uma carta.
func _input(event: InputEvent) -> void:
	if visible and get_viewport().gui_get_focus_owner() == null \
			and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		_focus_first()
		get_viewport().set_input_as_handled()

# --- Callbacks dos botões ---

func _on_speed_pressed() -> void:
	PlayerStats.upgrade_speed(_level)
	_close()

func _on_force_pressed() -> void:
	PlayerStats.upgrade_force(_level)
	_close()

func _on_res_pressed() -> void:
	PlayerStats.upgrade_resistance(_level)
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.add_max_hp(Balance.i("up_res_hp", PlayerStats.tier(_level)))
	_close()

func _on_fire_rate_pressed() -> void:
	PlayerStats.upgrade_fire_rate(_level)
	_close()

func _on_regen_pressed() -> void:
	PlayerStats.upgrade_regen(_level)
	_close()

func _close() -> void:
	visible = false
	get_viewport().gui_release_focus()
	get_tree().paused = false
	Sfx.pause_music(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.open_next_upgrade()   ## subiu mais de um nível de uma vez
