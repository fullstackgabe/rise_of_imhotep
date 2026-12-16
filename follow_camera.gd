extends Camera2D

## Câmera que segue o jogador pelo mapa infinito.

func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed   = 8.0
	## mesmo ritmo do jogador (física); a interpolação da física suaviza os dois na tela
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS

func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		global_position = player.global_position
