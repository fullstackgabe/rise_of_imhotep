extends "res://sand_death.gd"
## Morte da múmia (15/12): a explosão de areia de que o usuário gosta + pedaços das faixas velhas
## que voam, ondulam e somem + a cabeça enfaixada, um braço com a mão e dois ossos que giram, quicam e somem. Nada fica no chão. O Anúbis usa só a areia (sand_death.gd).

const STRIP_LIFE := 0.95
const PX         := 3.0    ## pixel das tiras
const SHADE      := Color("33271d")
const MAX_FULL   := 20     ## mais mortes ao mesmo tempo (granada): menos tiras em cada uma
static var _alive := 0

## Ossos simples, sem contorno (usuário 15/12: "tá muito desenhado"): w claro, s sombra, o olho
const BONES := {
	"long": ["w.....w", "wwwwwww", "s.sss.s"],
	"rib": [".www.", "wsssw", "s...s"],
}
const BONE_PX := 2.5
## Pedaços recortados da própria múmia, a partir do topo do desenho: combinam com a cor e o tamanho de cada uma.
const HEAD := Rect2i(36, 0, 14, 14)   ## vista de frente
const ARM  := Rect2i(20, 18, 17, 9)  ## vista do lado esquerdo
static var _parts := {}   ## SpriteFrames -> {head, arm, cloth}
static var _tex := {}
var _bones: Array = []    ## {tex, pos, vel, rot, spin, floor}

var _strips: Array = []   ## {pos, vel, len, phase, color}

func setup(visual: AnimatedSprite2D) -> void:
	super(visual)
	var center := visual.global_position - global_position
	var part := parts_of(visual.sprite_frames)
	var art_px := absf(visual.global_scale.x)
	var n := 7 if _alive < MAX_FULL else 2
	for i in n:
		var ang := TAU * (i + randf_range(0.2, 0.8)) / n
		var out := Vector2(cos(ang), sin(ang) * 0.7)
		_strips.append({
			"pos": center + out * Vector2(10, 22),
			"vel": out * randf_range(90, 170) + Vector2(0, -70),
			"len": randi_range(4, 8), "phase": randf() * TAU, "color": part.cloth[i % 3]})

	if _tex.is_empty():
		for id in BONES:
			_tex[id] = _bitmap(BONES[id])
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var full := _alive < MAX_FULL
	var pieces := [[part.head, art_px], [part.arm, art_px], [_tex.rib, BONE_PX], [_tex.long, BONE_PX]]
	for i in (pieces.size() if full else 1):
		var piece: Array = pieces[i] if full else pieces.pick_random()
		var side := -1.0 if i % 2 == 0 else 1.0
		_bones.append({"tex": piece[0], "px": piece[1], "pos": center + Vector2(side * 6.0, -30.0 + i * 11.0),
			"vel": Vector2(side * randf_range(25, 100), randf_range(-180, -90)), "rot": randf_range(-0.5, 0.5),
			"spin": side * randf_range(3, 8), "floor": center.y + randf_range(26, 46)})

## Recorta cabeça e braço e pega os três tons mais claros da faixa; uma vez só por arte.
static func parts_of(sf: SpriteFrames) -> Dictionary:
	if _parts.has(sf):
		return _parts[sf]
	var front := sf.get_frame_texture("idle_south", 0).get_image()
	var side := sf.get_frame_texture("idle_west", 0).get_image()
	var head := front.get_region(Rect2i(HEAD.position + Vector2i(0, front.get_used_rect().position.y), HEAD.size))
	var arm := side.get_region(Rect2i(ARM.position + Vector2i(0, side.get_used_rect().position.y), ARM.size))
	var tones := {}
	for y in head.get_height():
		for x in head.get_width():
			var c := head.get_pixel(x, y)
			if c.a > 0.5:
				tones[c] = true
	var cloth: Array = tones.keys()
	cloth.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() > b.get_luminance())
	_parts[sf] = {"head": ImageTexture.create_from_image(head), "arm": ImageTexture.create_from_image(arm), "cloth": cloth.slice(0, 3)}
	return _parts[sf]

static func _bitmap(rows: Array) -> Texture2D:
	var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	var cols := {"w": Color("f6ecd2"), "s": Color("a0845a"), "o": Color("5a4029")}
	for y in rows.size():
		for x in rows[y].length():
			if cols.has(rows[y][x]):
				img.set_pixel(x, y, cols[rows[y][x]])
	return ImageTexture.create_from_image(img)

func _enter_tree() -> void:
	_alive += 1

func _exit_tree() -> void:
	_alive -= 1

func _process(delta: float) -> void:
	_t += delta
	if _t >= STRIP_LIFE:
		queue_free()
		return
	for s in _strips:
		s.vel = s.vel * maxf(0.0, 1.0 - 2.2 * delta) + Vector2(0, 190.0 * delta)
		s.pos += s.vel * delta
	for b in _bones:
		b.vel.y += 620.0 * delta
		b.pos += b.vel * delta
		b.rot += b.spin * delta
		if b.pos.y > b.floor and b.vel.y > 0.0:   ## quica e perde força
			b.pos.y = b.floor
			b.vel = Vector2(b.vel.x * 0.5, b.vel.y * -0.35)
			b.spin *= 0.4
	queue_redraw()

## Tira = quadradinhos numa onda que se move, com sombra embaixo; encurta até sumir.
func _draw() -> void:
	var left := 1.0 - _t / STRIP_LIFE
	for s in _strips:
		var dir: float = signf(s.vel.x)
		for i in ceili(s.len * minf(left * 1.8, 1.0)):
			var at: Vector2 = s.pos + Vector2(-dir * i * PX, sin(_t * 10.0 + s.phase + i * 0.75) * (2.0 + i * 0.7))
			at = (at / PX).floor() * PX
			draw_rect(Rect2(at, Vector2(PX, PX * 3.0)), SHADE)
			draw_rect(Rect2(at, Vector2(PX, PX * 2.0)), s.color)
	for b in _bones:
		var k: float = b.px * clampf(left * 5.0, 0.0, 1.0)   ## encolhem só no finzinho
		draw_set_transform(b.pos, snappedf(b.rot, PI / 8.0), Vector2(k, k))
		draw_texture(b.tex, -b.tex.get_size() / 2.0)
	draw_set_transform(Vector2.ZERO)
