extends SceneTree
# Screenshots use real UI and simulation state. Fixture XP is not a played run.
var g
var out:String
func _initialize()->void:call_deferred("test")
func capture(name:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.save_png(out.path_join(name+".png"))!=OK:push_error("capture "+name)
func test()->void:
	out=OS.get_cmdline_user_args()[0]
	g=load("res://main.tscn").instantiate();root.add_child(g)
	g.qa_role="visual";g.qa_dir=out;g.set_process(false);g.set_physics_process(false)
	g.ui.selection_lobby({1:{"role":2,"arm":0,"ready":true,"locked":false},9:{"role":6,"arm":1,"ready":false,"locked":false}},1,"IP: 127.0.0.1  •  UDP 27841")
	await capture("01-lobby")
	g.ui.armory=0;g.start_solo(2,false)
	var s=g.sim
	s.first_wave=false;s.spawn_cd=999.;s.pack_cd=999.;s.elite_cd=999.
	while s.lv<5:s.gain(s.threshold())
	g._publish_frame(false)
	await capture("02-choice")
	s.choose_form(1,2)
	while s.players[1].pending>0:s.choose(1,s.players[1].cards[0])
	g._publish_frame(false)
	# Exercise the exact primary attack with actual geometry.
	for j in 8:
		s.spawn(Vector2.ZERO,2)
		var m:Dictionary=s.mobs.values().back();m.p=Vector2(100.+j*14.,float(j%3-1)*25.);m.hp=800.;m.max=800.
	s.set_input(1,Vector2.ZERO,Vector2.RIGHT,true,false)
	for n in 48:s.t+=1./60.;s.update_player(1,1./60.)
	g._publish_frame(false)
	await capture("03-hud")
	g.gate.set_manual(true);g.ui.set_inspect(true)
	await capture("04-pause-alt")
	g.ui.set_inspect(false);g.ui.toggle_inventory()
	await capture("05-inventory")
	g.leave("",false);quit()
