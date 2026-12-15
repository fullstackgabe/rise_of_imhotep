extends "res://enemy.gd"
## Anúbis, chefe da última horda (10). Persegue o jogador e, a cada `Balance.boss_charge` s,
## para, se agacha tremendo (aviso) e investe em linha reta na direção travada no aviso.

const BOSS_SCALE   := 2.6
const WARN_TIME    := 0.8
const CHARGE_TIME  := 0.7
const CHARGE_SPEED := 720.0

## Fúria: com pouca vida fica mais rápido, investe mais vezes e avisa por menos tempo (usuário 15/12).
## (vida em que começa e velocidade: `Balance.rage_at` e `rage_speed`)
const RAGE_EVERY   := 1.8
const RAGE_WARN    := 0.55

## Machadada (usuário 15/12): perto do jogador, para, levanta o machado e bate. O dano sai no quadro em
## que a lâmina desce, só em quem ainda estiver no alcance e na frente dele. Só encostar não machuca.
const ATTACK_START := 105.0   # distância pé a pé para começar o golpe
const ATTACK_REACH := 135.0   # alcance da lâmina na hora do dano
const ATTACK_ARC   := 0.25    # cosseno mínimo entre o golpe e o jogador (~75° para cada lado)
const RAGE_ATTACK  := 0.67    # na fúria, o tempo entre golpes (`Balance.boss_attack`) cai para isto
const ATTACK_FPS   := 8.0
const ATTACK_HIT_FRAME := 4   # quadro em que a lâmina desce (igual em todas as direções)
const AXE_DB       := -13.0
const SWING_LEAD   := 0.2     # o assobio do machado começa antes do impacto

enum State { CHASE, WARN, CHARGE, ATTACK }

var max_hp       := 2500
var chase_speed  := 135.0
var _raging      := false
var _smoke       : CPUParticles2D
var _state       := State.CHASE
var _state_t     := Balance.f("boss_charge")
var _flash_t     := 0.0
var _attack_cd   := 0.0
var _attack_t    := 0.0     # s desde o começo do golpe
var _attack_rate := 1.0
var _attack_dir  := Vector2.ZERO
var _swung       := false
var _struck      := false
var _charge_dir  := Vector2.ZERO

func _ready() -> void:
	speed_multiplier = chase_speed / BASE_SPEED
	super()
	scale = Vector2(BOSS_SCALE, BOSS_SCALE)
	add_to_group("boss")
	side_dist = 85.0
	_add_smoke()
	_add_glitter()
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = Shader.new()
	_flash_mat.shader.code = FLASH
	$Visual.material = _flash_mat
	## não esbarra nas múmias (a escolta prendia ele), só no cenário e na água
	collision_layer = 0
	collision_mask  = 1 | 16
	hp = max_hp
	_hud_call("show_boss", [max_hp])
	Sfx.play("boss_spawn", -8.0, 0.0)   ## grita ao aparecer

## Fumaça vermelha e preta subindo do corpo: só na fúria, é o sinal de que ele está nervoso (usuário 15/12).
func _add_smoke() -> void:
	var p := CPUParticles2D.new()
	p.texture = preload("res://sand_death.gd")._soft()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = 26
	p.lifetime = 1.1
	p.local_coords = false   ## fica para trás quando ele anda: vira um rastro
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(13, 20)
	p.position = Vector2(0, 6)
	p.direction = Vector2.UP
	p.spread = 25.0
	p.gravity = Vector2(0, -30)
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 35.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var fade := Gradient.new()
	fade.set_color(0, Color(0.05, 0.02, 0.08, 0.55))
	fade.set_color(1, Color(0.12, 0.02, 0.05, 0.0))
	p.color_ramp = fade
	p.show_behind_parent = true
	p.emitting = false
	add_child(p)
	move_child(p, 0)
	_smoke = p

## Faíscas de brilho na armadura dourada (só na forma normal).
var _glitter: CPUParticles2D

func _add_glitter() -> void:
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	for k in 7:   ## estrela de 4 pontas
		var a := 1.0 - absf(k - 3) / 4.0
		img.set_pixel(k, 3, Color(1, 0.97, 0.8, a))
		img.set_pixel(3, k, Color(1, 0.97, 0.8, a))
	var p := CPUParticles2D.new()
	p.texture = ImageTexture.create_from_image(img)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = 4
	p.lifetime = 0.55
	p.randomness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(11, 17)
	p.position = Vector2(0, -6)
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0))
	grow.add_point(Vector2(0.4, 1))
	grow.add_point(Vector2(1, 0))
	p.scale_amount_curve = grow
	add_child(p)
	_glitter = p

func _setup_animations() -> void:
	var sf := SpriteFrames.new()
	CharacterAnim.setup_walk_dirs(sf, "anubis", 8)
	for dir in ["south", "north", "east", "west"]:
		var anim: String = "attack_" + dir
		sf.add_animation(anim)
		sf.set_animation_loop(anim, false)
		sf.set_animation_speed(anim, ATTACK_FPS)
		for i in 8:
			sf.add_frame(anim, load("res://characters/anubis/attack/%s/frame_%03d.png" % [dir, i]))
	$Visual.sprite_frames = sf

func _physics_process(delta: float) -> void:
	if _dying:
		return
	_state_t -= delta
	_attack_cd -= delta
	_flash_t -= delta
	_flash_mat.set_shader_parameter("white", 0.85 if _flash_t > 0.0 and _raging else 0.0)
	_flash_mat.set_shader_parameter("red", 1.0 if _flash_t > 0.0 and not _raging else 0.0)
	match _state:
		State.CHASE:
			super(delta)
			$Visual.flip_h = false   ## o Anúbis tem sprite próprio para leste
			if _attack_cd <= 0.0 and _to_player().length() < ATTACK_START:
				_start_attack()
			elif _state_t <= 0.0 and _player_distance() < 600.0:
				_start_warn()
			return
		State.WARN:
			_crouch()
			if _state_t <= 0.0:
				_state = State.CHARGE
				_state_t = CHARGE_TIME
				Sfx.play("boss_charge", -8.0, 0.08)
				$Visual.position = Vector2.ZERO
				$Visual.scale = Vector2(0.94, 1.08)   ## esticado no salto
				$Visual.speed_scale = 2.5
		State.CHARGE:
			velocity = _charge_dir * CHARGE_SPEED
			move_and_slide()
			_facing = CharacterAnim.update_anim($Visual, _charge_dir, _facing)
			if _state_t <= 0.0:
				_state = State.CHASE
				$Visual.scale = Vector2.ONE
				_state_t = _charge_every()
				modulate = Color.WHITE
				$Visual.speed_scale = 1.6 if _raging else 1.0
		State.ATTACK:
			_attack(delta)
			return
	_contact_damage(delta)

func _lunge(_dir: Vector2) -> void:
	pass   ## quem bate é o machado

## Encostar só machuca durante o salto; andando, quem bate é o machado.
func _contact_damage(delta: float) -> void:
	_damage_cooldown -= delta
	if _state != State.CHARGE or not _player_in_area or _damage_cooldown > 0.0:
		return
	var player = get_tree().get_first_node_in_group("player")
	if player and not player.is_blinking:
		player.take_hit(damage)
		_damage_cooldown = DAMAGE_INTERVAL

func _start_attack() -> void:
	_state = State.ATTACK
	_attack_cd = Balance.f("boss_attack") * (RAGE_ATTACK if _raging else 1.0)
	_attack_rate = 1.4 if _raging else 1.0
	_attack_t = 0.0
	_swung = false
	_struck = false
	_attack_dir = _to_player().normalized()
	_facing = CharacterAnim.update_anim($Visual, _attack_dir, _facing)
	$Visual.speed_scale = _attack_rate
	$Visual.play("attack_" + _facing)

func _attack(delta: float) -> void:
	_attack_t += delta
	var hit_at: float = ATTACK_HIT_FRAME / (ATTACK_FPS * _attack_rate)
	if not _swung and _attack_t >= hit_at - SWING_LEAD:
		_swung = true
		Sfx.play("boss_axe", AXE_DB, 0.05)
	if not _struck and _attack_t >= hit_at:
		_struck = true
		var to := _to_player()
		if to.length() < ATTACK_REACH and (to.length() < 40.0 or to.normalized().dot(_attack_dir) > ATTACK_ARC):
			get_tree().get_first_node_in_group("player").take_hit(damage)
	if _attack_t >= 8.0 / (ATTACK_FPS * _attack_rate):
		_state = State.CHASE
		$Visual.speed_scale = 1.6 if _raging else 1.0

## Configurações mudadas no meio da luta: a vida muda na proporção do que ele já perdeu.
func apply_balance(before: Dictionary) -> void:
	damage = Balance.i("boss_dmg")
	speed_multiplier = Balance.f("rage_speed" if _raging else "boss_speed") / BASE_SPEED
	if Balance.f("boss_hp") != before["boss_hp"]:
		hp = maxi(1, roundi(float(hp) / max_hp * Balance.f("boss_hp")))
		max_hp = Balance.i("boss_hp")
		_hud_call("show_boss", [max_hp])
		_hud_call("set_boss_hp", [hp])
		if _raging:
			_hud_call("boss_rage", [])

func _charge_every() -> float:
	var every := Balance.f("boss_charge")
	return minf(every, RAGE_EVERY) if _raging else every

func _start_warn() -> void:
	var player = get_tree().get_first_node_in_group("player")
	_state = State.WARN
	_state_t = RAGE_WARN if _raging else WARN_TIME
	_charge_dir = global_position.direction_to(player.global_position)
	_facing = CharacterAnim.update_anim($Visual, _charge_dir, _facing)
	$Visual.play("idle_" + _facing)

## Agacha e treme cada vez mais até saltar. O pé fica no lugar.
func _crouch() -> void:
	var k := 1.0 - clampf(_state_t / (RAGE_WARN if _raging else WARN_TIME), 0.0, 1.0)
	var squash := 0.18 * minf(k * 2.0, 1.0)
	$Visual.scale = Vector2(1.0 + squash * 0.6, 1.0 - squash)
	$Visual.position = Vector2(randf_range(-1.0, 1.0) * k, 28.0 * squash)

func _player_distance() -> float:
	var player = get_tree().get_first_node_in_group("player")
	return global_position.distance_to(player.global_position) if player else INF

## Levando dano: na forma normal pisca em vermelho, igual à múmia; na fúria, que já é vermelha, em branco
## (usuário 15/12). O aviso da investida não usa cor.
## Com tiro sem parar, acende e apaga em vez de ficar branco direto.
const FLASH_ON  := 0.07
const FLASH_OFF := 0.07
const FLASH := "
shader_type canvas_item;
uniform float white = 0.0;
uniform float red = 0.0;
uniform float rage = 0.0;   // fúria: mesma arte em vermelho puro, pela claridade (o ouro não vira laranja)
void fragment() {
	// reflexo que corre na diagonal, só nos pixels de ouro da armadura
	if (rage < 0.5 && COLOR.r > 0.3 && COLOR.r > COLOR.b + 0.2 && COLOR.g > COLOR.r * 0.58) {
		vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
		float d = px.x + px.y * 0.7 - mod(TIME * 62.0, 210.0);
		float shine = step(abs(d), 2.5) + 0.55 * step(abs(d + 7.0), 1.0);
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.98, 0.86), min(shine, 1.0) * 0.8);
	}
	float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	COLOR.rgb = mix(COLOR.rgb, vec3(0.14 + l * 1.25, l * 0.10, l * 0.12), rage);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.45 + 0.55 * l, 0.05 * l, 0.06 * l), red);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), white);
}"
var _flash_mat: ShaderMaterial

func _flash() -> void:
	if _flash_t <= -FLASH_OFF:
		_flash_t = FLASH_ON

func take_damage(amount: int = 1) -> void:
	super(amount)
	_hud_call("set_boss_hp", [maxi(hp, 0)])
	if not _raging and not _dying and hp <= max_hp * Balance.pct("rage_at"):
		_start_rage()

func _start_rage() -> void:
	_raging = true
	_glitter.emitting = false
	_flash_mat.set_shader_parameter("rage", 1.0)
	speed_multiplier = Balance.f("rage_speed") / BASE_SPEED
	_state_t = minf(_state_t, _charge_every())
	if _state != State.ATTACK:
		$Visual.speed_scale = maxf($Visual.speed_scale, 1.6)
	var fade := Gradient.new()   ## fumaça vermelha
	fade.set_color(0, Color(0.75, 0.02, 0.05, 0.7))
	fade.set_color(1, Color(0.1, 0.0, 0.0, 0.0))
	_smoke.color_ramp = fade
	_smoke.speed_scale = 1.6
	_smoke.emitting = true
	_hud_call("boss_rage", [])
	Sfx.play("boss_rage", -7.0, 0.0)

func _die() -> void:
	if _dying:
		return
	_dying = true
	remove_from_group("enemy")   ## a arma para de mirar; fica no grupo `boss` até a morte terminar
	set_physics_process(false)
	_flash_mat.set_shader_parameter("white", 0.0)
	_flash_mat.set_shader_parameter("red", 0.0)
	_glitter.emitting = false
	$CollisionShape2D.set_deferred("disabled", true)
	$HitArea/AreaShape.set_deferred("disabled", true)
	_hud_call("hide_boss", [])
	Sfx.play("boss_die", -3.5, 0.0)
	_death_animation()

## Morte: grita tremendo e piscando, se desfaz de cima para baixo em cinza negra e estoura em areia.
const SCREAM_TIME   := 1.5
const DISSOLVE_TIME := 1.7
const DISSOLVE := "
shader_type canvas_item;
uniform float cut = -0.1;
void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	float n = fract(sin(dot(px, vec2(12.9898, 78.233))) * 43758.5453);
	float edge = UV.y + (n - 0.5) * 0.16 - cut;
	if (edge < 0.0) { discard; }
	float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	COLOR.rgb = vec3(0.14 + l * 1.25, l * 0.10, l * 0.12);
	if (edge < 0.05) { COLOR.rgb = vec3(1.0, 0.05, 0.08); }
}"

func _death_animation() -> void:
	var vis := $Visual as AnimatedSprite2D
	vis.play("idle_south")
	vis.flip_h = false
	_flash_mat.set_shader_parameter("rage", 1.0)
	_smoke.emitting = true
	_smoke.speed_scale = 2.0
	var t := 0.0
	while t < SCREAM_TIME:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		t += get_process_delta_time()
		var k := t / SCREAM_TIME
		vis.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (1.0 + 2.0 * k)
		vis.scale = Vector2.ONE * (1.0 + 0.12 * k)
		modulate = Color(2.2, 1.0, 1.0) if fmod(t, 0.16) > 0.08 else Color.WHITE
	vis.position = Vector2.ZERO
	modulate = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = DISSOLVE
	vis.material = mat
	t = 0.0
	while t < DISSOLVE_TIME:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		t += get_process_delta_time()
		mat.set_shader_parameter("cut", lerpf(-0.1, 1.1, t / DISSOLVE_TIME))
	var fx := preload("res://sand_death.gd").new()
	fx.position = global_position
	get_parent().add_child(fx)
	fx.setup(vis)
	remove_from_group("boss")
	_hud_call("add_xp", [Balance.i("xp_kill")])
	var wm = get_tree().get_first_node_in_group("wave_manager")
	if wm:
		wm.on_enemy_died()
	queue_free()

func _hud_call(method: String, args: Array) -> void:
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.callv(method, args)
