extends Node2D

## Mapa infinito (estilo Vampire Survivors): sem paredes. O chão de areia é uma
## textura que se repete e acompanha a câmera, então dá para andar para qualquer
## lado sem fim. Grupo `map`.

const SAND := preload("res://tiles/sand.png")   ## desenhada por tools/sand_tile.gd, emenda nas bordas
const SAND_SIZE  := 512
const SAND_SCALE := 3.0    ## pixel do chão do mesmo tamanho dos pixels dos objetos (×2.5–3)

const PropsScript := preload("res://props.gd")

var _floor: Sprite2D

func _ready() -> void:
	add_to_group("map")
	y_sort_enabled = true   ## o cenário (props.gd) ordena junto com jogador e múmias
	_floor = Sprite2D.new()
	_floor.z_index        = -10
	_floor.texture        = SAND
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_floor.centered       = false
	_floor.region_enabled = true
	_floor.scale          = Vector2(SAND_SCALE, SAND_SCALE)
	add_child(_floor)
	var props := Node2D.new()
	props.set_script(PropsScript)
	add_child(props)
	add_child(preload("res://wind.gd").new())
	## chão e vento pulam junto com a câmera a cada quadro: interpolados, escorregariam
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_follow_camera()

func _process(_delta: float) -> void:
	_follow_camera()

## Reposiciona o chão em múltiplos do bloco para cobrir a tela + 1 bloco de folga.
func _follow_camera() -> void:
	var cam := get_viewport().get_camera_2d()
	var center := cam.get_screen_center_position() if cam else Vector2.ZERO
	var view   := get_viewport_rect().size / (cam.zoom if cam else Vector2.ONE)
	var block  := SAND_SIZE * SAND_SCALE
	var top_left := ((center - view / 2.0) / block).floor() * block
	var blocks := (view / block).ceil() + Vector2.ONE * 2.0
	_floor.position    = top_left
	_floor.region_rect = Rect2(Vector2.ZERO, blocks * SAND_SIZE)

# --- Caminho dos inimigos (usuário 15/12: "não ficarem travados nos sprites do mapa") ---
## Grade de células em volta do jogador; as que encostam na colisão de pirâmide, palmeira ou água são
## sólidas. Caminho livre = linha reta; com obstáculo no meio = A* contornando. Pontos são dos PÉS.

const CELL        := 32.0
const GRID_HALF   := 44       # células para cada lado do centro (~1400 px; múmia reaparece a 1050)
const REBUILD_AT  := 250.0    # o jogador andou isto: a grade é refeita em volta dele
const CLEARANCE   := 22.0     # folga até o obstáculo (corpo do Anúbis = 18 px para cada lado)

var _astar: AStarGrid2D
var _grid_center := Vector2.INF

func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if _grid_center.distance_to(to) > REBUILD_AT:
		_rebuild_grid(to)
	var a := _cell(from)
	var b := _free_cell_near(_cell(to))
	if not _astar.region.has_point(a) or _line_clear(from, to):
		return PackedVector2Array([from, to])
	## encostado no objeto (dentro da folga) o A* não sai do lugar: primeiro vai à célula livre mais perto
	if _solid(a):
		a = _free_cell_near(a)
		if _solid(a):
			return PackedVector2Array([from, to])
		return PackedVector2Array([from, _cell_center(a)])
	var ids := _astar.get_id_path(a, b)
	if ids.size() < 2:
		return PackedVector2Array([from, to])
	## corta caminho: vai direto ao ponto mais longe que dá para ver daqui
	var next := 1
	for i in range(mini(ids.size() - 1, 24), 1, -1):
		if _line_clear(from, _cell_center(ids[i])):
			next = i
			break
	var path := PackedVector2Array([from])
	for i in range(next, ids.size()):
		path.append(_cell_center(ids[i]))
	path.append(to)
	return path

func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / CELL).floor())

func _cell_center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL

func _solid(c: Vector2i) -> bool:
	return _astar.region.has_point(c) and _astar.is_point_solid(c)

## Ponto (dos pés) dentro de obstáculo ou da folga dele.
func is_blocked(p: Vector2) -> bool:
	return _astar != null and _solid(_cell(p))

## O jogador encosta no objeto e pisa numa célula sólida (por causa da folga): usa a livre mais perto.
func _free_cell_near(c: Vector2i) -> Vector2i:
	for r in 5:
		var best := c
		var best_d := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var n := c + Vector2i(x, y)
				var d := Vector2(x, y).length_squared()
				if d < best_d and not _solid(n):
					best = n
					best_d = d
		if best_d < INF:
			return best
	return c

## Os últimos 40 px não contam: o alvo pode estar encostado num objeto.
func _line_clear(from: Vector2, to: Vector2) -> bool:
	var d := from.distance_to(to)
	var dir := from.direction_to(to)
	var t := 0.0
	while t < d - 40.0:
		if _solid(_cell(from + dir * t)):
			return false
		t += CELL * 0.5
	return true

func _rebuild_grid(center: Vector2) -> void:
	_grid_center = center
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(_cell(center) - Vector2i(GRID_HALF, GRID_HALF), Vector2i.ONE * (GRID_HALF * 2 + 1))
	_astar.cell_size = Vector2(CELL, CELL)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for prop in get_tree().get_nodes_in_group("prop"):
		if prop.is_queued_for_deletion():
			continue
		if not prop.has_meta("cells"):
			prop.set_meta("cells", _prop_cells(prop))
		for c in prop.get_meta("cells"):
			if _astar.region.has_point(c):
				_astar.set_point_solid(c)

## Células cujo centro fica dentro da colisão do objeto, aumentada pela folga. Calculado uma vez por objeto.
func _prop_cells(prop: Node2D) -> Array:
	var out := {}
	for child in prop.get_children():
		var poly := PackedVector2Array()
		if child is CollisionPolygon2D:
			poly = child.polygon
		elif child is CollisionShape2D:
			var h: Vector2 = child.shape.size / 2.0
			poly = PackedVector2Array([-h, Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)])
		else:
			continue
		poly = Transform2D(0.0, prop.global_position + child.position) * poly
		for grown in Geometry2D.offset_polygon(poly, CLEARANCE):
			var r := Rect2(grown[0], Vector2.ZERO)
			for p in grown:
				r = r.expand(p)
			var c0 := _cell(r.position)
			var c1 := _cell(r.end)
			for y in range(c0.y, c1.y + 1):
				for x in range(c0.x, c1.x + 1):
					var c := Vector2i(x, y)
					if Geometry2D.is_point_in_polygon(_cell_center(c), grown):
						out[c] = true
	return out.keys()
