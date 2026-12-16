extends Node2D

## Cenário do mapa infinito: pirâmides, palmeiras e oásis espalhados por blocos
## (CHUNK px). Cada bloco sorteia o conteúdo com uma semente tirada da própria
## coordenada, então voltar a um lugar mostra as mesmas coisas. Blocos longe da
## câmera são apagados. Filho do Map, com y-sort junto do jogador e das múmias.
##
## Colisão só na base (pegada) do objeto, camada 1: segura jogador, múmias e balas.
## Dá para passar por trás da copa/do topo da pirâmide (o y-sort esconde quem está
## atrás) e, de lá, atirar para cima e para os lados — só o tiro que cruza a base
## bate. (O desenho inteiro como bloqueio de tiro prendia quem estava atrás.)
## O oásis é chão: só a água bloqueia o caminho (camada 5) e as balas passam por cima.

const CHUNK      := 1000.0
const KEEP_RANGE := 2          ## blocos mantidos em volta do bloco da câmera
const SAFE_SPOT  := Vector2(640, 360)   ## onde o jogador nasce: nada perto
const SAFE_RADIUS := 360.0

## Espaço livre entre objetos: dist mínima = raio de um + raio do outro + GAP.
const GAP := 140.0
const R_PYRAMID := 230.0
const R_PALM    := 60.0
const R_OASIS   := 230.0
## Entre dois coqueiros, sempre, mesmo na beira do lago (usuário 16/12: "nascendo muito perto uns dos outros").
const PALM_APART := 380.0

## O y-sort usa a posição do nó; jogador e múmias têm o nó no meio do corpo,
## ~40 px acima do pé. O nó do objeto fica 40 px acima da base para empatar.
const SORT_LIFT := 40.0

const LAYER_SOLID := 1
const LAYER_WATER := 16

const PYRAMID := preload("res://props/pyramid.png")
const PALM    := preload("res://props/palm.png")
const OASIS   := preload("res://props/oasis.png")        ## tools/oasis.py
const OASIS_MASK := preload("res://props/oasis_mask.png")   ## contorno da água + margem, só para a colisão

var _chunks: Dictionary = {}   ## Vector2i -> Node2D

func _ready() -> void:
	y_sort_enabled = true
	z_index = 1   ## mesmo z do jogador e das múmias, senão o y-sort não vale entre eles
	_process.call_deferred(0.0)   ## cenário pronto já no primeiro quadro

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	var center := cam.get_screen_center_position() if cam else SAFE_SPOT
	var c := Vector2i((center / CHUNK).floor())
	for y in range(c.y - KEEP_RANGE, c.y + KEEP_RANGE + 1):
		for x in range(c.x - KEEP_RANGE, c.x + KEEP_RANGE + 1):
			var k := Vector2i(x, y)
			if not _chunks.has(k):
				_chunks[k] = _build_chunk(k)
	for k in _chunks.keys():
		if absi(k.x - c.x) > KEEP_RANGE + 1 or absi(k.y - c.y) > KEEP_RANGE + 1:
			_chunks[k].queue_free()
			_chunks.erase(k)

func _build_chunk(k: Vector2i) -> Node2D:
	var holder := Node2D.new()
	holder.y_sort_enabled = true
	add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k * 7919 + Vector2i(13, 101))
	var origin := Vector2(k) * CHUNK
	var spot := origin + Vector2(rng.randf_range(260, CHUNK - 260), rng.randf_range(300, CHUNK - 160))
	var roll := rng.randf()
	if _is_oasis_chunk(k):
		_try_add(holder, spot, _oasis, R_OASIS)
		var n := rng.randi_range(2, 3)
		var turn := rng.randf() * TAU
		for i in n:   ## repartidas em volta do lago
			var a := turn + TAU * (i + rng.randf_range(-0.1, 0.1)) / n
			## palmeiras do oásis ficam coladas na beira (sem o GAP com a água)
			_try_add(holder, spot + Vector2(cos(a) * 300, sin(a) * 240), _palm, R_PALM, -GAP)
	elif roll < 0.5:   ## era 0.35 (usuário 14/12: "não tá aparecendo mais pirâmides")
		_try_add(holder, spot, _pyramid, R_PYRAMID)
	else:
		for i in rng.randi_range(2, 3):
			_try_add(holder, spot + Vector2(rng.randf_range(-400, 400), rng.randf_range(-320, 320)), _palm, R_PALM)
	## Palmeira solta extra em metade dos blocos, para o deserto não ficar vazio.
	if rng.randf() < 0.5:
		_try_add(holder, origin + Vector2(rng.randf_range(80, CHUNK - 80), rng.randf_range(120, CHUNK - 40)), _palm, R_PALM)
	return holder

## Oásis espaçados: o mapa é dividido em regiões de OASIS_REGION×OASIS_REGION blocos e
## cada região sorteia no máximo um bloco com oásis (nunca na borda da região, para
## dois oásis de regiões vizinhas não ficarem colados).
const OASIS_REGION := 3      ## 1 garantido a cada 3×3 blocos (+ o do início); 2×2 tirava lugar das pirâmides (14/12)
const OASIS_CHANCE := 1.0

func _is_oasis_chunk(k: Vector2i) -> bool:
	if k == Vector2i(1, 0):
		return true   ## um oásis garantido logo à direita do início
	var region := Vector2i(floori(float(k.x) / OASIS_REGION), floori(float(k.y) / OASIS_REGION))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(region * 4099 + Vector2i(57, 3))
	if rng.randf() > OASIS_CHANCE:
		return false
	return k == region * OASIS_REGION + Vector2i(1, 1)

## Só coloca se ficar longe do spawn e de todo objeto já existente (inclusive dos
## blocos vizinhos).
func _try_add(holder: Node2D, base: Vector2, maker: Callable, radius: float, gap := GAP) -> void:
	if base.distance_to(SAFE_SPOT) < SAFE_RADIUS + radius:
		return
	for h in _chunks.values() + [holder]:
		for other in h.get_children():
			var min_d: float = radius + float(other.get_meta("radius", 0.0)) + gap
			if radius == R_PALM and other.get_meta("radius", 0.0) == R_PALM:
				min_d = PALM_APART
			if other.get_meta("base", Vector2.INF).distance_to(base) < min_d:
				return
	var node: Node2D = maker.call(base)
	node.set_meta("radius", radius)
	node.add_to_group("prop")   ## o WaveManager evita nascer múmia em cima do desenho
	holder.add_child(node)

# ---------------------------------------------------------------------------

func _body(base: Vector2, layer: int) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = layer
	b.collision_mask  = 0
	b.position = base - Vector2(0, SORT_LIFT)
	b.set_meta("base", base)
	return b

## Sprite com a base (pé) da imagem no ponto `base`.
func _sprite(b: StaticBody2D, tex: Texture2D, scale_k: float, base_px: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture        = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale          = Vector2.ONE * scale_k
	s.centered       = false
	s.position = Vector2(-tex.get_width() * scale_k / 2.0, SORT_LIFT - base_px * scale_k)
	b.add_child(s)
	return s

## Polígonos de colisão tirados dos pixels da textura que passam no `keep(cor, y, topo, altura)`.
## Calculados uma vez por textura (cache) e posicionados como o sprite (`_sprite`).
static var _poly_cache := {}

func _mask_shapes(b: CollisionObject2D, tex: Texture2D, scale_k: float, base_px: float, key: String, keep: Callable) -> void:
	if not _poly_cache.has(key):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		var used := img.get_used_rect()
		var bm := BitMap.new()
		bm.create(img.get_size())
		for y in range(used.position.y, used.end.y):
			for x in range(used.position.x, used.end.x):
				var c := img.get_pixel(x, y)
				if c.a > 0.5 and keep.call(c, y, used.position.y, used.size.y):
					bm.set_bit(x, y, true)
		var keep_polys := []
		for poly in bm.opaque_to_polygons(Rect2i(Vector2i.ZERO, img.get_size()), 1.5):
			var r := Rect2(poly[0], Vector2.ZERO)
			for p in poly:
				r = r.expand(p)
			if r.get_area() >= 80.0:   ## ignora pedrinhas e pontas de folha soltas
				keep_polys.append(poly)
		_poly_cache[key] = keep_polys
	var origin := Vector2(-tex.get_width() * scale_k / 2.0, SORT_LIFT - base_px * scale_k)
	for poly in _poly_cache[key]:
		if poly.size() < 3:
			continue
		var cp := CollisionPolygon2D.new()
		var pts := PackedVector2Array()
		for p in poly:
			pts.append(origin + p * scale_k)
		cp.polygon = pts
		b.add_child(cp)

func _rect_shape(b: CollisionObject2D, size: Vector2, center_from_base: Vector2) -> void:
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.position = Vector2(0, SORT_LIFT) + center_from_base
	b.add_child(cs)

func _pyramid(base: Vector2) -> Node2D:
	const K := 3.0
	var b := _body(base, LAYER_SOLID)
	## Sombra separada do corpo (14/12/2026, usuário: "não tá andando por cima da sombra"): com a
	## sombra dentro do mesmo sprite, quem pisava nela por trás da base ficava DEBAIXO da pirâmide
	## no y-sort. Agora o corpo entra no y-sort e a sombra fica no chão (z 0, como o oásis).
	var parts := _split_ground("pyramid", PYRAMID, _pyramid_ground)
	_ground_sprite(b, parts[1], K, _content_bottom(PYRAMID))
	_sliced_sprite(b, parts[0], K, _content_bottom(PYRAMID))
	## pegada: contorno real da metade de baixo do desenho (base da pirâmide), não mais um
	## retângulo — os cantos do retângulo seguravam o jogador longe das arestas (14/12/2026)
	_mask_shapes(b, PYRAMID, K, _content_bottom(PYRAMID), "pyramid", func(c: Color, y: int, top: int, h: int) -> bool:
		## metade de baixo, sem a sombra projetada à direita (tom único #b07f4c)
		return y >= top + int(h * 0.55) and not c.is_equal_approx(Color8(176, 127, 76)))
	return b

## Separa a parte "chão" (sombra/areia do pé) do resto do desenho. O chão vai num sprite em z 0
## (sempre embaixo de jogador, arma e múmias); o resto entra no y-sort. Cache por textura.
const PYR_SHADOW_COLOR := Color8(176, 127, 76)
const PYR_SHADOW_EDGE  := Color8(200, 149, 90)   ## areia na ponta da sombra: sem ela, essa linha inteira ia para o corpo e riscava quem pisava ali (16/12)
static var _split_cache := {}

## Sombra = só o trecho que vai até a borda direita do desenho. A argamassa entre os tijolos tem a
## mesma cor: tirada junto, deixava furinhos por onde aparecia quem estava atrás da pirâmide.
static func _pyramid_ground(img: Image, x: int, y: int, _c: Color) -> bool:
	for xx in range(x, img.get_width()):
		var p := img.get_pixel(xx, y)
		if p.a > 0.5 and not p.is_equal_approx(PYR_SHADOW_COLOR) and not p.is_equal_approx(PYR_SHADOW_EDGE):
			return false
	return true

static func _split_ground(key: String, tex: Texture2D, is_ground: Callable) -> Array:
	if _split_cache.has(key):
		return _split_cache[key]
	var src := tex.get_image()
	var body: Image = src.duplicate()
	body.convert(Image.FORMAT_RGBA8)
	var ground := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if c.a > 0.5 and is_ground.call(src, x, y, c):
				ground.set_pixel(x, y, c)
				body.set_pixel(x, y, Color(0, 0, 0, 0))
	_split_cache[key] = [ImageTexture.create_from_image(body), ImageTexture.create_from_image(ground)]
	return _split_cache[key]

## Desenha `tex` em faixas verticais de SLICE_W px, cada uma ordenada (y-sort) pela base da
## própria coluna. Na pirâmide a base é um losango: a ponta de baixo fica bem abaixo das quinas
## laterais, e quem estava na frente da face direita era desenhado atrás dela (usuário 14/12).
## Precisa do y-sort aninhado: o corpo (b) liga y_sort_enabled e as faixas entram no y-sort do bloco.
const SLICE_W := 6

func _sliced_sprite(b: Node2D, tex: Texture2D, scale_k: float, base_px: float) -> void:
	b.y_sort_enabled = true
	var img := tex.get_image()
	var origin := Vector2(-tex.get_width() * scale_k / 2.0, SORT_LIFT - base_px * scale_k)
	var strips := []
	for x0 in range(0, img.get_width(), SLICE_W):
		var w := mini(SLICE_W, img.get_width() - x0)
		var bottom := -1
		for x in range(x0, x0 + w):
			for y in range(img.get_height() - 1, -1, -1):
				if img.get_pixel(x, y).a > 0.5:
					bottom = maxi(bottom, y)
					break
		if bottom >= 0:
			strips.append([x0, w, bottom])
	## quinas: mesma base da faixa vizinha, senão quem encosta nelas aparece cortado
	if strips.size() > 2:
		strips[0][2] = strips[1][2]
		strips[-1][2] = strips[-2][2]
	for data in strips:
		var x0: int = data[0]
		var bottom: int = data[2]
		var w: int = data[1]
		var strip := Node2D.new()
		strip.position = Vector2(0, (bottom + 1 - base_px) * scale_k)   ## y-sort pela base desta coluna
		var s := Sprite2D.new()
		s.texture = tex
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(x0, 0, w, img.get_height())
		s.scale = Vector2.ONE * scale_k
		s.position = origin + Vector2(x0 * scale_k, 0) - strip.position
		strip.add_child(s)
		b.add_child(strip)

func _ground_sprite(b: Node2D, tex: Texture2D, scale_k: float, base_px: float) -> void:
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2.ONE * scale_k
	s.centered = false
	s.position = Vector2(-tex.get_width() * scale_k / 2.0, SORT_LIFT - base_px * scale_k)
	s.z_index = 0
	s.z_as_relative = false
	b.add_child(s)

## Pé da palmeira: das linhas do pé para baixo, tudo fora do tronco é areia/sombra.
## O tronco de cada linha vai do primeiro ao último pixel escuro (madeira).
static func _palm_ground(img: Image, x: int, y: int, _c: Color) -> bool:
	var bottom := int(_content_bottom(PALM))
	if y < bottom - 12:
		return false
	var first := -1
	var last := -1
	for xx in img.get_width():
		var p := img.get_pixel(xx, y)
		if p.a > 0.5 and p.get_luminance() < 0.3:
			if first < 0: first = xx
			last = xx
	return first < 0 or x < first or x > last

func _palm(base: Vector2) -> Node2D:
	const K := 2.5
	var b := _body(base, LAYER_SOLID)
	## areia/sombra do pé no chão (usuário 14/12: "a arma tem que ficar por cima da sombra")
	var parts := _split_ground("palm", PALM, _palm_ground)
	_ground_sprite(b, parts[1], K, _content_bottom(PALM))
	_sprite(b, parts[0], K, _content_bottom(PALM))
	_rect_shape(b, Vector2(28, 30), Vector2(-11, -12))   ## só o pé do tronco: dá para pisar na sombra, à direita (usuário 16/12)
	return b

func _oasis(base: Vector2) -> Node2D:
	const K := 2.5
	var b := _body(base, LAYER_WATER)
	b.z_index = 0
	b.z_as_relative = false   ## sempre embaixo dos personagens (eles estão em z 1)
	_sprite(b, OASIS, K, OASIS.get_height() / 2.0)
	## Colisão no contorno de verdade da água + margem de terra (usuário 14/12/2026: o jogador
	## pisava na borda e entrava no lago com a caixa retangular). Areia, arbustos e pedrinhas ficam livres.
	_mask_shapes(b, OASIS_MASK, K, OASIS_MASK.get_height() / 2.0, "oasis", func(c: Color, _y: int, _top: int, _h: int) -> bool:
		var water := c.b > c.r + 0.06
		var bank := c.r < 0.66 and c.r > c.g and c.g > c.b and c.g < 0.5   ## terra molhada marrom (a areia é mais clara)
		return water or bank)
	return b

static func _content_bottom(tex: Texture2D) -> float:
	return float(tex.get_image().get_used_rect().end.y)
