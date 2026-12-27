extends SceneTree
const Motion=preload("res://assets/heroes/hero_motion.gd")
const Weapons=preload("res://src/weapons.gd")
func _initialize():
	call_deferred("test")
func test():
	var out:=OS.get_cmdline_user_args()[0]
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="visual_polish"
	game.qa_dir=out
	game.set_process(false)
	game.set_physics_process(false)
	root.mode=Window.MODE_FULLSCREEN
	for j in 8:await RenderingServer.frame_post_draw
	for w in 4:
		game.ui.pick_gear(w)
		if game.ui.gear_stats.text!=Weapons.stats(w) or game.ui.gear_desc.text!=Weapons.DESC[w] or game.ui.armory!=w:
			quit(2);return
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("fullscreen-weapon-%d.png"%w))
	var native:=root.get_texture().get_image().get_size()
	print("FULLSCREEN rendered texture=",native," window=",root.size," canvas=",root.get_visible_rect().size)
	if native.x<1920 or native.y<1080:
		push_error("fullscreen did not render native resolution")
		quit(3);return
	game.ui.pick_role(7)
	game.start_solo(7,false)
	game.gate.end_session()
	game.art.set_frozen(false)
	game.ui.veil.hide()
	var sim=game.sim
	sim.players[1].cd=0.
	sim.players[1].action_age=999.
	for i in 12:
		sim.set_input(1,Vector2.UP,Vector2.RIGHT,false,true)
		sim.step(1./60)
		game.current=sim.frame()
		game.present(1./60)
		await RenderingServer.frame_post_draw
	var p:Dictionary=game.current.players[1]
	if Motion.selected_clip(p,sim.t,7)!="cast_walk":
		quit(4);return
	root.get_texture().get_image().save_png(out.path_join("fullscreen-hud.png"))
	print("FULLSCREEN PASS, four weapon presets and moving attack")
	game.queue_free()
	await process_frame
	quit()
