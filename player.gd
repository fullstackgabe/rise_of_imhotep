extends CharacterBody2D

const WALK_FPS  := 16   ## na velocidade inicial; acompanha os upgrades (pé não patina)
const WALK_SPEED := 200.0
const GunScript := preload("res://gun.gd")
const JoystickScript := preload("res://virtual_joystick.gd")
const AIM_RANGE := 600.0  # alcance máximo da mira automática, em pixels

var is_blinking  := false
var _fire_timer  := 0.0
var _regen_timer := 0.0
var _facing      := "south"
var _gun         : Node2D
var _joystick    : CanvasLayer   # joystick virtual de toque/clique
var _move_target := Vector2.ZERO  # toque rápido: anda até esse ponto do mundo
var _has_target  := false
var _stuck_t     := 0.0           # parado contra um objeto → desiste do destino

func _ready() -> void:
	add_to_group("player")
	var sf := SpriteFrames.new()
	CharacterAnim.setup_walk_dirs(sf, PlayerStats.selected_character, WALK_FPS)
	$Visual.sprite_frames = sf
	$Visual.play("idle_south")
	_gun = GunScript.new()
	_gun.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   ## vira de lado na hora, sem amassar
	add_child(_gun)
	_gun.aim_dir(PI / 2.0, _facing)   ## já começa apontada para onde ele olha
	## Celular: joystick virtual. PC: só teclado (WASD + setas).
	## No editor, testar com Project Settings → Input Devices → Pointing → Emulate Touch From Mouse.
	if DisplayServer.is_touchscreen_available():
		_joystick = JoystickScript.new()
		add_child(_joystick)
		_joystick.tapped.connect(_on_tap)

# --- Movimento ---

func _physics_process(delta: float) -> void:
	var direction := Vector2(
		clampf(Input.get_axis("ui_left", "ui_right") + _key_axis(KEY_A, KEY_D), -1.0, 1.0),
		clampf(Input.get_axis("ui_up", "ui_down") + _key_axis(KEY_W, KEY_S), -1.0, 1.0)
	)
	var stick := Gamepad.stick()
	if stick != Vector2.ZERO:
		direction = stick   ## analógico: direção exata, não só 8 lados
	if direction == Vector2.ZERO and _joystick:
		direction = _joystick.direction
	if direction != Vector2.ZERO:
		_has_target = false          # teclado/joystick cancelam o "andar até aqui"
	elif _has_target:
		var to := _move_target - global_position
		if to.length() < 10.0:
			_has_target = false
		else:
			direction = to.normalized()
	velocity = direction.normalized() * PlayerStats.speed if direction != Vector2.ZERO else Vector2.ZERO
	var before := global_position
	move_and_slide()
	if _has_target:
		_stuck_t = _stuck_t + delta if global_position.distance_to(before) < 0.5 else 0.0
		if _stuck_t > 0.4:
			_has_target = false
	_facing = CharacterAnim.update_anim($Visual, direction, _facing)
	$Visual.speed_scale = clampf(PlayerStats.speed / WALK_SPEED, 0.8, 1.5)

	# Mira automática: aponta e atira no inimigo mais próximo (estilo Brotato)
	var target := _nearest_enemy()
	if target:
		_gun.aim_at(target.global_position, _facing)
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = PlayerStats.fire_rate
			_gun.shoot()
	else:
		_fire_timer = 0.0  # pronto para atirar assim que um inimigo aparecer
		_gun.aim_dir(FACING_ANGLE[_facing], _facing)

	_regen_timer += delta
	if _regen_timer >= PlayerStats.regen_rate:
		_regen_timer = 0.0
		var hud = get_tree().get_first_node_in_group("hud")
		if hud:
			hud.heal(PlayerStats.regen_hp)

## WASD além das setas. Tecla física: no teclado AZERTY etc. fica na mesma posição.
func _key_axis(neg: Key, pos: Key) -> float:
	return float(Input.is_physical_key_pressed(pos)) - float(Input.is_physical_key_pressed(neg))

# --- Mira automática ---

## Só mira em quem dá para acertar: pula múmia com a base de uma pirâmide/palmeira
## no caminho (raio contra a camada do cenário, a mesma que segura as balas).
const SHOT_BLOCK_MASK := 1

## Sem alvo, a arma aponta para onde o jogador está virado.
const FACING_ANGLE := {"east": 0.0, "south": PI / 2.0, "west": PI, "north": -PI / 2.0}

func _nearest_enemy() -> Node2D:
	var nearest: Node2D = null
	# Inicia com o alcance máximo ao quadrado: inimigos além disso são ignorados
	var nearest_dist := AIM_RANGE * AIM_RANGE
	var view := screen_rect()
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e):
			continue
		if not view.has_point(e.global_position):
			continue   ## só atira em quem está na tela (usuário 15/12)
		var d := global_position.distance_squared_to(e.global_position)
		if d < nearest_dist and _has_line_of_fire(e.global_position):
			nearest_dist = d
			nearest = e
	return nearest

## Parte do mundo que aparece na tela agora.
func screen_rect() -> Rect2:
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()

func _has_line_of_fire(target: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(_gun.global_position, target, SHOT_BLOCK_MASK)
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()

# --- Receber dano ---

func take_hit(damage: int) -> void:
	if is_blinking:
		return
	is_blinking = true
	var effective: int = maxi(ceili(damage * Balance.pct("min_damage")), damage - PlayerStats.resistance)
	var hud = get_tree().get_first_node_in_group("hud")
	## "uf" grave no Jack, agudo na Nadia (usuário 14/12)
	Sfx.play("player_hurt_f" if PlayerStats.selected_character == "evelyn" else "player_hurt")
	if hud:
		hud.take_damage(effective)
	_do_blink()

## Invulnerável enquanto pisca: 3 piscadas de 0.2 s = 0.6 s (era 6 × 0.24 = ~1.4 s).
func _do_blink() -> void:
	for i in 3:
		modulate.a = 0.2
		await get_tree().create_timer(0.1).timeout
		modulate.a = 1.0
		await get_tree().create_timer(0.1).timeout
	is_blinking = false

## Toque rápido na tela (joystick): converte a posição da tela para o mundo e anda até lá.
func _on_tap(screen_pos: Vector2) -> void:
	_move_target = get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	_has_target = true
	_stuck_t = 0.0
