extends Node2D
## Morte do inimigo = explosão de areia (14/12/2026). O usuário não gostou da versão que se
## desfazia aos poucos e deixava um montinho: agora a múmia some na hora e no lugar dela
## estoura areia para todos os lados (grãos que sobem e caem) + uma nuvem de poeira que se
## abre e some. Sem montinho no chão.

const LIFETIME := 0.7
const SAND := [Color(1.0, 0.94, 0.76), Color(0.70, 0.50, 0.27), Color(0.98, 0.86, 0.60), Color(0.55, 0.38, 0.20), Color(0.92, 0.76, 0.50)]   ## claros e escuros alternados: aparece no chão de areia

var _t := 0.0

## `visual` = o AnimatedSprite2D do inimigo: usa o tamanho do desenho para a área da explosão.
func setup(visual: AnimatedSprite2D) -> void:
	var tex: Texture2D = visual.sprite_frames.get_frame_texture(visual.animation, visual.frame)
	var size := tex.get_size() * visual.global_scale
	var center := visual.global_position - global_position
	if not visual.centered:
		center += size / 2.0

	## grãos: estouram do corpo inteiro para todos os lados, sobem um pouco e caem
	var grains := _burst(60, 0.5, Vector2(size.x * 0.18, size.y * 0.25), 50.0, 150.0, 500.0, 2.0, 4.0)   ## menor (usuário 14/12: "diminua a explosão")
	grains.position = center
	grains.direction = Vector2(0, -1)
	grains.spread = 180.0
	grains.color_initial_ramp = _ramp(SAND)
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.7, Color.WHITE)
	grains.color_ramp = fade
	grains.texture = _pixel()
	add_child(grains)

	## nuvem de poeira: bolotas que se abrem devagar e somem
	var dust := _burst(10, 0.5, Vector2(size.x * 0.15, size.y * 0.22), 20.0, 55.0, -20.0, 0.6, 1.0)
	dust.position = center
	dust.direction = Vector2(0, -1)
	dust.spread = 180.0
	dust.damping_min = 60.0
	dust.damping_max = 90.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.0))
	dust.scale_amount_curve = grow
	var cloud := Gradient.new()
	cloud.set_color(0, Color(0.78, 0.60, 0.36, 0.95))
	cloud.set_color(1, Color(0.85, 0.70, 0.46, 0.0))
	dust.color_ramp = cloud
	dust.texture = _soft()
	add_child(dust)

func _burst(amount: int, life: float, extents: Vector2, vmin: float, vmax: float, grav: float, smin: float, smax: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.4
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.gravity = Vector2(0, grav)
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.emitting = true
	return p

static func _ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, cols[0])
	g.set_color(1, cols[cols.size() - 1])
	for i in range(1, cols.size() - 1):
		g.add_point(float(i) / (cols.size() - 1), cols[i])
	return g

static var _pixel_tex: Texture2D   ## feitas uma vez só: numa granada morrem dezenas juntas
static var _soft_tex: Texture2D

static func _pixel() -> Texture2D:
	if _pixel_tex:
		return _pixel_tex
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_pixel_tex = ImageTexture.create_from_image(img)
	return _pixel_tex

## Bolota de poeira em pixel art (círculo 24 px com borda pontilhada), não um degradê liso.
static func _soft() -> Texture2D:
	if _soft_tex:
		return _soft_tex
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var d := Vector2(x - 11.5, y - 11.5).length() / 12.0
			var a := 1.0 if d < 0.6 else (0.6 if d < 0.85 and (x + y) % 2 == 0 else 0.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_soft_tex = ImageTexture.create_from_image(img)
	return _soft_tex

func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME:
		queue_free()
