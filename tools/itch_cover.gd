extends SceneTree
func _initialize(): _run()
func spr(p: Node, path: String, pos: Vector2, k: float):
	var s := Sprite2D.new(); s.texture = load(path); s.scale = Vector2(k, k); s.position = pos; s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; p.add_child(s); return s
func _run():
	await create_timer(0.3).timeout
	var v := SubViewport.new(); v.size = Vector2i(630, 500); v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v)
	## fundo: as camadas do título, 200 px de altura x 2,5
	for l in [["sky", 100], ["clouds", 60], ["pyramids", 30], ["dunes_far", 100], ["dunes_near", 100]]:
		var s = spr(v, "res://backgrounds/title_%s.png" % l[0], Vector2.ZERO, 2.5); s.centered = false; s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED; s.region_enabled = true; s.region_rect = Rect2(l[1], 0, 252, 200)
	var m := "res://characters/mummy/menor_%s/%s.png"
	for d in [[82, 342, "clara"], [188, 322, "escura"], [442, 322, "clara"], [548, 342, "escura"], [132, 414, "escura"], [498, 414, "clara"]]:
		spr(v, m % [d[2], "south"], Vector2(d[0], d[1]), 2.0)
	spr(v, "res://characters/rick/south.png", Vector2(315, 388), 3.0)
	var y := 22
	for t in ["HORDAS", "DO DESERTO"]:
		var lb := Label.new(); lb.text = t; lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lb.position = Vector2(0, y); lb.size = Vector2(630, 100); y += 96
		lb.add_theme_font_size_override("font_size", 88); lb.add_theme_color_override("font_color", Color(0.95, 0.78, 0.28)); lb.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.03)); lb.add_theme_constant_override("outline_size", 16); v.add_child(lb)
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw; v.get_texture().get_image().save_png(OS.get_environment("HOME") + "/Downloads/itch/capa_630x500.png"); quit()
