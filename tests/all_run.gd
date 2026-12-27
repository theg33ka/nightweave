extends SceneTree
func _initialize():
	call_deferred("test")
func test():
	var out=OS.get_cmdline_user_args()[0]
	for role in range(8):
		var game=load("res://main.tscn").instantiate()
		root.add_child(game)
		game.set_physics_process(false)
		game.set_process(false)
		game.qa_role="direction_test"
		game.qa_dir=out
		game.ui.pick_role(role)
		game.start_solo(role,false)
		game.gate.end_session()
		game.art.set_frozen(false)
		game.ui.veil.hide()
		for direction in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var before=game.sim.frame().players[1].p
			for tick in 24:
				game.sim.set_input(1,direction,Vector2.RIGHT,false,false)
				game.sim.step(1.0/60)
				game.current=game.sim.frame()
				game.present(1.0/60)
				await RenderingServer.frame_post_draw
			var p=game.current.players[1]
			if p.move_dir!=direction or (p.p-before).dot(direction)<10:
				quit(3)
				return
			root.get_texture().get_image().save_png(out.path_join("run%d_%d.png"%[role,[Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT].find(direction)]))
		game.queue_free()
		await process_frame
	print("ALL 32 RUN PASS")
	quit()
