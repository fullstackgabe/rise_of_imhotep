extends Node2D
## Vento do deserto (usuário 15/12): línguas de poeira rasteira e grãos de areia cruzando a tela, em rajadas; o som
## (`Sfx.wind`) sobe e desce junto.

## Poeira: ruído esticado na horizontal correndo com o vento, em degraus e pontilhado (pixel art).
## Presa ao mundo (não à tela), então passa direito quando o jogador anda.
const DUST := "
shader_type canvas_item;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 center = vec2(0.0);
uniform float gust = 0.5;
uniform float clock = 0.0;
uniform vec2 area = vec2(1360.0, 800.0);
const float PX = 3.0;
void fragment() {
	vec2 cell = floor((center + (UV - 0.5) * area) / PX);
	vec2 w = cell * PX;
	float big = texture(noise, vec2(w.x / 1500.0 - clock * 0.22, w.y / 520.0 + sin(w.x * 0.004 + clock * 0.5) * 0.04)).r;
	float small = texture(noise, vec2(w.x / 620.0 - clock * 0.60, w.y / 210.0 + big * 0.5)).r;
	float d = big * 0.62 + small * 0.38;
	float k = smoothstep(mix(0.66, 0.46, gust), mix(0.95, 0.80, gust), d);
	k = floor(k * 5.0 + mod(cell.x + cell.y, 2.0) * 0.5) / 5.0;
	COLOR = vec4(mix(vec3(0.80, 0.60, 0.37), vec3(0.98, 0.87, 0.65), small), clamp(k, 0.0, 1.0) * 0.55);
}"

var _dust: Sprite2D
var _dust_mat: ShaderMaterial
var _grains: CPUParticles2D
const Props := preload("res://props.gd")
var _clock := 0.0   ## relógio da poeira e dos coqueiros: para junto com a pausa
var _t := randf() * 100.0

func _ready() -> void:
	z_index = 3   ## por cima de personagens e cenário, embaixo do HUD
	_dust = Sprite2D.new()
	_dust.texture = _grain_texture()
	_dust_mat = ShaderMaterial.new()
	_dust_mat.shader = Shader.new()
	_dust_mat.shader.code = DUST
	_dust_mat.set_shader_parameter("noise", preload("res://tiles/wind_noise.png"))
	_dust.material = _dust_mat
	add_child(_dust)
	_grains = _emitter(70, _grain_texture(), 260.0, 460.0, 3.0)
	get_viewport().size_changed.connect(_fit)
	_fit()
	Sfx.play_wind()

## Cobre a tela toda, de qualquer formato, com folga de 40 px.
func _fit() -> void:
	var area := get_viewport_rect().size + Vector2(80, 80)
	_dust.scale = area
	_dust_mat.set_shader_parameter("area", area)
	_grains.emission_rect_extents = Vector2(area.x / 2.0 + 20.0, area.y / 2.0 + 40.0)

func _exit_tree() -> void:
	Sfx.stop_wind()

func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_2d()
	if cam:
		global_position = cam.get_screen_center_position()
	## rajada: 0 (calmaria) a 1 (forte), sem período evidente
	var gust := clampf(0.5 + 0.38 * sin(_t * 0.55) + 0.25 * sin(_t * 1.37 + 1.0), 0.0, 1.0)
	_dust_mat.set_shader_parameter("gust", gust)
	_clock += delta
	_dust_mat.set_shader_parameter("clock", _clock)
	Props.sway_palms(get_tree().get_nodes_in_group("palm"), delta, gust, _clock)
	_dust_mat.set_shader_parameter("center", global_position)
	_grains.modulate.a = 0.3 + 0.7 * gust
	_grains.speed_scale  = 0.75 + 0.5 * gust
	Sfx.set_wind(gust)

func _emitter(amount: int, tex: Texture2D, vmin: float, vmax: float, size: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = amount
	p.lifetime = 1.8
	p.preprocess = 1.8
	p.randomness = 0.5
	p.local_coords = false
	p.position = Vector2(-450, 0)   ## nasce antes e atravessa a tela
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(700, 440)
	p.direction = Vector2.RIGHT
	p.spread = 14.0
	p.gravity = Vector2(0, 12)
	p.orbit_velocity_min = -0.02   ## grãos ondulam em vez de ir retos
	p.orbit_velocity_max = 0.02
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.scale_amount_min = size
	p.scale_amount_max = size
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color.WHITE)
	fade.add_point(0.7, Color.WHITE)
	p.color_ramp = fade
	add_child(p)
	return p

func _grain_texture() -> Texture2D:
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.66, 0.46, 0.26, 0.75))
	return ImageTexture.create_from_image(img)
