extends Node2D
## Explosão da granada: bola de fogo em pixel art que cresce do jogador até a borda da tela, vira
## fumaça e some. Mata cada múmia DENTRO da tela quando o fogo a alcança; não afeta o Anúbis (usuário 15/12).

const TIME        := 0.5     # s até o fogo cobrir a tela
const FADE        := 0.9     # s de fumaça se desfazendo
const RADIUS      := 900.0

const FIRE := "
shader_type canvas_item;
render_mode unshaded;
uniform float grow = 0.0;   // 0..1 raio do fogo
uniform float cool = 0.0;   // 0..1 fogo virando fumaça
uniform float seed = 0.0;
const float SIZE = 1800.0;
const float PX = 5.0;       // tamanho do pixel da arte

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 19.0) * 0.15; }

void fragment() {
	vec2 cell = floor((UV - 0.5) * SIZE / PX);
	vec2 p = cell * PX;
	float d = length(p) / (SIZE * 0.5);
	vec2 dir = p / max(length(p), 1.0);
	float n = fbm(p / 95.0 - dir * (grow * 1.5 + cool * 0.8));
	float inside = grow * 1.25 - d + (n - 0.5) * 0.5;
	float dither = mod(cell.x + cell.y, 2.0) * 0.05;
	// 0 = branco quente na frente do fogo; cresce para dentro e com o tempo
	float heat = inside * 0.75 + cool * 1.25 + (0.5 - n) * 0.7 + dither;
	vec4 c;
	if (heat < 0.12) c = vec4(1.0, 0.97, 0.80, 1.0);
	else if (heat < 0.30) c = vec4(1.0, 0.82, 0.30, 1.0);
	else if (heat < 0.50) c = vec4(0.98, 0.54, 0.13, 1.0);
	else if (heat < 0.70) c = vec4(0.78, 0.25, 0.08, 0.95);
	else if (heat < 0.90) c = vec4(0.38, 0.15, 0.10, 0.85);
	else c = vec4(0.17, 0.12, 0.12, 0.7);
	// a fumaça se abre em buracos até sumir
	if (inside < 0.0 || n < cool * 1.15 - 0.2) c.a = 0.0;
	COLOR = c;
}"

var _t := 0.0
var _targets: Array = []
var _mat: ShaderMaterial

func _ready() -> void:
	z_index = 5
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	for e in get_tree().get_nodes_in_group("enemy"):
		if view.has_point(e.global_position) and not e.is_in_group("boss"):
			_targets.append(e)
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var quad := Sprite2D.new()
	quad.texture = ImageTexture.create_from_image(img)
	quad.scale = Vector2.ONE * RADIUS * 2.0
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = FIRE
	_mat.set_shader_parameter("seed", randf() * 10.0)
	quad.material = _mat
	add_child(quad)
	Sfx.play("explosion", -4.0, 0.03)

func _process(delta: float) -> void:
	_t += delta
	var g := minf(_t / TIME, 1.0)
	_mat.set_shader_parameter("grow", g)
	_mat.set_shader_parameter("cool", clampf((_t - TIME * 0.6) / FADE, 0.0, 1.0))
	for e in _targets.duplicate():
		if not is_instance_valid(e):
			_targets.erase(e)
		elif g >= 1.0 or e.global_position.distance_to(global_position) <= RADIUS * g:
			_targets.erase(e)
			e.take_damage(e.hp)
	var cam := get_viewport().get_camera_2d()
	var shake := 9.0 * (1.0 - clampf(_t / 0.6, 0.0, 1.0))
	if cam:
		cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round()
	if _t >= TIME * 0.6 + FADE:
		queue_free()
