extends Camera2D

## Câmera que segue o jogador pelo mapa infinito.

func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed   = 8.0
	## mesmo ritmo do jogador (física); a interpolação da física suaviza os dois na tela
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	_start_centered.call_deferred()

## Primeiro quadro já no lugar (usuário 16/12): sem isto a câmera só se centralizava no quadro seguinte
## e, em tela larga, o jogador aparecia à esquerda e pulava para o meio.
func _start_centered() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		global_position = player.global_position
		player.reset_physics_interpolation()
	make_current()
	reset_physics_interpolation()
	reset_smoothing()
	force_update_scroll()
	get_viewport().canvas_transform = Transform2D(0.0, get_viewport_rect().size / 2.0 - global_position)

func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		global_position = player.global_position
