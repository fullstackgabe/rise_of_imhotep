extends Node
## Autoload `Sfx`: efeitos e música. Sons sintetizados (sfx/*.wav, gerados por script, sem direitos de terceiros).
## Sfx.play("nome") toca res://sfx/nome.wav; vários ao mesmo tempo via pool. Limita repetição do mesmo som
## (`MIN_GAP`) para tiro/acerto em massa não estourar.

const POOL_SIZE := 16
const MIN_GAP := 0.05           # s mínimos entre duas vezes o mesmo som

var _players: Array[AudioStreamPlayer] = []
var _cache := {}
var _last := {}
var _next := 0
var _music: AudioStreamPlayer
var _wind: AudioStreamPlayer
var muted := false
var _mute_btn: Button

const SETTINGS := "user://audio.cfg"

## som -> chave do volume dele em `Balance` (aba Sons das configurações)
const VOLUME_KEY := {
	"shoot": "snd_shoot", "enemy_hit": "snd_hit", "enemy_die": "snd_die",
	"player_hurt": "snd_hurt", "player_hurt_f": "snd_hurt", "level_up": "snd_level", "explosion": "snd_bomb",
	"boss_spawn": "snd_boss_in", "boss_charge": "snd_boss_jump", "boss_axe": "snd_boss_axe", "boss_rage": "snd_boss_rage", "boss_die": "snd_boss_die",
}
var _sample_t := 0.0   # s até parar o vento da amostra

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   ## toca com o jogo pausado (modais, game over)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		muted = bool(cfg.get_value("audio", "muted", false))
	AudioServer.set_bus_mute(0, muted)
	_build_mute_button()
	if OS.has_feature("web"):
		## iPhone: sem isso a chave de silencioso corta o som do jogo
		JavaScriptBridge.eval("if (navigator.audioSession) navigator.audioSession.type = 'playback';")

## Navegador só libera o áudio após o primeiro toque/tecla; a música disparada antes disso fica
## muda (no iPhone só voltava mutando e desmutando, usuário 16/12). No primeiro gesto, toca de novo.
var _audio_unlocked := false

func _unlock_audio() -> void:
	_audio_unlocked = true
	if not OS.has_feature("web"):
		return
	if _music.playing:
		var pos := _music.get_playback_position()
		_music.stop()
		_music.play(pos)
	if _wind and _wind.playing:
		_wind.stop()
		_wind.play()

# --- Botão de som (alto-falante), meio da lateral direita; na partida sobe para ficar em cima do de pausa (usuário 16/12; no canto de baixo fica o tela cheia do itch.io) ---

func _build_mute_button() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50   ## acima do HUD e das telas de início/fim; abaixo do aviso de girar (100)
	add_child(layer)
	_mute_btn = Button.new()
	_mute_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mute_btn.focus_mode = Control.FOCUS_NONE   ## Enter/espaço não alternam o som sem querer
	_mute_btn.custom_minimum_size = Vector2(48, 48)
	_mute_btn.size = Vector2(48, 48)
	_mute_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 12)
	_mute_btn.tooltip_text = "Som ligado/desligado (M)"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.45)
	sb.set_corner_radius_all(24)
	_mute_btn.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = Color(0, 0, 0, 0.65)
	_mute_btn.add_theme_stylebox_override("hover", sbh)
	_mute_btn.add_theme_stylebox_override("pressed", sbh)
	_mute_btn.draw.connect(draw_speaker.bind(_mute_btn))
	mute_changed.connect(_mute_btn.queue_redraw)
	_mute_btn.pressed.connect(toggle_mute)
	layer.add_child(_mute_btn)

func show_button(on: bool) -> void:
	_mute_btn.visible = on

## Na partida (`above`), logo acima do botão de pausa; nos menus, no centro da lateral.
func place_button(above: bool) -> void:
	_mute_btn.offset_top = -54.0 if above else -24.0
	_mute_btn.offset_bottom = _mute_btn.offset_top + 48.0

## M alterna o som, também na partida. O cursor fica escondido na partida: mexer o mouse mostra, para alcançar o botão.
func _input(event: InputEvent) -> void:
	if not _audio_unlocked and event.is_pressed() and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton):
		_unlock_audio()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_mute()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

signal mute_changed

func toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", muted)
	cfg.save(SETTINGS)
	mute_changed.emit()
	if not muted:
		play("ui_click")

## Alto-falante desenhado em código (sem depender de fonte com emoji); mudo = X vermelho.
func draw_speaker(btn: Button) -> void:
	var c := Vector2(24, 24)
	var col := Color(1, 0.95, 0.8)
	btn.draw_rect(Rect2(c + Vector2(-13, -5), Vector2(7, 10)), col)
	btn.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -5), c + Vector2(2, -12), c + Vector2(2, 12), c + Vector2(-6, 5)]), col)
	if muted:
		var red := Color(1, 0.35, 0.3)
		btn.draw_line(c + Vector2(6, -6), c + Vector2(15, 6), red, 3.0)
		btn.draw_line(c + Vector2(15, -6), c + Vector2(6, 6), red, 3.0)
	else:
		btn.draw_arc(c + Vector2(2, 0), 7.0, -0.9, 0.9, 12, col, 2.5)
		btn.draw_arc(c + Vector2(2, 0), 12.0, -0.9, 0.9, 16, col, 2.5)

func _stream(name: String) -> AudioStream:
	if not _cache.has(name):
		_cache[name] = load("res://sfx/%s.wav" % name)
	return _cache[name]

## O volume vem de `Balance`; `extra_db` soma a ele (a rajada abaixa o tiro).
func play(name: String, extra_db := 0.0, pitch_jitter := 0.06) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(name, -1.0)) < MIN_GAP:
		return
	_last[name] = now
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = _stream(name)
	p.volume_db = extra_db + volume(VOLUME_KEY.get(name, ""))
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()

## Volume real em dB do som; no mínimo das configurações fica mudo.
func volume(key: String) -> float:
	if key == "":
		return 0.0
	return -80.0 if Balance.f(key) <= Balance.SPEC[key][2] else Balance.f(key)

func update_music_volume() -> void:
	_music.volume_db = volume("snd_music")

## Toca uma amostra do volume mudado (a música já está tocando na tela; o vento sopra 2 s).
func sample(key: String) -> void:
	if key == "snd_wind":
		if _wind == null or not _wind.playing:
			play_wind()
		set_wind(1.0)
		_sample_t = 2.0
	elif VOLUME_KEY.find_key(key):
		play(VOLUME_KEY.find_key(key), 0.0, 0.0)

func _process(delta: float) -> void:
	if _sample_t > 0.0:
		_sample_t -= delta
		if _sample_t <= 0.0:
			stop_wind()

func play_music(name := "music_menu") -> void:
	update_music_volume()
	if _music.playing and _music.stream == _stream(name):
		return
	var s := _stream(name) as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_music.stream = s
	_music.play()

## Vento de fundo da partida; `wind.gd` manda a força da rajada (0 a 1).
const WIND_RANGE := 9.0     # dB a menos na calmaria; na rajada forte, o volume cheio

func play_wind() -> void:
	var s := _stream("wind") as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_sample_t = 0.0
	if _wind == null:
		_wind = AudioStreamPlayer.new()
		add_child(_wind)
	_wind.stream = s
	set_wind(0.0)
	_wind.play()

func set_wind(gust: float) -> void:
	if _wind:
		_wind.volume_db = volume("snd_wind") - WIND_RANGE * (1.0 - gust)

func stop_wind() -> void:
	if _wind:
		_wind.stop()

## Pausa/retoma a música sem voltar ao começo (modal de melhoria, usuário 14/12).
func pause_music(on: bool) -> void:
	_music.stream_paused = on

func stop_music() -> void:
	_music.stop()
