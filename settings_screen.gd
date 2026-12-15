extends Node2D
## Configurações: muda os números de `Balance` (salva na hora). Aberta pelo menu ou por cima da partida
## pausada (`settings_button.gd`). Mouse/toque: − e +
## (segurar acelera) ou clicar no número e digitar. Teclado/controle: cima/baixo escolhe, lados mudam,
## Q/E ou L/R trocam de aba, Esc volta. No controle: Y restaura, X sai da partida, L3 mostra tudo.

const GOLD  := Color(0.9, 0.75, 0.3)
const CREAM := Color(0.92, 0.86, 0.72)
const DIM   := Color(0.65, 0.55, 0.38)
const ROW_H := 37.0
const CELL_W := 158.0

## aba: blocos [título, posição, largura do nome, chaves]. SIMPLE = o essencial (padrão); ALL = "Mostrar tudo".
const SIMPLE := [
	["JOGADOR", [
		["Como ele começa", Vector2(90, 180), 300.0, ["hp", "speed", "bullet_dmg", "shots", "regen_hp", "regen_rate"]],
		["Para testar", Vector2(680, 180), 300.0, ["start_wave", "start_level"]],
	]],
	["UPGRADES", [
		["Quanto cada carta dá", Vector2(90, 180), 330.0, ["up_speed", "up_force", "up_res", "up_fire", "up_regen"]],
		["Limite", Vector2(90, 420), 330.0, ["max_picks"]],
		["Ganha sozinho a cada nível", Vector2(680, 420), 300.0, ["auto_hp", "auto_speed", "auto_regen"]],
	]],
	["MÚMIAS", [
		["Hordas 1 a 9", Vector2(90, 180), 330.0, ["mob_count", "mob_step", "mob_speed", "mob_speed_up", "mob_dmg", "mob_dmg_up", "mob_hp", "mob_hp_up", "grenades"]],
	]],
	["ANÚBIS", [
		["Anúbis", Vector2(90, 180), 330.0, ["boss_hp", "boss_dmg", "boss_speed", "rage_speed", "rage_at"]],
		["Múmias que vêm com ele", Vector2(680, 180), 300.0, ["esc_count", "esc_step", "esc_speed", "esc_dmg", "esc_hp"]],
	]],
]
const ALL := [
	["JOGADOR", [
		["Como ele começa", Vector2(90, 180), 300.0, ["hp", "speed", "bullet_dmg", "shots", "regen_hp", "regen_rate", "resistance", "min_damage"]],
		["Experiência", Vector2(680, 180), 300.0, ["xp_kill", "xp_first", "xp_growth"]],
		["Para testar", Vector2(680, 360), 300.0, ["start_wave", "start_level"]],
	]],
	["UPGRADES", [
		["Quanto cada carta dá", Vector2(90, 180), 330.0, ["up_speed", "up_force", "up_res", "up_res_hp", "up_fire", "up_regen", "up_regen_cut"]],
		["Limite", Vector2(90, 490), 330.0, ["max_picks"]],
		["Ganha sozinho a cada nível", Vector2(680, 490), 300.0, ["auto_hp", "auto_speed", "auto_regen"]],
	]],
	["MÚMIAS", [
		["Hordas 1 a 9", Vector2(90, 180), 330.0, ["mob_count", "mob_step", "mob_max", "mob_speed", "mob_speed_up", "mob_dmg", "mob_dmg_up", "mob_hp", "mob_hp_up", "grenades"]],
	]],
	["ANÚBIS", [
		["Anúbis", Vector2(90, 180), 330.0, ["boss_hp", "boss_dmg", "boss_speed", "boss_attack", "boss_charge", "rage_at", "rage_speed"]],
		["Múmias que vêm com ele", Vector2(680, 180), 300.0, ["esc_count", "esc_step", "esc_speed", "esc_speed_up", "esc_dmg", "esc_dmg_up", "esc_hp", "esc_hp_up", "esc_grenade"]],
	]],
]
const TIER_NAMES := ["Nível 2 a 4", "Nível 5 a 8", "Nível 9 ou mais"]

signal closed   # só por cima da partida

var _quit: Button           # só na partida: abandona e volta ao menu (pede confirmação)
var _quit_armed := false
var _armed_t := 0.0         # s até a confirmação (sair/restaurar) expirar

var _tab := 0
var _page: Control
var _tab_btns: Array[Button] = []
var _cells: Array = []      # {key, tier, box, edit}
var _cursor := -1           # célula escolhida no teclado/controle
var _preview: Array = []    # linhas da tabela das hordas
var _hint: Label
var _reset: Button
var _more: Button           # essencial / tudo
var _reset_armed := false
var _hold_dir := 0          # − ou + apertado
var _hold_cell := -1
var _hold_t := 0.0
var _hold_n := 0
var _nav_t := 0.0

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if not _in_game():
		Sfx.play_music("music_menu")
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.01)
	bg.size = Vector2(1280, 720)
	add_child(bg)
	_label(self, "PAUSA E CONFIGURAÇÕES" if _in_game() else "CONFIGURAÇÕES", Vector2(0, 28), 1280, 40, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(Styles.back_button(_go_back))
	if _in_game():
		_quit = Button.new()
		_quit.size = Vector2(200, 44)
		_quit.position = Vector2(990, 42)
		_quit.focus_mode = Control.FOCUS_NONE
		_quit.add_theme_font_size_override("font_size", 17)
		_quit.pressed.connect(_on_quit)
		add_child(_quit)
	for t in SIMPLE.size():
		var b := Button.new()
		b.text = SIMPLE[t][0]
		b.size = Vector2(200, 44)
		b.position = Vector2(225 + t * 210, 108)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_show_tab.bind(t))
		add_child(b)
		_tab_btns.append(b)
	_hint = _label(self, "", Vector2(90, 664), 600, 16, DIM)
	_more = Button.new()
	_more.size = Vector2(190, 44)
	_more.position = Vector2(725, 654)
	_more.focus_mode = Control.FOCUS_NONE
	_more.add_theme_font_size_override("font_size", 17)
	_more.pressed.connect(_toggle_all)
	add_child(_more)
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
	_commit_edit()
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
	for block in (ALL if Balance.show_all else SIMPLE)[t][1]:
		_add_block(block)
	if SIMPLE[t][0] == "MÚMIAS":
		_add_preview(Vector2(700, 180))
	_refresh()

func _add_block(block: Array) -> void:
	var pos: Vector2 = block[1]
	_label(_page, block[0], pos, 500, 20, GOLD)
	var y := pos.y + 34.0
	var wide: bool = Balance.tiers(block[3][0]) > 1
	if wide:
		for k in 3:
			_label(_page, TIER_NAMES[k], Vector2(pos.x + block[2] + k * (CELL_W + 50), pos.y + 4), CELL_W, 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for key in block[3]:
		_label(_page, Balance.SPEC[key][0], Vector2(pos.x, y + 5), block[2], 17, CREAM)
		for k in Balance.tiers(key):
			_add_cell(key, k, Vector2(pos.x + block[2] + k * (CELL_W + 50), y))
		y += ROW_H

func _add_cell(key: String, tier: int, pos: Vector2) -> void:
	var id := _cells.size()
	var box := Panel.new()
	box.position = pos
	box.size = Vector2(CELL_W, ROW_H - 5)
	box.mouse_entered.connect(_set_cursor.bind(id))
	_page.add_child(box)
	for side in [-1, 1]:
		var b := Button.new()
		b.text = "−" if side < 0 else "+"
		b.size = Vector2(36, ROW_H - 5)
		b.position.x = 0.0 if side < 0 else CELL_W - 36.0
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_stylebox_override("normal",  Styles.flat(Color(0.3, 0.21, 0.07), 5, 0))
		b.add_theme_stylebox_override("hover",   Styles.flat(Color(0.5, 0.36, 0.1), 5, 0))
		b.add_theme_stylebox_override("pressed", Styles.flat(Color(0.7, 0.5, 0.1), 5, 0))
		b.button_down.connect(_start_hold.bind(id, side))
		b.button_up.connect(_stop_hold)
		b.mouse_entered.connect(_set_cursor.bind(id))
		box.add_child(b)
	var e := LineEdit.new()
	e.position.x = 36.0
	e.size = Vector2(CELL_W - 72.0, ROW_H - 5)
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.focus_mode = Control.FOCUS_CLICK
	e.context_menu_enabled = false
	e.max_length = 8
	e.add_theme_font_size_override("font_size", 16)
	e.add_theme_constant_override("minimum_character_width", 0)
	for state in ["normal", "focus", "read_only"]:
		e.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	e.mouse_entered.connect(_set_cursor.bind(id))
	e.focus_entered.connect(_on_edit_start.bind(id))
	e.focus_exited.connect(_on_edit_end.bind(id))
	e.text_submitted.connect(func(_t: String) -> void: e.release_focus())
	box.add_child(e)
	_cells.append({"key": key, "tier": tier, "box": box, "edit": e})

## Como fica cada horda com os valores escolhidos (a mesma conta que o jogo usa).
func _add_preview(pos: Vector2) -> void:
	_label(_page, "Como fica cada horda", pos, 500, 20, GOLD)
	var heads := ["Horda", "Múmias", "Velocidade", "Dano", "Vida"]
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

func _refresh() -> void:
	for n in _cells.size():
		var c: Dictionary = _cells[n]
		var spec: Array = Balance.SPEC[c.key]
		var e: LineEdit = c.edit
		if not e.has_focus():
			e.text = _text(Balance.f(c.key, c.tier), spec[4]) + ((" " if spec[5] == "s" else "") + spec[5])
		e.add_theme_color_override("font_color", GOLD if Balance.is_changed(c.key, c.tier) else CREAM)
		c.box.add_theme_stylebox_override("panel", Styles.bordered(Color(0.12, 0.08, 0.04), Color.WHITE if n == _cursor else Color(0.3, 0.22, 0.08), 5, 2))
	for w in _preview.size():
		var v := [w + 1, Balance.wave_count(w + 1), roundi(Balance.wave_speed(w + 1)), int(Balance.wave_damage(w + 1)), int(Balance.wave_hp(w + 1))]
		for c in v.size():
			_preview[w][c].text = str(v[c])
	_reset.disabled = not Balance.any_changed()
	_reset.text = "Certeza? Clique de novo" if _reset_armed else "Restaurar tudo ao padrão"
	_paint(_reset, _reset_armed)
	_more.text = "Mostrar menos" if Balance.show_all else "Mostrar tudo"
	_paint(_more, false)
	if _quit:
		_quit.text = "Sair da partida?" if _quit_armed else "Menu inicial"
		_paint(_quit, _quit_armed)
	_reset.add_theme_stylebox_override("disabled", Styles.flat(Color(0.1, 0.07, 0.04), 6))
	if _cursor >= 0:
		var c: Dictionary = _cells[_cursor]
		var s: Array = Balance.SPEC[c.key]
		_hint.text = "Padrão: %s   ·   de %s a %s" % [_text(Balance.default_of(c.key, c.tier), s[4]), _text(s[2], s[4]), _text(s[3], s[4])]
	else:
		_hint.text = ("Vale assim que voltar ao jogo (Esc)." if _in_game() else "Vale na próxima partida.") + " Em dourado: o que você mudou."

func _paint(b: Button, armed: bool) -> void:
	var col := Color(0.6, 0.15, 0.1) if armed else Color(0.3, 0.21, 0.07)
	b.add_theme_stylebox_override("normal", Styles.flat(col, 6))
	b.add_theme_stylebox_override("hover", Styles.flat(col.lightened(0.15), 6))
	b.add_theme_stylebox_override("pressed", Styles.flat(col.darkened(0.2), 6))

func _set_cursor(id: int) -> void:
	if id != _cursor and id < _cells.size():
		_cursor = id
		_refresh()

func _nudge(id: int, dir: int, times := 1) -> void:
	var c: Dictionary = _cells[id]
	Balance.put(c.key, c.tier, Balance.f(c.key, c.tier) + dir * times * float(Balance.SPEC[c.key][4]))
	_reset_armed = false
	_refresh()

func _start_hold(id: int, dir: int) -> void:
	_commit_edit()
	_set_cursor(id)
	_hold_cell = id
	_hold_dir = dir
	_hold_t = 0.4
	_hold_n = 0
	_nudge(id, dir)

func _stop_hold() -> void:
	if _hold_dir != 0:
		_hold_dir = 0
		Balance.save_file()

func _commit_edit() -> void:
	for c in _cells:
		if c.edit.has_focus():
			c.edit.release_focus()

func _on_edit_start(id: int) -> void:
	_set_cursor(id)
	var c: Dictionary = _cells[id]
	c.edit.text = _text(Balance.f(c.key, c.tier), Balance.SPEC[c.key][4])
	c.edit.select_all.call_deferred()

func _on_edit_end(id: int) -> void:
	if id >= _cells.size():
		return
	var c: Dictionary = _cells[id]
	var typed: String = c.edit.text.strip_edges().replace(",", ".")
	if typed.is_valid_float():   ## texto inválido: volta o valor que estava
		Balance.put(c.key, c.tier, typed.to_float())
		Balance.save_file()
	_refresh.call_deferred()

func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_armed_t = 3.0
	else:
		_reset_armed = false
		Balance.reset_all()
	_refresh()

func _toggle_all() -> void:
	_commit_edit()
	Balance.show_all = not Balance.show_all
	Balance.save_file()
	_show_tab(_tab)

func _on_quit() -> void:
	if not _quit_armed:
		_quit_armed = true
		_armed_t = 3.0
		_refresh()
		return
	_commit_edit()
	Balance.save_file()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://title_screen.tscn")

# --- Teclado e controle ---

func _editing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit

func _process(delta: float) -> void:
	if _armed_t > 0.0:
		_armed_t -= delta
		if _armed_t <= 0.0:
			_reset_armed = false
			_quit_armed = false
			_refresh()
	if _hold_dir != 0:
		_hold_t -= delta
		if _hold_t <= 0.0:
			_hold_t = 0.06
			_hold_n += 1
			_nudge(_hold_cell, _hold_dir, 1 if _hold_n < 20 else 5)
	if _editing():
		return
	var v := int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
	var h := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if v == 0 and h == 0:
		if _nav_t != 0.0:
			_nav_t = 0.0
			Balance.save_file()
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
		elif event.button_index == JOY_BUTTON_LEFT_STICK:
			_toggle_all()
		elif event.button_index == JOY_BUTTON_X and _quit:
			_on_quit()
	if step != 0:
		_show_tab(posmod(_tab + step, SIMPLE.size()))
		_set_cursor(0)

func _go_back() -> void:
	_commit_edit()
	Balance.save_file()
	if _in_game():
		closed.emit()
	else:
		get_tree().change_scene_to_file("res://title_screen.tscn")

func _in_game() -> bool:
	return get_parent() is CanvasLayer
