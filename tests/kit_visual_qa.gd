extends SceneTree
const K=preload("res://src/loadouts.gd")
const S=preload("res://src/simulation.gd")
func _initialize():
	call_deferred("test")
func test():
	var out:=OS.get_cmdline_user_args()[0]
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="kit_visual"
	game.qa_dir=out
	game.set_process(false);game.set_physics_process(false)
	var checked:=0
	for role in 8:
		game.ui.pick_role(role)
		for slot in 3:
			game.ui.pick_gear(slot)
			if game.ui.gear_buttons.size()!=3 or game.ui.gear_desc.text!=K.desc(role,slot) or game.ui.armory!=slot or game.ui.gear_stats.text!=K.stats(role,slot):
				quit(2);return
			await RenderingServer.frame_post_draw
			if role in [0,7]:root.get_texture().get_image().save_png(out.path_join("menu%d_%d.png"%[role,slot]))
			checked+=1
	game.ui.pick_role(7);game.ui.pick_gear(0)
	game.start_solo(7,false);game.gate.end_session();game.art.set_frozen(false)
	var s=game.sim
	var p:Dictionary=s.players[1]
	p.cd=0.;p.ranks[26]=1;p.fired=2
	s.spawn(Vector2.ZERO,0)
	s.mobs.values().back().p=Vector2(230,0)
	for j in 10:
		s.set_input(1,Vector2.UP,Vector2.RIGHT,false,true)
		s.step(1./60)
		game.current=s.frame();game.present(1./60)
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("vega-transformed.png"))
	print("KIT UI PASS ",checked," selectable hero variants and Vega transformed attack on arena")
	game.queue_free()
	await process_frame
	quit()
