extends CharacterBody2D

const BASE_SPEED         := 42.0
const PATH_REFRESH       := 0.25   # segundos entre recálculos de rota
const WAYPOINT_THRESHOLD := 16.0   # distância para considerar waypoint atingido

# Configuráveis pelo WaveManager antes de adicionar ao mundo
var speed_multiplier := 1.0
var hp               := 3
var damage           := 10

var _path          : PackedVector2Array = []
var _path_index    := 0
var _path_timer    := 0.0
var _facing        := "south"
var _dying         := false
var _is_flashing   := false
var _damage_cooldown  := 0.0
var _player_in_area   := false

const DAMAGE_INTERVAL := 1.0
const MUMMY_LAYER     := 8
const BODY_SCALE      := 1.7
## Uma múmia só, de um tamanho só (~79 px; o herói tem ~74), em duas cores sorteadas, mesma força (usuário 16/12).
## scale: tamanho do desenho; down: desce o desenho até o pé cair na colisão; hit/hit_y: área de acerto (cabeça aos pés).
const SIZE := {"scale": 1.25, "down": 7, "hit": Vector2(22, 46), "hit_y": 7.8}
const ARTS := {"menor_clara": SIZE, "menor_escura": SIZE}
static var _hit_shapes := {}
static var _frames    := {}   ## SpriteFrames prontos por arte (todas as múmias usam o mesmo)
var art := ""
const GHOST_TIME      := 1.5
var _ghost_t := 0.0    ## > 0: atravessando as outras múmias para desencalhar
## Mapa infinito: múmia que ficou muito para trás reaparece em volta do jogador.
const RELOCATE_EXTRA := 290.0   ## px além do anel onde as múmias nascem (1050 em 16:9; era 1400: ficavam fora da tela e a horda nunca acabava, usuário 14/12)
const STUCK_LIMIT := 1.0     ## s quase parada querendo andar = presa num obstáculo (usuário 14/12)
var _stuck_t := 0.0

func _ready() -> void:
	$Visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   ## bote e agachada são por quadro de tela
	add_to_group("enemy")
	scale = Vector2.ONE * BODY_SCALE
	_setup_animations()
	$Visual.play("idle_south")
	_path_timer = randf() * PATH_REFRESH   ## espalha os cálculos de rota entre os quadros
	$HitArea.body_exited.connect(_on_hit_area_body_exited)

# --- Animações ---

func _setup_animations() -> void:
	art = ARTS.keys().pick_random()
	if not _frames.has(art):
		_frames[art] = _build_frames(art)
		preload("res://mummy_death.gd").parts_of(_frames[art])   ## recorta já, para a primeira morte não engasgar
	$Visual.sprite_frames = _frames[art]
	var a: Dictionary = ARTS[art]
	$Visual.scale  = Vector2.ONE * float(a.scale) / BODY_SCALE
	$Visual.offset = Vector2(0, a.down)
	if not _hit_shapes.has(a.hit):
		var box := RectangleShape2D.new()
		box.size = a.hit
		_hit_shapes[a.hit] = box
	$HitArea/AreaShape.shape = _hit_shapes[a.hit]
	$HitArea/AreaShape.position.y = a.hit_y
	## um ciclo do passo cobre ~51 px: acompanha a velocidade da horda para o pé não escorregar
	$Visual.speed_scale = clampf(BASE_SPEED * speed_multiplier / 51.0, 1.0, 2.4)

## Cada lado tem arte própria (usuário 15/12: nada de espelho).
static func _build_frames(id: String) -> SpriteFrames:
	var sf := SpriteFrames.new()
	for dir in ["south", "north", "east", "west"]:
		var base := "res://characters/mummy/%s/" % id
		sf.add_animation("idle_" + dir)
		sf.add_frame("idle_" + dir, load(base + dir + ".png"))
		sf.add_animation("walk_" + dir)
		sf.set_animation_loop("walk_" + dir, true)
		sf.set_animation_speed("walk_" + dir, 8)
		for i in 8:
			sf.add_frame("walk_" + dir, load(base + "walk/%s/frame_%03d.png" % [dir, i]))
	return sf

# --- Movimento (contorna o cenário; ver map.find_path) ---

func _physics_process(delta: float) -> void:
	if _dying:
		return
	_path_timer += delta
	if _path_timer >= PATH_REFRESH:
		_path_timer = 0.0
		_refresh_path()
	_follow_path()
	_contact_damage(delta)

## Bate quando está ao alcance (medido de pé a pé), uma vez por DAMAGE_INTERVAL. Precisa ficar
## WINDUP s ao alcance antes: passar correndo por ela não machuca.
const WINDUP := 0.25
var _reach_t := 0.0

func _contact_damage(delta: float) -> void:
	_damage_cooldown -= delta
	_reach_t = _reach_t + delta if _touching() else 0.0
	if _damage_cooldown > 0.0 or _reach_t < WINDUP:
		return
	var player = get_tree().get_first_node_in_group("player")
	if not player.is_blinking:
		player.take_hit(damage)
		_damage_cooldown = DAMAGE_INTERVAL
		_lunge(_to_player().normalized())

## Cerca o jogador o mais perto que o cano (~69 px) encosta sem varar, nunca em cima dele: colada, a bala nascia
## depois dela e atravessava (usuário 15/12). `side_dist` = raio do cerco; `reach` = alcance do golpe.
var side_dist := 72.0
var reach     := 94.0

## Vetor dos pés dela aos pés do jogador.
func _to_player() -> Vector2:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return Vector2.INF
	return player.get_node("CollisionShape2D").global_position - $CollisionShape2D.global_position

func _touching() -> bool:
	return _to_player().length() <= reach

## Já está na beira do cerco. As de trás continuam empurrando: ficam amontoadas (estilo Vampire Survivors).
func _in_place() -> bool:
	var dist := _to_player().length()
	return dist <= side_dist + 3.0 and dist >= side_dist - WAYPOINT_THRESHOLD

## Lugar no cerco: do lado de onde ela vem; se ali tiver obstáculo, o ângulo livre mais próximo.
func _side_spot(player_feet: Vector2, map: Node) -> Vector2:
	var d := _to_player()
	var ang := (-d).angle() if d.length() > 6.0 else float(get_instance_id() % 628) / 100.0
	for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4]:
		var spot: Vector2 = player_feet + Vector2.from_angle(ang + turn) * side_dist
		if not map.is_blocked(spot):
			return spot
	return player_feet

## Bote na direção do jogador na hora do golpe.
func _lunge(dir: Vector2) -> void:
	var tw := create_tween()
	tw.tween_property($Visual, "position", dir * 12.0, 0.08)
	tw.tween_property($Visual, "position", Vector2.ZERO, 0.16)

func _refresh_path() -> void:
	var player = get_tree().get_first_node_in_group("player")
	var map    = get_tree().get_first_node_in_group("map")
	if player == null or map == null:
		return
	var wm = get_tree().get_first_node_in_group("wave_manager")
	if wm and global_position.distance_to(player.global_position) > wm.ring_min() + RELOCATE_EXTRA:
		global_position = wm._free_spot(wm.ahead_point())
		reset_physics_interpolation()   ## reaparece na FRENTE de quem está correndo, em lugar livre
	## a rota é dos pés (onde fica a colisão), de pé a pé; volta para a posição do nó
	var feet: Vector2 = $CollisionShape2D.position * scale
	var player_feet: Vector2 = player.get_node("CollisionShape2D").global_position
	var new_path: PackedVector2Array = Transform2D(0.0, -feet) * map.find_path(global_position + feet, _side_spot(player_feet, map))
	if not new_path.is_empty():
		_path       = new_path
		_path_index = 1

func _follow_path() -> void:
	if _in_place() or _path.is_empty() or _path_index >= _path.size():
		velocity = Vector2.ZERO
		move_and_slide()
		if _touching():
			var d := _to_player()
			if absf(d.x) > absf(d.y):
				_facing = "east" if d.x > 0.0 else "west"
			else:
				_facing = "south" if d.y > 0.0 else "north"
		_facing = CharacterAnim.update_anim($Visual, Vector2.ZERO, _facing)
		return

	var to_next := _path[_path_index] - global_position
	var last := _path_index == _path.size() - 1
	if to_next.length() < (4.0 if last else WAYPOINT_THRESHOLD):
		_path_index += 1

	var want := to_next.normalized()
	var vel := want * BASE_SPEED * speed_multiplier
	velocity = vel
	var before := global_position
	move_and_slide()
	_check_stuck(before, vel)
	_facing = CharacterAnim.update_anim($Visual, vel, _facing)

## Rede de segurança: 1 s quase parada querendo andar. Longe do jogador reaparece em lugar livre fora
## da tela; perto, atravessa as outras múmias por um tempo (era o amontoado que prendia).
func _check_stuck(before: Vector2, vel: Vector2) -> void:
	var dt := get_physics_process_delta_time()
	if _ghost_t > 0.0:
		_ghost_t -= dt
		if _ghost_t <= 0.0:
			collision_mask |= MUMMY_LAYER
	if _to_player().length() < 170.0:
		_stuck_t = 0.0   ## fila em volta do jogador: parada é normal
		return
	if global_position.distance_to(before) < vel.length() * dt * 0.25:
		_stuck_t += dt
	else:
		_stuck_t = maxf(0.0, _stuck_t - dt)
	if _stuck_t < STUCK_LIMIT:
		return
	_stuck_t = 0.0
	var player = get_tree().get_first_node_in_group("player")
	var wm = get_tree().get_first_node_in_group("wave_manager")
	if player and wm and global_position.distance_to(player.global_position) > 700.0:
		global_position = wm._free_spot(wm.spawn_point_near_player())
		reset_physics_interpolation()
	elif collision_mask & MUMMY_LAYER:
		collision_mask &= ~MUMMY_LAYER
		_ghost_t = GHOST_TIME

# --- Vida e dano ---

func take_damage(amount: int = 1) -> void:
	if _dying:
		return
	hp -= amount
	_flash()
	if hp > 0:
		Sfx.play("enemy_hit")   ## mais suave (usuário 14/12)
	if hp <= 0:
		_die()

func _die() -> void:
	_dying = true
	Sfx.play("enemy_die", 0.0, 0.15)   ## sopro de areia, suave (de volta a pedido, 14/12)
	remove_from_group("enemy")
	set_physics_process(false)
	$CollisionShape2D.set_deferred("disabled", true)
	$HitArea/AreaShape.set_deferred("disabled", true)

	var wm = get_tree().get_first_node_in_group("wave_manager")
	if wm:
		wm.on_enemy_died()

	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.add_xp(Balance.i("xp_kill"))

	## explode em areia, com pedaços de faixa voando (usuário 15/12)
	var fx := preload("res://mummy_death.gd").new()
	fx.position = global_position
	get_parent().add_child(fx)
	fx.setup($Visual)
	queue_free()

func _flash() -> void:
	if _is_flashing:
		return
	_is_flashing = true
	$Visual.material = _hit_material()
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(self):
		$Visual.material = null
		_is_flashing = false

## Levando dano pisca em VERMELHO puro (preferência do usuário, 15/12). Por shader: multiplicar a cor
## sobre a pele bege dava laranja.
static var _hit_mat: ShaderMaterial

static func _hit_material() -> ShaderMaterial:
	if _hit_mat == null:
		_hit_mat = ShaderMaterial.new()
		_hit_mat.shader = Shader.new()
		_hit_mat.shader.code = "shader_type canvas_item; void fragment() { float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)); COLOR.rgb = vec3(0.25 + 0.75 * l, 0.05 * l, 0.06 * l); }"
	return _hit_mat

# --- Colisão com bala ou jogador ---

func _on_hit_area_body_entered(body: Node2D) -> void:
	if _dying or not is_instance_valid(body):
		return
	if body.is_in_group("bullet"):
		take_damage(body.damage)
		body.queue_free()
	elif body.is_in_group("player"):
		_player_in_area = true

func _on_hit_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_area = false
