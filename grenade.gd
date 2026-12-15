extends Area2D
## Granada: item raro, 1 ou 2 nas hordas 2 a 9, mais comum no Anúbis (`wave_manager`). Encostou, explode e limpa as múmias da tela (usuário 15/12).

const TEX := preload("res://props/grenade.png")
const ExplosionScript := preload("res://grenade_explosion.gd")
const K := 1.0

var _sprite: Sprite2D
var _t := 0.0

func _ready() -> void:
	collision_layer = 0
	collision_mask  = 2   ## jogador
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 34.0
	cs.shape = c
	add_child(cs)
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(K, K)
	add_child(_sprite)
	body_entered.connect(_on_body_entered)

## Flutua e brilha para chamar atenção no deserto.
func _process(delta: float) -> void:
	_t += delta
	_sprite.position.y = roundf(sin(_t * 3.0) * 4.0)
	_sprite.modulate = Color.WHITE.lerp(Color(1.7, 1.6, 1.2), 0.5 + 0.5 * sin(_t * 5.0))

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or is_queued_for_deletion():
		return
	var fx := ExplosionScript.new()
	fx.position = body.global_position
	get_tree().current_scene.add_child.call_deferred(fx)
	queue_free()
