extends SceneTree
## Anúbis preto com ARMADURA dourada metálica (usuário 15/12: "tá amarelo, quero armadura dourada com brilho"): recolore os sprites ORIGINAIS do PixelLab
## (personagem 9f7f9f0d-977d-45e8-a7fb-f1343ea12013), mantendo as subpastas.
## godot --headless --path . -s tools/anubis_gold.gd -- <pasta_original> <pasta_destino>

## do escuro ao claro. Metal = sombra funda e reflexo quase branco, com pouco meio-tom.
const GOLD  := [Color("2a1804"), Color("5e3d0a"), Color("a8761a"), Color("dba832"), Color("fbe08a"), Color("fffbe6")]
const BODY := [Color("120b09"), Color("33231e"), Color("5a443b"), Color("87705f"), Color("b59d87")]
const STEEL := [Color("15171d"), Color("3a3f4c"), Color("6f7788"), Color("a9b2c2"), Color("eef2f8")]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_walk(args[0], args[1])
	quit()

func _walk(src: String, dst: String) -> void:
	DirAccess.make_dir_recursive_absolute(dst)
	for d in DirAccess.get_directories_at(src):
		_walk(src + "/" + d, dst + "/" + d)
	for f in DirAccess.get_files_at(src):
		if not f.ends_with(".png"):
			continue
		var img := Image.load_from_file(src + "/" + f)
		var src_img := img.duplicate() as Image
		_join_white(src_img)
		var fur := _face_pixels(src_img)
		var top := _cloth_top(src_img)
		for y in img.get_height():
			for x in img.get_width():
				var c := src_img.get_pixel(x, y)
				if c.a > 0.1:
					img.set_pixel(x, y, _plate(src_img, x, y, top) if _is_cloth(c) else (_ramp(BODY, c.get_luminance() * 2.2) if fur.has(Vector2i(x, y)) else _recolor(c)))
		img.save_png(dst + "/" + f)

func _is_cloth(c: Color) -> bool:
	return c.a > 0.1 and c.s <= 0.42 and c.v > 0.55 and c.r > c.b + 0.03

## Em alguns quadros parte do pano é branco-azulado (parece aço): vira pano se estiver encostado nele.
func _join_white(img: Image) -> void:
	var top := _cloth_top(img)
	for pass_n in 8:
		var hits := []
		for y in range(top, mini(top + 14, img.get_height() - 1)):
			for x in range(1, img.get_width() - 1):
				var c := img.get_pixel(x, y)
				if c.a < 0.1 or _is_cloth(c) or c.s > 0.2 or c.v < 0.7:
					continue
				for n in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
					if _is_cloth(img.get_pixel(x + n.x, y + n.y)):
						hits.append(Vector2i(x, y))
						break
		for h in hits:
			img.set_pixelv(h, Color(0.93, 0.86, 0.74))
		if hits.is_empty():
			return

## Primeira linha do saiote (a que tem 4 ou mais pixels de pano): as placas começam nela em todo quadro.
func _cloth_top(img: Image) -> int:
	for y in range(img.get_height() / 3, img.get_height()):
		var n := 0
		for x in img.get_width():
			n += int(_is_cloth(img.get_pixel(x, y)))
		if n >= 4:
			return y
	return 0

## O pano vira placas de armadura: cada uma com 4 linhas, reflexo em cima e vão escuro embaixo.
func _plate(img: Image, x: int, y: int, top: int) -> Color:
	var l := img.get_pixel(x, y).get_luminance()
	var row := posmod(y - top, 4)
	var t: float = [0.95, 0.72, 0.5, 0.16][row]
	t *= 0.55 + 0.5 * l
	if x > 0 and not _is_cloth(img.get_pixel(x - 1, y)):
		t += 0.15   ## luz na beirada esquerda
	var out := _ramp(GOLD, t)
	out.a = img.get_pixel(x, y).a
	return out

func _is_steel(c: Color) -> bool:
	return c.a > 0.1 and c.b >= c.r - 0.03 and c.s < 0.65 and c.v > 0.16

## O rosto e as listras do lenço são cinza-azulados como o machado, e o focinho sumia. Manchas escuras
## desse tom viram pelo (usuário 15/12: "cara de cachorro"); a lâmina é uma mancha clara e continua aço.
func _face_pixels(img: Image) -> Dictionary:
	var seen := {}
	var fur := {}
	for y in img.get_height():
		for x in img.get_width():
			if seen.has(Vector2i(x, y)) or not _is_steel(img.get_pixel(x, y)):
				continue
			var blob: Array[Vector2i] = [Vector2i(x, y)]
			seen[blob[0]] = true
			var i := 0
			var light := 0
			while i < blob.size():
				var q := blob[i]
				i += 1
				light += int(img.get_pixelv(q).v > 0.62)
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						var n := q + Vector2i(dx, dy)
						if n.x < 0 or n.y < 0 or n.x >= img.get_width() or n.y >= img.get_height() or seen.has(n) or not _is_steel(img.get_pixelv(n)):
							continue
						seen[n] = true
						blob.append(n)
			if float(light) / blob.size() < 0.25:
				for q in blob:
					if img.get_pixelv(q).v < 0.75:   ## dentes ficam brancos
						fur[q] = true
	return fur

func _recolor(c: Color) -> Color:
	var l := c.get_luminance()
	var gold  := c.h >= 0.018 and c.h < 0.17 and c.s > 0.42 and c.v > 0.5
	var red   := (c.h < 0.018 or c.h > 0.95) and c.s > 0.72 and c.v > 0.6   # olhos e boca ficam
	var steel := c.s < 0.4 and c.v > 0.3 and c.b >= c.r - 0.03
	var out: Color
	if red:
		out = c
	elif gold:
		out = _ramp(GOLD, smoothstep(0.22, 0.88, l) * 1.05)   ## contraste de metal
	elif steel:
		out = _ramp(STEEL, l)
	else:
		out = _ramp(BODY, l * 1.9)
	out.a = c.a
	return out

func _ramp(r: Array, t: float) -> Color:
	var p := clampf(t, 0.0, 1.0) * (r.size() - 1)
	var i := mini(int(p), r.size() - 2)
	return (r[i] as Color).lerp(r[i + 1], p - i)
