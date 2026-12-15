extends SceneTree
## Desenha tiles/sand.png (512×512, emenda nas bordas): dunas suaves, ondinhas de vento, pedras, rachaduras.
## godot --headless --path . -s tools/sand_tile.gd
const N := 512
const PAL := [Color("cf9d60"), Color("d9a96a"), Color("e2b273"), Color("e8bb7c"), Color("efc587")]
const DARK := Color("b98850")
const ROCK := [Color("8a6238"), Color("a77b4b"), Color("c79a63")]
var img: Image
var rng := RandomNumberGenerator.new()

## Ruído de valor que repete certinho em N px (o get_seamless_image do Godot deixava vincos retos).
func _noise(sd: int, cells: int, octaves: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N * N)
	var amp := 1.0
	var total := 0.0
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for o in octaves:
		var g := PackedFloat32Array()
		for i in cells * cells:
			g.append(r.randf())
		for y in N:
			var fy := float(y) * cells / N
			var y0 := int(fy); var ty := smoothstep(0.0, 1.0, fy - y0); var y1 := (y0 + 1) % cells
			for x in N:
				var fx := float(x) * cells / N
				var x0 := int(fx); var tx := smoothstep(0.0, 1.0, fx - x0); var x1 := (x0 + 1) % cells
				out[y * N + x] += amp * lerpf(lerpf(g[y0 * cells + x0], g[y0 * cells + x1], tx), lerpf(g[y1 * cells + x0], g[y1 * cells + x1], tx), ty)
		total += amp
		amp *= 0.5
		cells *= 2
	for i in N * N:
		out[i] /= total
	return out

func _put(x: int, y: int, c: Color) -> void:
	img.set_pixel(posmod(x, N), posmod(y, N), c)

func _initialize() -> void:
	rng.seed = 11
	img = Image.create(N, N, false, Image.FORMAT_RGBA8)
	var dunes := _noise(7, 5, 3)
	var warp := _noise(21, 6, 2)
	var mask := _noise(33, 5, 2)
	var tone := []
	for y in N:
		for x in N:
			var v := clampf((dunes[y * N + x] - 0.5) * 1.45 + 0.5, 0.0, 0.999) * 5.0
			var i := int(v)
			var f := v - i
			## passagem entre tons em pontilhado (2 passos)
			if i < 4 and ((f > 0.86 and (x + y) % 2 == 0) or (f > 0.72 and x % 2 == 0 and y % 2 == 0)):
				i += 1
			tone.append(i)
	## ondinhas de vento: 42 cristas no bloco, tortas pelo ruído, só em algumas áreas e com falhas
	for y in N:
		for x in N:
			var i: int = tone[y * N + x]
			var m := mask[y * N + x]
			var p := fposmod((float(y) + (warp[y * N + x] - 0.5) * 46.0 + 2.5 * sin(TAU * x * 5.0 / N)) * 42.0 / N, 1.0) * 12.2
			if m > 0.47:
				var strong := m > 0.56
				if p < 1.0 and (strong or (x / 3 + y) % 3 != 0):
					i += 1
				elif p >= 1.0 and p < 2.0 and (strong or (x / 2) % 2 == 0):
					i -= 1
			var c: Color = DARK.lerp(PAL[0], 0.5) if i < 0 else PAL[mini(i, 4)]
			if rng.randf() < 0.012:
				c = PAL[clampi(i + (1 if rng.randf() < 0.5 else -1), 0, 4)]
			img.set_pixel(x, y, c)
	## pedras com luz em cima e sombra à direita embaixo
	for k in 34:
		_rock(rng.randi_range(0, N), rng.randi_range(0, N), rng.randi_range(1, 3))
	for k in 14:   ## grupinhos
		var cx := rng.randi_range(0, N); var cy := rng.randi_range(0, N)
		for j in rng.randi_range(3, 5):
			_rock(cx + rng.randi_range(-9, 9), cy + rng.randi_range(-6, 6), rng.randi_range(1, 2))
	for k in 160:
		_put(rng.randi_range(0, N), rng.randi_range(0, N), ROCK[rng.randi_range(1, 2)])
	## rachaduras finas
	for k in 9:
		var p := Vector2(rng.randf() * N, rng.randf() * N)
		var a := rng.randf() * TAU
		for s in rng.randi_range(12, 26):
			_put(int(p.x), int(p.y), DARK)
			if s % 3 == 0:
				_put(int(p.x), int(p.y) + 1, PAL[4])
			a += rng.randf_range(-0.55, 0.55)
			p += Vector2.from_angle(a) * Vector2(1.0, 0.7)
	img.save_png(ProjectSettings.globalize_path("res://tiles/sand.png"))
	## ruído que repete, usado pela poeira do vento (wind.gd)
	var puff := _noise(51, 4, 4)
	var out := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var v := clampf((puff[y * 4 * N + x * 4] - 0.5) * 1.7 + 0.5, 0.0, 1.0)
			out.set_pixel(x, y, Color(v, v, v))
	out.save_png(ProjectSettings.globalize_path("res://tiles/wind_noise.png"))
	quit()

func _rock(x: int, y: int, r: int) -> void:
	for dy in range(-r + 1, r + 1):
		for dx in range(-r, r + 2):
			var e := pow(dx / (r + 0.6), 2) + pow(dy / (r * 0.8 + 0.3), 2)
			if pow((dx - 1) / (r + 0.8), 2) + pow((dy - 1) / (r * 0.8 + 0.3), 2) <= 1.0 and e > 1.0:
				_put(x + dx, y + dy, DARK)
			elif e <= 1.0:
				_put(x + dx, y + dy, ROCK[2] if dy < 0 or (dy == 0 and dx < 0) else (ROCK[0] if dy == r or dx >= r else ROCK[1]))
