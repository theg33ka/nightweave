extends SceneTree
const Sim=preload("res://src/simulation.gd")
const Wire=preload("res://src/wire.gd")
func _initialize()->void:
	call_deferred("test")
func test()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():quit(2);return
	var out:String=args[0]
	var view:=SubViewport.new()
	view.name="EnemyArtQA"
	view.size=Vector2i(1152,648)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var arena=load("res://art/arena_art.gd").new()
	view.add_child(arena)
	var sim:=Sim.new()
	sim.rng.seed=50200
	sim.add_player(1,0,0)
	sim.t=300.
	var frame:=sim.frame()
	var coords:=[Vector2(-300.,-115.),Vector2(-150.,-115.),Vector2(0.,-115.),Vector2(150.,-115.),Vector2(-245.,120.),Vector2(-35.,120.),Vector2(195.,120.)]
	var mobs:=PackedVector2Array()
	for k in range(7):
		mobs.append(coords[k]);mobs.append(Vector2(100+k,k));mobs.append(Vector2(.82,float(k)*.35))
	frame.mobs=mobs
	frame.hazards=PackedVector2Array([Vector2(20.,110.),Vector2(46.,.56)])
	var decoded:=Wire.unpack(Wire.pack(frame,1))
	if decoded.is_empty():push_error("visual fixture wire failed");quit(3);return
	arena.set_frame(decoded,1)
	for n in range(5):await RenderingServer.frame_post_draw
	var im:=view.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1152,648):push_error("empty arena QA capture");quit(4);return
	if im.save_png(out)!=OK:push_error("capture write failed");quit(5);return
	print("R5 VISUAL CAPTURE PASS: 7 kinds after wire roundtrip, ",im.get_size()," ",out)
	if args.size()>1:
		view.size=Vector2i(1280,720)
		var ui=load("res://src/interface.gd").new();view.add_child(ui);ui.enter()
		decoded.t=289.;decoded.lv=22;decoded.kills=943;decoded.defeated=true
		ui.defeat(decoded,"Кооп • 2",true)
		for n in range(5):await RenderingServer.frame_post_draw
		var final_image:=view.get_texture().get_image()
		if final_image==null or final_image.is_empty() or final_image.get_size()!=Vector2i(1280,720) or final_image.save_png(args[1])!=OK:
			push_error("defeat screenshot failed");quit(6);return
		print("R5 DEFEAT CAPTURE PASS: ",final_image.get_size()," ",args[1])
	view.queue_free();await process_frame;quit()