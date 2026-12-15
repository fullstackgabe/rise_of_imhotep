extends CanvasLayer

var hp         := 0
var level      := 1
var _wave      := 1      # horda em andamento
var _xp        := 0      # XP atual do jogador
var _xp_needed := Balance.i("xp_first")   # XP para o próximo nível (cresce `xp_growth` % a cada nível)
var _pending_levels := 0   # níveis ganhos esperando a escolha aberta fechar (granada dá vários)
var _boss_box: Control     # barra de vida do Anúbis
var _boss_bar: ProgressBar

@onready var hp_bar:      ProgressBar    = $Control/HPRow/HPBarContainer/HPBar
@onready var hp_value:    Label          = $Control/HPRow/HPBarContainer/HPValue
@onready var xp_bar:      ProgressBar    = $Control/XPRow/XPBarContainer/XPBar
@onready var xp_value:    Label          = $Control/XPRow/XPBarContainer/XPValue
@onready var level_label: Label          = $Control/NivelLabel
@onready var wave_label:  Label          = $Control/WaveLabel
@onready var game_over:   ColorRect      = $Control/GameOver
@onready var toast:       PanelContainer = $Control/Toast
@onready var toast_label: Label          = $Control/Toast/ToastLabel

func _ready() -> void:
	add_to_group("hud")
	hp_bar.max_value = Balance.i("hp")
	hp = int(hp_bar.max_value)
	_style_bars()
	_style_info_labels()
	_update_hp()
	_update_xp()
	add_child(preload("res://settings_button.gd").new())
	_start_at_level.call_deferred(Balance.i("start_level"))

# --- Estilo das barras de HP e XP ---

func _style_bars() -> void:
	hp_bar.add_theme_stylebox_override("fill",       Styles.flat(Color(0.85, 0.1, 0.1), 0, 0))
	hp_bar.add_theme_stylebox_override("background", Styles.flat(Color(0.2, 0.2, 0.2),  0, 0))
	xp_bar.add_theme_stylebox_override("fill",       Styles.flat(Color(0.1, 0.8, 0.2),  0, 0))
	xp_bar.add_theme_stylebox_override("background", Styles.flat(Color(0.2, 0.2, 0.2),  0, 0))

# Adiciona fundo escuro nos labels de nível e onda para ficarem legíveis.
func _style_info_labels() -> void:
	var bg := Styles.flat(Color(0, 0, 0, 0.65), 3, 0)
	level_label.add_theme_stylebox_override("normal", bg)
	wave_label.add_theme_stylebox_override("normal",  bg.duplicate())

# --- HP ---

func take_damage(amount: int) -> void:
	hp = max(0, hp - amount)
	_update_hp()
	if hp <= 0:
		_game_over()

func heal(amount: int) -> void:
	hp = min(int(hp_bar.max_value), hp + amount)
	_update_hp()

## Mudou a vida inicial nas configurações no meio da partida.
func change_max_hp(diff: int) -> void:
	hp_bar.max_value = maxi(1, int(hp_bar.max_value) + diff)
	hp = clampi(hp + maxi(diff, 0), 1, int(hp_bar.max_value))
	_update_hp()

func add_max_hp(amount: int) -> void:
	hp_bar.max_value += amount
	heal(amount)

func _update_hp() -> void:
	hp_bar.value  = hp
	hp_value.text = "%d/%d" % [hp, int(hp_bar.max_value)]

# --- XP e Nível ---

func add_xp(amount: int) -> void:
	_xp += amount
	while _xp >= _xp_needed:
		_xp -= _xp_needed   ## a sobra conta para o próximo nível
		_level_up()
	_update_xp()
	open_next_upgrade()

func _level_up() -> void:
	_xp_needed = int(_xp_needed * (1.0 + Balance.pct("xp_growth")))
	level     += 1
	level_label.text = "Nível %d" % level
	_pending_levels += 1
	PlayerStats.auto_level_up()
	add_max_hp(Balance.i("auto_hp"))

## Teste: começa num nível mais alto, escolhendo as cartas uma a uma.
func _start_at_level(target: int) -> void:
	while level < target:
		_level_up()
	_update_xp()
	open_next_upgrade()

## Uma escolha por nível ganho; chamado de novo quando a atual fecha (`upgrade_modal._close`).
func open_next_upgrade() -> void:
	var modal = get_tree().get_first_node_in_group("upgrade_modal")
	if _pending_levels <= 0 or modal == null or modal.visible or game_over.visible:
		return
	if not PlayerStats.any_upgrade_left():
		_pending_levels = 0   ## tudo no máximo: só o ganho automático
		return
	_pending_levels -= 1
	Sfx.play("level_up", -9.0, 0.0)   ## arpejo suave (de volta a pedido, 14/12)
	modal.show_modal(level - _pending_levels)

func _update_xp() -> void:
	# Barra sempre de 0-100; preenchimento proporcional ao progresso no nível
	xp_bar.value  = float(_xp) / float(_xp_needed) * 100.0
	xp_value.text = "%d/%d" % [_xp, _xp_needed]

# --- Chefe (Anúbis) ---

func show_boss(max_hp: int) -> void:
	hide_boss()
	_boss_box = VBoxContainer.new()
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -218.0; _boss_box.offset_right = 218.0
	_boss_box.offset_top = 44.0
	var title := Label.new()
	title.text = "ANÚBIS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.9, 0.75, 0.3))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	_boss_box.add_child(title)
	_boss_bar = ProgressBar.new()
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.custom_minimum_size = Vector2(436, 16)
	_boss_bar.show_percentage = false
	_boss_bar.max_value = max_hp
	_boss_bar.value = max_hp
	_boss_bar.add_theme_stylebox_override("fill",       Styles.flat(Color(0.15, 0.7, 0.2), 0, 0))
	_boss_bar.add_theme_stylebox_override("background", Styles.flat(Color(0.12, 0.1, 0.08), 0, 0))
	_boss_box.add_child(_boss_bar)
	$Control.add_child(_boss_box)
	$Control.move_child(_boss_box, 0)   ## atrás do overlay de fim de jogo

func set_boss_hp(value: int) -> void:
	if is_instance_valid(_boss_bar):
		_boss_bar.value = value

## Pouca vida: a barra verde fica vermelha e ele entra em fúria (usuário 15/12).
func boss_rage() -> void:
	if is_instance_valid(_boss_bar):
		_boss_bar.add_theme_stylebox_override("fill", Styles.flat(Color(0.85, 0.1, 0.08), 0, 0))

func hide_boss() -> void:
	if is_instance_valid(_boss_box):
		_boss_box.queue_free()
	_boss_box = null

# --- Horda ---

func set_wave(n: int) -> void:
	_wave = n
	wave_label.text = "Horda %d" % n

# --- Toast (mensagem temporária) ---

func show_toast(msg: String) -> void:
	toast_label.text = msg
	toast.modulate.a = 1.0
	toast.visible    = true
	await get_tree().create_timer(1.5).timeout
	var tween := create_tween()
	tween.tween_property(toast, "modulate:a", 0.0, 0.8)
	await tween.finished
	toast.visible = false

# --- Fim de jogo (derrota e vitória) ---

func _game_over() -> void:
	## conta a horda em que morreu, igual ao "Horda N" do topo (usuário 15/12)
	_show_end("Você sobreviveu %d %s" % [_wave, "horda" if _wave == 1 else "hordas"])

## Limpou a última horda com o Anúbis morto (usuário 15/12).
func victory() -> void:
	if hp <= 0:
		return
	## a última morte pode ter aberto a escolha de melhoria: não serve mais
	var modal = get_tree().get_first_node_in_group("upgrade_modal")
	if modal:
		modal.visible = false
	$Control/GameOver/FimLabel.text = "VITÓRIA"
	$Control/GameOver/FimLabel.add_theme_color_override("font_color", Color(0.9, 0.75, 0.3))
	$Control/GameOver/FimLabel.offset_left = -400.0
	$Control/GameOver/FimLabel.offset_right = 400.0
	_show_end("Você derrotou o Anúbis e sobreviveu às %d hordas" % _wave)

func _show_end(text: String) -> void:
	game_over.visible = true
	var msg := Label.new()
	msg.text = text
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.set_anchors_preset(Control.PRESET_CENTER)
	msg.offset_left = -400.0; msg.offset_right = 400.0
	msg.offset_top = 30.0;    msg.offset_bottom = 75.0
	msg.add_theme_font_size_override("font_size", 32)
	msg.add_theme_color_override("font_color", Color(0.9, 0.75, 0.3))
	game_over.add_child(msg)
	Sfx.stop_music()
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	$Control/GameOver/RestartButton.grab_focus()   ## controle/Enter voltam ao início

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://title_screen.tscn")
