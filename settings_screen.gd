extends Node2D
## Configurações: muda os números de `Balance` (salva na hora). Só na tela inicial
## (usuário 15/12). Mouse/toque: − e + (segurar acelera). Teclado/controle: cima/baixo escolhe, lados mudam,
## Q/E ou L/R trocam de aba, Esc volta. No controle: Y restaura.

const GOLD  := Color(0.9, 0.75, 0.3)
const CREAM := Color(0.92, 0.86, 0.72)
const DIM   := Color(0.65, 0.55, 0.38)
const ROW_H := 43.0       # altura da linha: a maior que cabe, para o dedo no celular
const ROW_H_CARDS := 39.0 # na aba Upgrades, que tem mais linhas
const CELL_W := 190.0
const CELL_GAP := 24.0
const BTN_W := 58.0       # largura do − e do +

## aba: blocos [título, posição, largura do nome, chaves]
const TABS := [
	["JOGADOR", [
		["Atributos", Vector2(90, 180), 300.0, ["hp", "speed", "bullet_dmg", "fire_rate", "regen_hp", "regen_rate", "resistance", "min_damage"]],
		["Experiência", Vector2(680, 180), 300.0, ["xp_kill", "xp_first", "xp_growth"]],
		["Início da partida", Vector2(680, 368), 300.0, ["start_wave", "start_level"]],
	]],
	["UPGRADES", [
		["Cartas", Vector2(90, 180), 330.0, ["up_speed", "up_force", "up_res", "up_res_hp", "up_fire", "up_regen", "up_regen_cut"]],
		["Limite", Vector2(90, 497), 330.0, ["max_picks"]],
		["Bônus por nível", Vector2(680, 497), 300.0, ["auto_hp", "auto_speed", "auto_regen"]],
	]],
	["INIMIGOS", [
		["Hordas", Vector2(90, 180), 330.0, ["mob_count", "mob_step", "mob_max", "mob_speed", "mob_speed_up", "mob_dmg", "mob_dmg_up", "mob_hp", "mob_hp_up", "grenades"]],
	]],
	["CHEFE", [
		["Atributos", Vector2(90, 180), 330.0, ["boss_hp", "boss_dmg", "boss_speed", "boss_attack", "boss_charge", "boss_jump", "rage_at", "rage_speed", "rage_attack", "rage_charge"]],
		["Reforços", Vector2(680, 180), 300.0, ["esc_count", "esc_step", "esc_speed", "esc_speed_up", "esc_speed_max", "esc_dmg", "esc_dmg_up", "esc_hp", "esc_hp_up", "esc_grenade"]],
	]],
	["SONS", [
		["Geral", Vector2(90, 180), 300.0, ["snd_all", "snd_music", "snd_wind"]],
		["Efeitos", Vector2(680, 180), 300.0, ["snd_shoot", "snd_hit", "snd_die", "snd_hurt", "snd_level", "snd_bomb"]],
		["Chefe", Vector2(90, 368), 300.0, ["snd_boss_in", "snd_boss_jump", "snd_boss_axe", "snd_boss_rage", "snd_boss_die"]],
	]],
]
const TIER_NAMES := ["Nível 2 a 4", "Nível 5 a 8", "Nível 9 ou mais"]

var _armed_t := 0.0         # s até a confirmação de restaurar expirar

## Na versão web (itch.io) os jogadores só ajustam os sons; a dificuldade fica para testar no PC (usuário 15/12).
static var only_sounds := OS.has_feature("web")
var _tabs: Array = TABS.filter(func(t): return not only_sounds or t[0] == "SONS")
var _tab := 0
var _page: Control
var _tab_btns: Array[Button] = []
var _cells: Array = []      # {key, tier, box, value}
var _cursor := -1           # célula escolhida
var _by_keys := false       # moldura branca só para quem usa teclado/controle
var _preview: Array = []    # linhas da tabela das hordas
var _hint: Label
var _reset: Button
var _reset_armed := false
var _hold_dir := 0          # − ou + apertado
var _hold_cell := -1
var _hold_t := 0.0
var _sample := ""          # volume mudado: toca a amostra ao soltar
var _hold_n := 0
var _nav_t := 0.0

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Sfx.play_music("music_menu")
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.01)
	bg.size = Vector2(1280, 720)
	add_child(bg)
	_label(self, "CONFIGURAÇÕES", Vector2(0, 28), 1280, 40, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(Styles.back_button(_go_back))
	for t in _tabs.size():
		var b := Button.new()
		b.text = _tabs[t][0]
		b.size = Vector2(200, 44)
		b.position = Vector2(640 - _tabs.size() * 105 + 5 + t * 210, 108)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_show_tab.bind(t))
		add_child(b)
		_tab_btns.append(b)
	_hint = _label(self, "", Vector2(90, 664), 780, 16, DIM)
	_reset = Button.new()
	_reset.size = Vector2(260, 44)
	_reset.position = Vector2(930, 654)
	_reset.focus_mode = Control.FOCUS_NONE
	_reset.add_theme_font_size_override("font_size", 17)
	_reset.pressed.connect(_on_reset)
	add_child(_reset)
	_show_tab(0)

# --- Montagem ---

func _label(parent: Node, text: String, pos: Vector2, width: float, font: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(width, 0)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _show_tab(t: int) -> void:
	_tab = t
	_stop_hold()
	if _page:
		_page.queue_free()
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_cells.clear()
	_preview.clear()
	_cursor = -1
	for n in _tab_btns.size():
		var on := n == t
		for state in ["normal", "hover", "pressed"]:
			_tab_btns[n].add_theme_stylebox_override(state, Styles.bordered(
				Color(0.3, 0.21, 0.07) if on else Color(0.12, 0.08, 0.04), GOLD if on else Color(0.4, 0.3, 0.1), 6, 2))
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			_tab_btns[n].add_theme_color_override(c, GOLD if on else DIM)
	for block in _tabs[t][1]:
		_add_block(block)
	if _tabs[t][0] == "INIMIGOS":
		_add_preview(Vector2(715, 180))
	_refresh()

func _row_h() -> float:
	return ROW_H_CARDS if _tabs[_tab][0] == "UPGRADES" else ROW_H

func _add_block(block: Array) -> void:
	var pos: Vector2 = block[1]
	_label(_page, block[0], pos, 500, 20, GOLD)
	var y := pos.y + 34.0
	var wide: bool = Balance.tiers(block[3][0]) > 1
	if wide:
		for k in 3:
			_label(_page, TIER_NAMES[k], Vector2(pos.x + block[2] + k * (CELL_W + CELL_GAP), pos.y + 4), CELL_W, 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for key in block[3]:
		_label(_page, Balance.SPEC[key][0], Vector2(pos.x, y + (_row_h() - 29.0) / 2.0), block[2], 17, CREAM)
		for k in Balance.tiers(key):
			_add_cell(key, k, Vector2(pos.x + block[2] + k * (CELL_W + CELL_GAP), y))
		y += _row_h()

func _add_cell(key: String, tier: int, pos: Vector2) -> void:
	var id := _cells.size()
	var box := Panel.new()
	box.position = pos
	box.size = Vector2(CELL_W, _row_h() - 5)
	box.mouse_entered.connect(_hover.bind(id))
	_page.add_child(box)
	for side in [-1, 1]:
		var b := Button.new()
		b.text = "−" if side < 0 else "+"
		b.size = Vector2(BTN_W, _row_h() - 5)
		b.position.x = 0.0 if side < 0 else CELL_W - BTN_W
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_stylebox_override("normal",  Styles.flat(Color(0.3, 0.21, 0.07), 5, 0))
		b.add_theme_stylebox_override("hover",   Styles.flat(Color(0.5, 0.36, 0.1), 5, 0))
		b.add_theme_stylebox_override("pressed", Styles.flat(Color(0.7, 0.5, 0.1), 5, 0))
		b.button_down.connect(_start_hold.bind(id, side))
		b.button_up.connect(_stop_hold)
		b.mouse_entered.connect(_hover.bind(id))
		box.add_child(b)
	var value := _label(box, "", Vector2(BTN_W, 0), CELL_W - BTN_W * 2.0, 16, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	value.size.y = _row_h() - 5
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cells.append({"key": key, "tier": tier, "box": box, "value": value})

## Como fica cada horda com os valores escolhidos (a mesma conta que o jogo usa).
func _add_preview(pos: Vector2) -> void:
	_label(_page, "Resumo das hordas", pos, 500, 20, GOLD)
	var heads := ["Horda", "Inimigos", "Velocidade", "Dano", "Vida"]
	for c in heads.size():
		_label(_page, heads[c], pos + Vector2(c * 94, 36), 90, 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for w in Balance.WAVES - 1:
		var row := []
		for c in heads.size():
			row.append(_label(_page, "", pos + Vector2(c * 94, 64 + w * 32), 90, 17, CREAM, HORIZONTAL_ALIGNMENT_CENTER))
		_preview.append(row)
	_label(_page, "Velocidade do jogador no começo: %d/s" % Balance.i("speed"), pos + Vector2(0, 366), 480, 15, DIM)

# --- Valores ---

func _text(value: float, step: float) -> String:
	if step >= 1.0:
		return str(roundi(value))
	return (("%.2f" if step < 0.1 else "%.1f") % value).replace(".", ",")

func _value_text(value: float, spec: Array) -> String:
	if spec[5] == "dB":
		return "mudo" if value <= spec[2] else _text(value, spec[4]).trim_suffix(",0") + " dB"
	return _text(value, spec[4]) + (" " if spec[5] == "s" else "") + spec[5]

func _refresh() -> void:
	for n in _cells.size():
		var c: Dictionary = _cells[n]
		var spec: Array = Balance.SPEC[c.key]
		c.value.text = _value_text(Balance.f(c.key, c.tier), spec)
		c.value.add_theme_color_override("font_color", GOLD if Balance.is_changed(c.key, c.tier) else CREAM)
		c.box.add_theme_stylebox_override("panel", Styles.bordered(Color(0.12, 0.08, 0.04), Color.WHITE if n == _cursor and _by_keys else Color(0.3, 0.22, 0.08), 5, 2))
	for w in _preview.size():
		var v := [w + 1, Balance.wave_count(w + 1), _text(Balance.wave_speed(w + 1), 0.1), int(Balance.wave_damage(w + 1)), int(Balance.wave_hp(w + 1))]
		for c in v.size():
			_preview[w][c].text = str(v[c])
	_reset.disabled = not Balance.any_changed()
	_reset.text = "Certeza? Clique de novo" if _reset_armed else "Restaurar tudo ao padrão"
	_paint(_reset, _reset_armed)
	_reset.add_theme_stylebox_override("disabled", Styles.flat(Color(0.1, 0.07, 0.04), 6))
	if _cursor >= 0 and _tabs[_tab][0] != "SONS":
		var c: Dictionary = _cells[_cursor]
		var s: Array = Balance.SPEC[c.key]
		_hint.text = "Padrão: %s   ·   de %s a %s" % [_text(Balance.default_of(c.key, c.tier), s[4]), _text(s[2], s[4]), _text(s[3], s[4])]
	elif _tabs[_tab][0] == "SONS":
		_hint.text = "O som está desligado: ligue no botão à direita." if Sfx.muted else "Mais perto de 0 é mais alto. Ao mudar, você ouve como ficou."
	else:
		_hint.text = "Vale na próxima partida. Em dourado: o que você mudou."

func _paint(b: Button, armed: bool) -> void:
	var col := Color(0.6, 0.15, 0.1) if armed else Color(0.3, 0.21, 0.07)
	b.add_theme_stylebox_override("normal", Styles.flat(col, 6))
	b.add_theme_stylebox_override("hover", Styles.flat(col.lightened(0.15), 6))
	b.add_theme_stylebox_override("pressed", Styles.flat(col.darkened(0.2), 6))

## Mouse/toque: só a dica do rodapé acompanha, sem moldura (usuário 15/12).
func _hover(id: int) -> void:
	_by_keys = false
	_cursor = id
	_refresh()

func _set_cursor(id: int) -> void:
	_by_keys = true
	_cursor = clampi(id, 0, _cells.size() - 1)
	_refresh()

func _nudge(id: int, dir: int, times := 1) -> void:
	var c: Dictionary = _cells[id]
	Balance.put(c.key, c.tier, Balance.f(c.key, c.tier) + dir * times * float(Balance.SPEC[c.key][4]))
	_reset_armed = false
	_sample = c.key if c.key.begins_with("snd_") else ""
	Sfx.update_music_volume()
	_refresh()

func _play_sample() -> void:
	if _sample:
		Sfx.sample(_sample)
		_sample = ""

func _start_hold(id: int, dir: int) -> void:
	_hover(id)
	_hold_cell = id
	_hold_dir = dir
	_hold_t = 0.4
	_hold_n = 0
	_nudge(id, dir)

func _stop_hold() -> void:
	if _hold_dir != 0:
		_hold_dir = 0
		Balance.save_file()
		_play_sample()

func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_armed_t = 3.0
	else:
		_reset_armed = false
		Balance.reset_all()
		Sfx.update_music_volume()
	_refresh()

# --- Teclado e controle ---

func _process(delta: float) -> void:
	if _armed_t > 0.0:
		_armed_t -= delta
		if _armed_t <= 0.0:
			_reset_armed = false
			_refresh()
	if _hold_dir != 0:
		_hold_t -= delta
		if _hold_t <= 0.0:
			_hold_t = 0.06
			_hold_n += 1
			_nudge(_hold_cell, _hold_dir, 1 if _hold_n < 20 else 5)
	var v := int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
	var h := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if v == 0 and h == 0:
		if _nav_t != 0.0:
			_nav_t = 0.0
			Balance.save_file()
			_play_sample()
		return
	var first := _nav_t == 0.0
	_nav_t -= delta
	if not first and _nav_t > 0.0:
		return
	_nav_t = 0.35 if first else 0.07
	if v != 0:
		_set_cursor(clampi(_cursor + v, 0, _cells.size() - 1))
	elif _cursor < 0:
		_set_cursor(0)
	else:
		_by_keys = true
		_nudge(_cursor, h)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK):
		get_viewport().set_input_as_handled()
		_go_back()
		return
	var step := 0
	if event is InputEventKey and event.pressed and not event.echo:
		step = int(event.physical_keycode == KEY_E) - int(event.physical_keycode == KEY_Q)
	elif event is InputEventJoypadButton and event.pressed:
		step = int(event.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(event.button_index == JOY_BUTTON_LEFT_SHOULDER)
		if event.button_index == JOY_BUTTON_Y:
			_on_reset()
	if step != 0:
		_show_tab(posmod(_tab + step, _tabs.size()))
		_set_cursor(0)

func _go_back() -> void:
	Balance.save_file()
	get_tree().change_scene_to_file("res://title_screen.tscn")
