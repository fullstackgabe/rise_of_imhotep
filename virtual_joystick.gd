extends CanvasLayer

## Joystick virtual flutuante (estilo jogos de Android): encostou o dedo (ou clicou) em
## qualquer ponto da tela, a base aparece ali; arrastando, o pino segue o dedo até o raio
## e o jogador anda nessa direção. Soltou, some e para. Toque entra como mouse
## (emulate_mouse_from_touch, padrão do Godot); botões da UI consomem o clique antes.
## Só existe em aparelho com tela de toque (o player cria); no PC é teclado.
## Toque rápido sem arrastar (< TAP_TIME s, < TAP_MOVE px) = "anda até aqui": grava `tap_target`
## (posição na tela) e o player converte para o mundo e vai até lá (14/12/2026).

const RADIUS    := 70.0    # quanto o pino anda a partir do centro
const DEAD_ZONE := 0.2     # fração do raio sem movimento
const BASE_R    := 70.0
const KNOB_R    := 30.0
const TAP_TIME  := 0.25    # s: toque mais curto que isso, sem arrastar, vira "andar até aqui"
const TAP_MOVE  := 18.0    # px de arrasto tolerados num toque

signal tapped(screen_pos: Vector2)

var direction := Vector2.ZERO   # lida pelo player (tamanho 0 ou 1)

var _active := false
var _base   := Vector2.ZERO
var _knob   := Vector2.ZERO
var _canvas : Node2D
var _press_t := 0.0
var _max_drag := 0.0
var _ripple_pos := Vector2.ZERO
var _ripple := 0.0          # 1 → 0: anel que some no ponto tocado

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS   # recebe o “soltou” mesmo com o jogo pausado (modal)
	_canvas = Node2D.new()
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var now := Time.get_ticks_msec() / 1000.0
		if event.pressed:
			_press_t = now
			_max_drag = 0.0
			_base = event.position
		elif _active and now - _press_t < TAP_TIME and _max_drag < TAP_MOVE and not get_tree().paused:
			_ripple_pos = _base
			_ripple = 1.0
			tapped.emit(_base)
		_active = event.pressed
		_knob = _base
		direction = Vector2.ZERO
		_canvas.queue_redraw()
	elif event is InputEventMouseMotion and _active:
		_max_drag = maxf(_max_drag, event.position.distance_to(_base))
		var off: Vector2 = (event.position - _base).limit_length(RADIUS)
		_knob = _base + off
		direction = off.normalized() if off.length() > RADIUS * DEAD_ZONE else Vector2.ZERO
		_canvas.queue_redraw()

func _process(delta: float) -> void:
	if _ripple > 0.0:
		_ripple = maxf(0.0, _ripple - delta * 2.5)
		_canvas.queue_redraw()

func _on_draw() -> void:
	if _ripple > 0.0:
		_canvas.draw_arc(_ripple_pos, 14.0 + (1.0 - _ripple) * 22.0, 0.0, TAU, 32, Color(1, 1, 1, _ripple * 0.5), 3.0)
	if not _active:
		return
	## branco meio transparente, para não tampar o jogo (usuário 15/12)
	_canvas.draw_circle(_base, BASE_R, Color(1, 1, 1, 0.12))
	_canvas.draw_arc(_base, BASE_R, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	_canvas.draw_circle(_knob, KNOB_R, Color(1, 1, 1, 0.4))
