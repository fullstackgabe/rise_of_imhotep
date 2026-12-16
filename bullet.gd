extends CharacterBody2D

const SPEED = 600.0
var direction := Vector2.ZERO
var damage    := 1

func _ready() -> void:
	add_to_group("bullet")
	damage = PlayerStats.bullet_dmg
	get_tree().create_timer(3.0).timeout.connect(queue_free)
	$Visual.texture = load("res://tiles/bullet.png")
	$Visual.scale = Vector2.ONE * 0.75   ## só o desenho; a área de acerto não muda (usuário 16/12)
	rotation = direction.angle()

func _physics_process(_delta: float) -> void:
	velocity = direction * SPEED
	move_and_slide()
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	if get_slide_collision_count() > 0 or not view.has_point(global_position):
		queue_free()   ## bateu ou saiu da tela: não acerta múmia fora da tela (usuário 15/12)
