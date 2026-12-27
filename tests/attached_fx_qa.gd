extends SceneTree
const Wire=preload("res://src/wire.gd")
func _initialize():
	call_deferred("test")

func test():
	var out:=OS.get_cmdline_user_args()[0]
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="attached_fx_qa"
	game.qa_dir=out
	game.set_process(false)
	game.set_physics_process(false)
	game.start_solo(6,false)
	game.gate.end_session()
	game.art.set_frozen(false)
	game.ui.veil.hide()
	var sim=game.sim
	sim.add_player(23,0,1)
	sim.players[23].p=Vector2(80,45)
	sim.players[1].form_mask=1
	sim.players[1].hero.cd=0.
	var sampled:=0
	var seen_anchors:={}
	for j in 44:
		sim.set_input(1,Vector2.RIGHT,Vector2.RIGHT,false,false)
		sim.set_input(23,Vector2.DOWN,Vector2.RIGHT,false,false)
		sim.step(1./60.)
		if j%4==0:
			var view:=Wire.unpack(Wire.pack(sim.frame(),1))
			if view.is_empty():quit(2);return
			game.current=view
			game.present(1./15.)
			for w in view.players[1].attached_fx.get("radio",[]):
				var anchor:=int(w.anchor)
				if anchor>0:
					seen_anchors[anchor]=true
					if Vector2(w.c).distance_to(view.players[anchor].p)>4.:
						push_error("FX detached from simulation source");quit(3);return
					var expected:Vector2=game.art._screen(game.art._blended(game.art._old_p,anchor,view.players[anchor].p))
					if game.art._effect_center(w).distance_to(expected)>0.01:
						push_error("FX detached from rendered source");quit(4);return
					sampled+=1
		await RenderingServer.frame_post_draw
		if j==28:root.get_texture().get_image().save_png(out.path_join("coop-wave.png"))
	if sampled<8 or not seen_anchors.has(1) or not seen_anchors.has(23):
		quit(5);return
	sim.players[23].p=sim.players[1].p+Vector2(1000,-100)
	sim.step(1./60.)
	game.current=Wire.unpack(Wire.pack(sim.frame(),1))
	game.present(1./15.)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("coop-offscreen.png"))
	print("ATTACHED FX PASS: ",sampled," source-locked radio snapshots; both player anchors; network roundtrip; offscreen render.")
	game.queue_free()
	await process_frame
	quit()
