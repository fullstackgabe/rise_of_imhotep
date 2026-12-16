extends Area2D
## Granada: item raro, 1 ou 2 nas hordas 2 a 9, mais comum no Anúbis (`wave_manager`). Encostou, explode e limpa as múmias da tela (usuário 15/12).

const TEX  := preload("res://props/grenade_buried.png")   ## tools/grenade_sand.py
const SAND := preload("res://props/grenade_sand.png")
const ExplosionScript := preload("res://grenade_explosion.gd")
const K := 1.2   ## 1.0 = "muito pequena", 1.4 ainda grande (usuário 16/12)
## Setinha vermelha apontando para ela, subindo e descendo (usuário 16/12): r vermelho, l luz, d sombra, # contorno
const ARROW := [
	"..#####..",
	"..#lrd#..",
	"..#lrd#..",
	"..#lrd#..",
	"###lrd###",
	"#lrrrrrd#",
	".#lrrrd#.",
	"..#lrd#..",
	"...#r#...",
	"....#....",
]
const ARROW_PX  := 2.0
const ARROW_Y   := -42.0   ## centro da seta; a ponta para logo acima da granada
const ARROW_BOB := 5.0

var _sprite: Sprite2D
var _arrow: Sprite2D
static var _arrow_tex: Texture2D
var _t := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   ## a setinha anda por quadro de tela
	collision_layer = 0
	collision_mask  = 2   ## jogador
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 36.0
	cs.shape = c
	add_child(cs)
	_sprite = _add_sprite(TEX)
	_add_sprite(SAND)
	if _arrow_tex == null:
		_arrow_tex = _make_arrow()
	_arrow = _add_sprite(_arrow_tex)
	_arrow.scale = Vector2.ONE * ARROW_PX
	_arrow.z_index = 2   ## por cima das múmias, para achar a granada no meio da horda
	_arrow.position.y = ARROW_Y
	body_entered.connect(_on_body_entered)

static func _make_arrow() -> Texture2D:
	var cols := {"r": Color("e0201c"), "l": Color("ff6a55"), "d": Color("a01014"), "#": Color("2a0a0a")}
	var img := Image.create(ARROW[0].length(), ARROW.size(), false, Image.FORMAT_RGBA8)
	for y in ARROW.size():
		for x in ARROW[y].length():
			if cols.has(ARROW[y][x]):
				img.set_pixel(x, y, cols[ARROW[y][x]])
	return ImageTexture.create_from_image(img)

func _add_sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(K, K)
	add_child(s)
	return s

## Meio enterrada e parada (usuário 15/12: "como se tivesse na areia", "sem o efeito de pulo"); só o metal brilha.
func _process(delta: float) -> void:
	_t += delta
	_sprite.modulate = Color.WHITE.lerp(Color(1.3, 1.28, 1.15), 0.5 + 0.5 * sin(_t * 5.0))
	_arrow.position.y = ARROW_Y + sin(_t * 5.0) * ARROW_BOB

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or is_queued_for_deletion():
		return
	var fx := ExplosionScript.new()
	fx.position = body.global_position
	get_tree().current_scene.add_child.call_deferred(fx)
	queue_free()
