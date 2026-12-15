extends Node

## Quantidade, velocidade, dano e vida das múmias de cada horda vêm das contas de `Balance`.
## Parte da onda nasce de uma vez (`BURST`) em volta do jogador; o resto vai chegando
## aos poucos, na frente ou atrás de para onde ele está andando.

const ENEMY_SCENE     = preload("res://enemy.tscn")
## Vivas ao mesmo tempo, para não travar: o resto da horda espera e entra conforme as outras morrem.
## Medido no Mac M4: 150 vivas = ~4 ms por quadro (limite 16). Celular é várias vezes mais lento.
const MAX_ALIVE       = 150
const MAX_ALIVE_TOUCH = 80
const MOB_BASE_SPEED  = 42.0   # px/s de uma múmia com multiplicador 1 (enemy.BASE_SPEED)
const BossScript      := preload("res://boss.gd")
var LAST_WAVE: int = Balance.WAVES     # horda do Anúbis: limpou, venceu o jogo (usuário 15/12)
## Múmias do Anúbis começam mais fracas que as da horda 9 e cada escolta nova vem mais forte (usuário 15/12)
const ESCORT_MAX_SPEED := 220.0 # px/s
const BURST           := 30     # quantas nascem de uma vez no início da onda
const TRICKLE_EVERY   := 0.5    # segundos entre levas do resto da onda
const TRICKLE_TIME    := 12.0   # o resto da onda termina de chegar em ~12 s
const TRICKLE_SPREAD  := deg_to_rad(70.0)   # abertura do cone à frente/atrás

## Granada (grenade.gd): a cada partida sorteia quantas vêm (1 até `Balance.grenades`, hordas 2 a 9), em quais hordas, em que momento e de
## que lado (usuário 15/12: "aleatórias", mas raras e sem partida com nenhuma). Nasce logo fora da tela;
## ficou para trás, reaparece na frente, até ser pega.
const GrenadeScript := preload("res://grenade.gd")
const GRENADE_DELAY := 15.0    # até tantos segundos depois de a horda começar
const GRENADE_FAR   := 1300.0
var _grenade: Node2D
var _grenade_waves: Array = []
var _grenade_t := -1.0         # > 0: contando para a granada nascer

var wave        := 1
var count       := 0
var speed_mult  := 1.0
var damage_raw  := 0.0
var hp_raw      := 1.0
var _escort_n   := 0      # quantas escoltas extras do Anúbis já vieram
var _checking   := false
var _pending    := 0      # múmias da onda que ainda vão nascer aos poucos
var _per_tick   := 1
var _trickle_t  := 0.0

func _ready() -> void:
	add_to_group("wave_manager")
	wave = Balance.i("start_wave")   ## > 1 só para testar
	_pick_grenade_waves()
	call_deferred("_spawn_wave")
	Sfx.stop_music()   ## música só na tela inicial (usuário 14/12)

func _process(delta: float) -> void:
	_update_grenade(delta)
	if _pending <= 0:
		return
	_trickle_t -= delta
	if _trickle_t > 0.0:
		return
	_trickle_t = TRICKLE_EVERY
	var limit := MAX_ALIVE_TOUCH if DisplayServer.is_touchscreen_available() else MAX_ALIVE
	var room := maxi(0, limit - get_tree().get_nodes_in_group("enemy").size())
	var n := mini(mini(_per_tick, _pending), room)
	for i in n:
		_spawn_one(_trickle_position())
	_pending -= n

func on_enemy_died() -> void:
	if _checking:
		return
	_checking = true
	get_tree().create_timer(0.15).timeout.connect(_check_clear)

func _check_clear() -> void:
	_checking = false
	if _pending > 0:
		return
	var boss = get_tree().get_first_node_in_group("boss")
	var alive := get_tree().get_nodes_in_group("enemy").size()
	if boss:
		## só sobrou o Anúbis: chega outra escolta, maior e mais forte (usuário 15/12)
		if not boss._dying and alive <= 1:
			_next_escort()
		return
	if alive > 0:
		return
	if wave >= LAST_WAVE:
		var end_hud = get_tree().get_first_node_in_group("hud")
		if end_hud:
			end_hud.victory()
		return
	wave += 1
	_spawn_wave()

func _spawn_grenade() -> void:
	if is_instance_valid(_grenade):
		return   ## a anterior ainda está no mapa
	_grenade = GrenadeScript.new()
	_grenade.z_index = 1
	_grenade.position = _free_spot(spawn_point_near_player())
	get_parent().add_child(_grenade)

func _pick_grenade_waves() -> void:
	_grenade_waves = range(2, LAST_WAVE)
	_grenade_waves.shuffle()
	_grenade_waves.resize(randi_range(mini(1, Balance.i("grenades")), Balance.i("grenades")))

func _update_grenade(delta: float) -> void:
	if _grenade_t > 0.0:
		_grenade_t -= delta
		if _grenade_t <= 0.0:
			_spawn_grenade()
	if not is_instance_valid(_grenade) or _grenade.is_queued_for_deletion():
		return
	var player = get_tree().get_first_node_in_group("player")
	if player and player.global_position.distance_to(_grenade.position) > GRENADE_FAR:
		_grenade.position = _free_spot(ahead_point())

func _spawn_wave() -> void:
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.set_wave(wave)
	if wave in _grenade_waves:
		_grenade_t = randf_range(1.0, GRENADE_DELAY)
	count = Balance.wave_count(wave)
	_set_mob_stats()
	var total := count
	if wave == LAST_WAVE:
		total = Balance.i("esc_count")
		_roll_boss_grenade()
		_spawn_boss()
	_release(total)

## Força das múmias que vão nascer: pela horda ou, com o Anúbis, pela escolta de número `_escort_n`.
func _set_mob_stats() -> void:
	if wave < LAST_WAVE:
		speed_mult = Balance.wave_speed(wave) / MOB_BASE_SPEED
		damage_raw = Balance.wave_damage(wave)
		hp_raw     = Balance.wave_hp(wave)
		return
	var speed := Balance.f("esc_speed")
	## teto para não passar do jogador (se a velocidade escolhida já for maior, fica nela)
	speed_mult = minf(speed * pow(1.0 + Balance.pct("esc_speed_up"), _escort_n), maxf(ESCORT_MAX_SPEED, speed)) / MOB_BASE_SPEED
	damage_raw = Balance.f("esc_dmg") * pow(1.0 + Balance.pct("esc_dmg_up"), _escort_n)
	hp_raw     = Balance.f("esc_hp") * pow(1.0 + Balance.pct("esc_hp_up"), _escort_n)

## Configurações mudadas no meio da partida: vale já para as vivas (velocidade, dano e vida na proporção)
## e para as próximas; a quantidade muda na próxima horda ou escolta.
func apply_balance(before: Dictionary) -> void:
	var old_hp := hp_raw
	_set_mob_stats()
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.is_in_group("boss"):
			continue
		e.speed_multiplier = speed_mult
		e.damage = int(damage_raw)
		if not is_equal_approx(old_hp, hp_raw):
			e.hp = maxi(1, roundi(e.hp * hp_raw / old_hp))
	var boss = get_tree().get_first_node_in_group("boss")
	if boss and not boss._dying:
		boss.apply_balance(before)

func _next_escort() -> void:
	_escort_n += 1
	_set_mob_stats()
	_release(mini(Balance.i("esc_count") + Balance.i("esc_step") * _escort_n, 500))
	_roll_boss_grenade()

func _roll_boss_grenade() -> void:
	if randf() < Balance.pct("esc_grenade"):
		_grenade_t = randf_range(1.0, GRENADE_DELAY)

func _release(total: int) -> void:
	var burst := mini(total, BURST)
	for i in burst:
		_spawn_one(spawn_point_near_player())
	_pending   = total - burst
	_per_tick  = maxi(1, ceili(_pending * TRICKLE_EVERY / TRICKLE_TIME))
	_trickle_t = TRICKLE_EVERY

func _spawn_boss() -> void:
	var boss = ENEMY_SCENE.instantiate()
	boss.set_script(BossScript)
	boss.max_hp      = Balance.i("boss_hp")
	boss.damage      = Balance.i("boss_dmg")
	boss.chase_speed = Balance.f("boss_speed")
	boss.position    = _free_spot(spawn_point_near_player())
	get_parent().add_child(boss)

func _spawn_one(pos: Vector2) -> void:
	var enemy = ENEMY_SCENE.instantiate()
	enemy.speed_multiplier = speed_mult
	enemy.damage           = int(damage_raw)
	enemy.hp               = int(hp_raw)
	enemy.position         = _free_spot(pos)
	get_parent().add_child(enemy)

## Não nasce dentro de água (oásis) nem de pirâmide/palmeira (usuário 14/12): testa o ponto
## (com folga de 40 px) e, se estiver ocupado, sorteia outro no anel.
## A colisão da múmia fica nos PÉS (~41 px abaixo do nó, escala 1,7): testa ali e no corpo.
## Também recusa ponto em cima do desenho de pirâmide/palmeira/oásis (a colisão deles só cobre a
## base; nascer na parte de cima do desenho parecia "em cima da pirâmide").
const ENEMY_FEET := Vector2(0, 41)

func _free_spot(pos: Vector2) -> Vector2:
	var p := pos
	for i in 20:
		if is_spot_free(p):
			return p
		p = spawn_point_near_player()
	return p

func is_spot_free(p: Vector2) -> bool:
	var space := get_viewport().get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = 28.0
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = 1 | 16
	for off in [ENEMY_FEET, Vector2.ZERO]:
		q.transform = Transform2D(0.0, p + off)
		if not space.intersect_shape(q, 1).is_empty():
			return false
	for prop in get_tree().get_nodes_in_group("prop"):
		var base: Vector2 = prop.get_meta("base", Vector2.INF)
		var r: float = prop.get_meta("radius", 0.0)
		## desenho fica acima da base: centro meio raio acima, folga de 30 px
		if (p + ENEMY_FEET).distance_to(base - Vector2(0, r * 0.5)) < r + 30.0:
			return false
	return true

## Mapa infinito: nasce num anel em volta do jogador, logo fora da tela.
const SPAWN_RING_MIN := 760.0
const SPAWN_RING_MAX := 900.0

func spawn_point_near_player() -> Vector2:
	var player = get_tree().get_first_node_in_group("player")
	var center: Vector2 = player.global_position if player else Vector2(640, 360)
	return center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(SPAWN_RING_MIN, SPAWN_RING_MAX)

## Ponto à frente de para onde o jogador anda (cone de 70°), fora da tela; parado = qualquer lado.
## Usado para trazer de volta múmias que ficaram para trás (senão a horda não acaba).
func ahead_point() -> Vector2:
	var player = get_tree().get_first_node_in_group("player")
	if player == null or player.velocity.length() < 1.0:
		return spawn_point_near_player()
	var ang: float = player.velocity.angle() + randf_range(-TRICKLE_SPREAD, TRICKLE_SPREAD) / 2.0
	return player.global_position + Vector2.RIGHT.rotated(ang) * randf_range(SPAWN_RING_MIN, SPAWN_RING_MAX)

## Leva aos poucos: sorteia frente ou atrás de para onde o jogador anda (parado = qualquer lado).
func _trickle_position() -> Vector2:
	var player = get_tree().get_first_node_in_group("player")
	if player == null or player.velocity.length() < 1.0:
		return spawn_point_near_player()
	var ang: float = player.velocity.angle() + randf_range(-TRICKLE_SPREAD, TRICKLE_SPREAD) / 2.0
	if randf() < 0.5:
		ang += PI
	return player.global_position + Vector2.RIGHT.rotated(ang) * randf_range(SPAWN_RING_MIN, SPAWN_RING_MAX)
