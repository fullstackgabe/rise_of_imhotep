extends Node
## Autoload `Balance`: todos os números de dificuldade num lugar só, ajustáveis na tela de configurações
## (`settings_screen.gd`, pedido do usuário 15/12). Guarda em user://balance.cfg só o que foi mudado, então
## trocar um padrão aqui vale para quem não mexeu nele.

const PATH := "user://balance.cfg"
const WAVES := 10   # a última é a do Anúbis

## chave: [nome na tela, padrão (3 valores = por faixa de nível), mínimo, máximo, passo, unidade]
const SPEC := {
	"hp":            ["Vida", 100, 10, 2000, 10, ""],
	"speed":         ["Velocidade", 200, 50, 600, 5, "/s"],
	"bullet_dmg":    ["Dano do tiro", 1, 1, 100, 1, ""],
	"resistance":    ["Proteção contra dano", 0, 0, 200, 1, ""],
	"fire_rate":     ["Tempo entre tiros", 0.25, 0.05, 2.0, 0.01, "s"],
	"regen_hp":      ["Cura: quanto recupera", 5, 0, 200, 1, ""],
	"regen_rate":    ["Cura: a cada", 8.0, 0.5, 60.0, 0.5, "s"],
	"min_damage":    ["Dano que passa da proteção", 20, 0, 100, 5, "%"],
	"xp_kill":       ["Experiência por inimigo", 10, 1, 500, 1, ""],
	"xp_first":      ["Experiência para o nível 2", 60, 10, 2000, 10, ""],
	"xp_growth":     ["Cada nível pede mais", 25, 0, 200, 5, "%"],

	"start_wave":    ["Horda", 1, 1, 10, 1, ""],
	"start_level":   ["Nível do jogador", 1, 1, 30, 1, ""],

	"up_speed":      ["Velocidade", [10, 12, 15], 0, 200, 1, ""],
	"up_force":      ["Força (dano do tiro)", [1, 2, 3], 0, 100, 1, ""],
	"up_res":        ["Resistência (proteção)", [6, 8, 11], 0, 200, 1, ""],
	"up_res_hp":     ["Resistência (vida extra)", [15, 20, 25], 0, 500, 5, ""],
	"up_fire":       ["Rajada (atira mais rápido)", [9, 10, 12], 0, 80, 1, "%"],
	"up_regen":      ["Regeneração (cura extra)", [3, 4, 5], 0, 100, 1, ""],
	"up_regen_cut":  ["Regeneração (cura mais rápido)", [15, 18, 20], 0, 80, 1, "%"],
	"max_picks":     ["Vezes que dá para pegar cada carta", 5, 1, 50, 1, ""],
	"auto_hp":       ["Vida", 10, 0, 200, 1, ""],
	"auto_speed":    ["Velocidade", 2, 0, 50, 1, ""],
	"auto_regen":    ["Cura", 1, 0, 50, 1, ""],

	"mob_count":     ["Quantos na primeira horda", 16, 1, 300, 1, ""],
	"mob_step":      ["Quantos a mais a cada horda", 16, 0, 100, 1, ""],
	"mob_max":       ["Máximo em uma horda", 160, 1, 500, 10, ""],
	"mob_speed":     ["Velocidade no começo", 59, 10, 400, 1, "/s"],
	"mob_speed_up":  ["Mais rápidos a cada horda", 17, 0, 100, 1, "%"],
	"mob_dmg":       ["Dano no começo", 13, 0, 500, 1, ""],
	"mob_dmg_up":    ["Mais fortes a cada horda", 18, 0, 100, 1, "%"],
	"mob_hp":        ["Vida no começo", 4, 1, 500, 1, ""],
	"mob_hp_up":     ["Mais vida a cada horda", 27, 0, 100, 1, "%"],
	"grenades":      ["Granadas por partida (até)", 2, 0, 8, 1, ""],

	"boss_hp":       ["Vida", 2500, 100, 50000, 100, ""],
	"boss_dmg":      ["Dano", 110, 0, 1000, 5, ""],
	"boss_speed":    ["Velocidade", 135, 20, 500, 5, "/s"],
	"boss_attack":   ["Bate com o machado a cada", 1.2, 1.0, 10.0, 0.1, "s"],
	"boss_charge":   ["Salta a cada", 3.5, 0.5, 30.0, 0.5, "s"],
	"rage_at":       ["Fica furioso quando a vida chega a", 40, 0, 100, 5, "%"],
	"boss_jump":     ["Velocidade do salto", 720, 100, 2000, 10, "/s"],
	"rage_speed":    ["Furioso: velocidade", 215, 20, 600, 5, "/s"],
	"rage_attack":   ["Furioso: bate a cada", 0.8, 0.5, 10.0, 0.1, "s"],
	"rage_charge":   ["Furioso: salta a cada", 1.8, 0.5, 30.0, 0.1, "s"],
	"esc_count":     ["Quantos vêm com ele", 35, 1, 300, 1, ""],
	"esc_step":      ["Quantos a mais a cada reforço", 10, 0, 100, 1, ""],
	"esc_speed":     ["Velocidade", 180, 10, 400, 5, "/s"],
	"esc_speed_up":  ["Mais rápidos a cada reforço", 5, 0, 100, 1, "%"],
	"esc_speed_max": ["Velocidade máxima", 220, 10, 600, 5, "/s"],
	"esc_dmg":       ["Dano", 48, 0, 500, 1, ""],
	"esc_dmg_up":    ["Mais fortes a cada reforço", 15, 0, 100, 1, "%"],
	"esc_hp":        ["Vida", 26, 1, 500, 1, ""],
	"esc_hp_up":     ["Mais vida a cada reforço", 25, 0, 100, 1, "%"],
	"esc_grenade":   ["Chance de vir granada", 60, 0, 100, 5, "%"],

	## volume real de cada som em dB, usado por `Sfx`; no mínimo fica mudo
	"snd_all":       ["Volume geral", 0.0, -40.0, 12.0, 0.5, "dB"],
	"snd_music":     ["Música", -14.0, -40.0, 12.0, 0.5, "dB"],
	"snd_wind":      ["Vento", -13.0, -40.0, 12.0, 0.5, "dB"],
	"snd_shoot":     ["Tiro", -19.0, -40.0, 12.0, 0.5, "dB"],
	"snd_hit":       ["Tiro acertando", -12.0, -40.0, 12.0, 0.5, "dB"],
	"snd_die":       ["Inimigo morrendo", -11.0, -40.0, 12.0, 0.5, "dB"],
	"snd_hurt":      ["Jogador levando dano", -5.5, -40.0, 12.0, 0.5, "dB"],
	"snd_level":     ["Subir de nível", -9.0, -40.0, 12.0, 0.5, "dB"],
	"snd_bomb":      ["Explosão da granada", -4.0, -40.0, 12.0, 0.5, "dB"],
	"snd_boss_in":   ["Chegando", -8.0, -40.0, 12.0, 0.5, "dB"],
	"snd_boss_jump": ["Saltando", -8.0, -40.0, 12.0, 0.5, "dB"],
	"snd_boss_axe":  ["Machado", -13.0, -40.0, 12.0, 0.5, "dB"],
	"snd_boss_rage": ["Ficando furioso", -7.0, -40.0, 12.0, 0.5, "dB"],
	"snd_boss_die":  ["Morrendo", -3.5, -40.0, 12.0, 0.5, "dB"],
}

var _changed := {}   # "chave:faixa" -> valor diferente do padrão

func _ready() -> void:
	load_file()

func tiers(key: String) -> int:
	return SPEC[key][1].size() if SPEC[key][1] is Array else 1

func default_of(key: String, tier := 0) -> float:
	var d = SPEC[key][1]
	return float(d[tier]) if d is Array else float(d)

func f(key: String, tier := 0) -> float:
	return _changed.get("%s:%d" % [key, tier], default_of(key, tier))

func i(key: String, tier := 0) -> int:
	return roundi(f(key, tier))

## Porcentagem como fração (20 → 0,2).
func pct(key: String, tier := 0) -> float:
	return f(key, tier) / 100.0

func put(key: String, tier: int, value: float) -> void:
	var s: Array = SPEC[key]
	if not is_finite(value):
		return
	var v := clampf(snappedf(value, s[4]), s[2], s[3])
	var id := "%s:%d" % [key, tier]
	if is_equal_approx(v, default_of(key, tier)):
		_changed.erase(id)
	else:
		_changed[id] = v

func is_changed(key: String, tier := 0) -> bool:
	return _changed.has("%s:%d" % [key, tier])

func any_changed() -> bool:
	return not _changed.is_empty()

func reset_all() -> void:
	_changed.clear()
	save_file()

func save_file() -> void:
	var cfg := ConfigFile.new()
	for id in _changed:
		cfg.set_value("balance", id.replace(":", "/"), _changed[id])
	cfg.save(PATH)

func load_file() -> void:
	_changed.clear()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK or not cfg.has_section("balance"):
		return
	for id in cfg.get_section_keys("balance"):
		var part: PackedStringArray = id.split("/")
		var value = cfg.get_value("balance", id)
		if part.size() == 2 and SPEC.has(part[0]) and int(part[1]) < tiers(part[0]) and (value is float or value is int):
			put(part[0], int(part[1]), value)

# --- Contas das hordas 1 a 9 (usadas pelo jogo e pela prévia da tela) ---

func wave_count(wave: int) -> int:
	return mini(i("mob_count") + i("mob_step") * (wave - 1), i("mob_max"))

func wave_speed(wave: int) -> float:
	return f("mob_speed") * pow(1.0 + pct("mob_speed_up"), wave - 1)

func wave_damage(wave: int) -> float:
	return f("mob_dmg") * pow(1.0 + pct("mob_dmg_up"), wave - 1)

func wave_hp(wave: int) -> float:
	return f("mob_hp") * pow(1.0 + pct("mob_hp_up"), wave - 1)
