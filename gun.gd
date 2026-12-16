extends Node2D

const BULLET     = preload("res://bullet.tscn")
const GUN_SCALE  = 0.7
const MUZZLE := Vector2(31, -2)     # ponta do cano no desenho (px da arte, a partir do centro): vale também com a arma virada
const BULLET_HALF := 7.0            # meia bala na tela: a traseira dela sai encostada na ponta

var _sprite : Sprite2D

func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://tiles/gun.png")
	_sprite.centered = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(GUN_SCALE, GUN_SCALE)
	_sprite.position = Vector2(12, 2)
	add_child(_sprite)

func aim_at(world_pos: Vector2, facing: String) -> void:
	aim_dir((world_pos - global_position).angle(), facing)

## Aponta para o ângulo `angle` (radianos). `facing` é a direção do sprite do jogador.
func aim_dir(angle: float, facing: String) -> void:
	rotation = angle
	# Quando aponta para a esquerda, inverte Y para não ficar de ponta-cabeça
	var pointing_left := absf(rotation) > PI * 0.5
	_sprite.scale.y = -GUN_SCALE if pointing_left else GUN_SCALE
	_update_layer(facing)

## A arma desenha na mesma camada do jogador (sem z_index próprio, senão aparece por
## cima de pirâmide/palmeira com o jogador escondido atrás). De costas (sprite north) ela
## fica atrás do corpo: vira o primeiro filho do jogador, antes do sprite (`Visual`);
## de frente ou de lado, na frente. Atira para qualquer lado em todos os casos.
var _behind := false

func _update_layer(facing: String) -> void:
	var behind := facing == "north"
	if behind == _behind:
		return
	_behind = behind
	get_parent().move_child(self, 0 if behind else -1)

## A bala sai da ponta do cano; se houver inimigo entre o corpo e a ponta, sai já em cima dele
## (senão atravessava quem estivesse colado).
func _bullet_start() -> Vector2:
	var muzzle := _sprite.to_global(MUZZLE) + Vector2.RIGHT.rotated(rotation) * BULLET_HALF
	var near := []
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.global_position.distance_to(global_position) < 200.0:
			var area: CollisionShape2D = e.get_node("HitArea/AreaShape")
			var size: Vector2 = area.shape.size * area.global_scale.abs()
			near.append(Rect2(area.global_position - size * 0.5, size))
	for i in 10:
		var p := global_position.lerp(muzzle, i / 10.0)
		for r: Rect2 in near:
			if r.has_point(p):
				return p
	return muzzle

func shoot() -> void:
	var dir := Vector2.RIGHT.rotated(rotation)
	var bullet = BULLET.instantiate()
	bullet.direction = dir
	## o jogador é desenhado um passo da física atrás (interpolação): sem descontar, andando a bala sai fora do cano
	bullet.position = _bullet_start() - get_parent().velocity * get_physics_process_delta_time()
	get_tree().current_scene.add_child(bullet)
	bullet.reset_physics_interpolation()
	## rajada rápida soma volume: cada tiro baixa junto com o intervalo (até −6 dB)
	var burst_db := maxf(-6.0, 10.0 * log(PlayerStats.fire_rate / 0.25) / log(10.0))
	Sfx.play("shoot", burst_db)   ## "Sniper Shot Muffled" (Freesound 815477, CC0), escolha do usuário 15/12
