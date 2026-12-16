extends SceneTree
## prints do itch: joga de verdade, sem salvar nada. Argumento de ambiente QUAL escolhe a cena.
const O := "user://prints/"
var bal; var st
func _initialize(): _run()
func foto(n): await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(O + n + ".png")
func fr(n): for i in n: await process_frame
func _run():
	await create_timer(0.3).timeout; root.gui_disable_input = true; DirAccess.make_dir_recursive_absolute(O)
	bal = root.get_node("Balance"); st = root.get_node("PlayerStats")
	var q := OS.get_environment("QUAL")
	if q == "menu":
		change_scene_to_file("res://title_screen.tscn"); await fr(90); await foto("titulo")
		change_scene_to_file("res://char_select.tscn"); await fr(40); await foto("personagem"); quit(); return
	st.reset(); st.selected_character = "evelyn" if q == "horda" else "rick"
	change_scene_to_file("res://main.tscn"); await fr(3)
	var wm = get_first_node_in_group("wave_manager"); var pl = get_first_node_in_group("player"); var hud = get_first_node_in_group("hud")
	var alvo := {"horda": 5, "boss": 10, "carta": 3}[q] as int
	for e in get_nodes_in_group("enemy"): e.queue_free()
	wm._pending = 0; await fr(3)
	## nível e cartas de verdade, como numa partida normal naquela horda
	var nv := {"horda": 9, "boss": 17, "carta": 6}[q] as int
	while hud.level < nv:
		hud._level_up(); [st.upgrade_fire_rate, st.upgrade_force, st.upgrade_resistance, st.upgrade_speed, st.upgrade_fire_rate, st.upgrade_regen][hud.level % 6].call(hud.level)
	hud._pending_levels = 0; hud._xp = int(hud._xp_needed * 0.1); hud._update_xp()
	var props := get_nodes_in_group("prop"); var melhor := Vector2(700, 400)
	for p in props:
		if q == "horda" and p.collision_layer == 16: melhor = p.get_meta("base") + Vector2(-330, 130); break
		if q != "horda" and p.get_meta("radius", 0.0) > 200 and p.collision_layer != 16: melhor = p.get_meta("base") + Vector2(330, 60); break
	pl.global_position = melhor; pl.reset_physics_interpolation(); await fr(60)
	wm.wave = alvo; wm._spawn_wave()
	if q == "carta":
		await fr(60 * 5); hud.add_xp(hud._xp_needed - hud._xp); await fr(40); await foto("carta"); quit(); return
	if q == "boss": await fr(70); var b = get_first_node_in_group("boss"); b.position = pl.position + Vector2(-330, -40); b.reset_physics_interpolation()
	for i in 24:
		await fr(24); hud._xp = mini(hud._xp, int(hud._xp_needed * 0.7)); hud.heal(40 if hud.hp < hud.hp_bar.max_value * 0.5 else 0); await foto("%s_%02d" % [q, i])
	quit()
