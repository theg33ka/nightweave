extends SceneTree
const Motion=preload("res://assets/heroes/hero_motion.gd")
const Weapons=preload("res://src/weapons.gd")
func _initialize():
	call_deferred("test")
func test():
	var out:=OS.get_cmdline_user_args()[0]
	var count:=0
	for role in range(8):
		var game=load("res://main.tscn").instantiate()
		root.add_child(game)
		game.set_physics_process(false)
		game.set_process(false)
		game.qa_role="attack_run_qa"
		game.qa_dir=out
		game.ui.pick_role(role)
		game.start_solo(role,false)
		game.gate.end_session()
		game.art.set_frozen(false)
		game.ui.veil.hide()
		for direction in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var p=game.sim.players[1]
			var before:Vector2=p.p
			var fired:int=p.fired
			p.cd=0.;p.reloading=0.;p.clip=Weapons.CLIP[int(p.weapon)];p.action_age=999.;p.hit_age=999.
			for tick in 9:
				game.sim.set_input(1,direction,Vector2.RIGHT,false,true)
				game.sim.step(1./60)
				game.current=game.sim.frame()
				game.present(1./60)
				await RenderingServer.frame_post_draw
			var frame:Dictionary=game.current.players[1]
			if p.fired<=fired or frame.move_dir!=direction or (Vector2(frame.p)-before).dot(direction)<10.:
				push_error("No moving attack simulation");quit(2);return
			if Motion.selected_clip(frame,game.sim.t,role)!="cast_walk":
				push_error("Wrong moving-attack atlas");quit(3);return
			var a:=Motion.region_for({"moving":true,"action_age":.13,"run_distance":0.},0.,role)
			var b:=Motion.region_for({"moving":true,"action_age":.13,"run_distance":56.},0.,role)
			if a.x==b.x or a.y!=b.y:quit(4);return
			root.get_texture().get_image().save_png(out.path_join("attack%d_%d.png"%[role,[Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT].find(direction)]))
			count+=1
		game.queue_free()
		await process_frame
	print("ATTACK RUN PASS ",count," actual shots while moving, 8 heroes x 4 directions, distance-driven gait")
	quit()
