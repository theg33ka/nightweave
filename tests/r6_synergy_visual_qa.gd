extends SceneTree
# Opt-in fixture only. Six actual simulation events, their real wire frames
# and the production arena renderer. Explicit ranks arrange reproducible
# showcases; this is not a normal earned-upgrade run or human playthrough.
const Sim=preload("res://src/simulation.gd")
const Wire=preload("res://src/wire.gd")
const U=preload("res://src/upgrades.gd")
const P=preload("res://src/hero_power.gd")
const NAMES=["heart_swarm","lunar_guard","running_tide","signature_link","afterglow","last_light"]
func _initialize()->void:
	call_deferred("test")
func arena(role:int)->Variant:
	var s=Sim.new()
	s.seed_value=9401;s.rng.seed=9401;s.t=630.;s.lv=18;s.first_wave=false;s.spawn_cd=999.;s.pack_cd=999.;s.elite_cd=999.
	s.add_player(1,role,0,0)
	s.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,false)
	s.players[1].hp=30.
	# Actual enemies and shards form the backdrop, not a fabricated frame/FX.
	for i in 12:
		s.spawn(Vector2.ZERO,i%6)
		var m:Dictionary=s.mobs.values().back()
		m.p=Vector2.from_angle(float(i)*TAU/12.)*(185.+float(i%3)*48.);m.hp=100.;m.max=100.
	for i in 5:s.loot(Vector2.from_angle(i*TAU/5.)*145.,1)
	return s
func near_enemy(s,at:Vector2)->int:
	s.spawn(Vector2.ZERO,2)
	var mid:int=int(s.mobs.keys().back())
	s.mobs[mid].p=at;s.mobs[mid].hp=100.;s.mobs[mid].max=100.
	return mid
func own_spark(s,k:int,minlife:float=0.)->bool:
	for e in s.sparks:
		if int(e.k)==k and float(e.life)>=minlife and Vector2(e.p).distance_squared_to(s.players[1].p)<9.:return true
	return false
func ring(s,radius:float)->bool:
	for e in s.hero_fx:
		if String(e.kind)=="burst" and is_equal_approx(float(e.b.x),radius):return true
	return false
func fixture(index:int)->Dictionary:
	var role:int=[5,0,3,1,4,1][index]
	var s=arena(role);var p:Dictionary=s.players[1]
	var link:Dictionary=U.SYNERGIES[index]
	p.ranks[int(link.a)]=int(link.need);p.ranks[int(link.b)]=int(link.need)
	var checked:=false
	match index:
		0:
			near_enemy(s,Vector2(150,0))
			var hp0:=float(p.hp)
			s.shot(Vector2(139,0),Vector2.RIGHT,1,1.,1)
			s.step(1./60.)
			checked=p.hp>hp0+2. and own_spark(s,3)
		1:
			near_enemy(s,s.orbit_centers(p,s.t)[0])
			s.run_perks(p,.01,0.)
			checked=p.hp>30. and own_spark(s,3)
		2:
			p.step_charge=239.
			s.run_perks(p,.01,3.)
			var moved:=false
			for gem in s.gems.values():moved=moved or bool(gem.get("rush",false))
			checked=moved and ring(s,180.)
		3:
			near_enemy(s,Vector2(110,0))
			P.advance(s,p,1,.5,Vector2.RIGHT,{"auto":true})
			checked=int(p.get("cast_serial",0))>0 and own_spark(s,2)
		4:
			var bystander:=near_enemy(s,Vector2(65,0)+Vector2(160,0))
			s.shot_kill_perks(p,Vector2(160,0),10.)
			checked=s.mobs.has(bystander) and float(s.mobs[bystander].hp)<100. and ring(s,76.)
		5:
			p.hp=15.;p.inv=0.
			s.hit_player(p,2.,Vector2(50,0),.63)
			checked=is_equal_approx(p.inv,1.15) and p.blink_id==1 and own_spark(s,3,.60)
	if not checked:return {}
	var f:=Wire.unpack(Wire.pack(s.frame(),1))
	if f.is_empty() or f.mobs.is_empty():return {}
	# Verify the same actual FX traversed compact production wire.
	var wire_has:=false
	if index in [2,4]:
		for e in f.hero_fx:
			if e.kind=="burst" and absf(float(e.b.x)-(180. if index==2 else 76.))<1.:wire_has=true
	else:
		var list:PackedVector2Array=f.fx
		for i in range(0,list.size(),2):
			if int(list[i+1].x)==(2 if index==3 else 3) and list[i].distance_to(f.players[1].p)<4.:wire_has=true
	if not wire_has:return {}
	return f
func test()->void:
	var args:=OS.get_cmdline_user_args()
	var probe:=args.has("--probe-only")
	if not probe and args.is_empty():quit(2);return
	var out:String="" if probe else args[0]
	if not probe:DirAccess.make_dir_recursive_absolute(out)
	var seen_images:Dictionary={}
	for i in NAMES.size():
		var f:=fixture(i)
		if f.is_empty():printerr("R6 LINK FX FAIL "+NAMES[i]);quit(3);return
		if not probe:
			# Every fixture is an independent simulation context. Reusing the
			# renderer for equal mission seconds would legitimately freeze its
			# interpolator and accidentally capture a previous fixture.
			var view:=SubViewport.new()
			view.name="R6SynergyWorld"
			view.size=Vector2i(1280,720)
			view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			root.add_child(view)
			var rendered=load("res://art/arena_art.gd").new()
			view.add_child(rendered)
			await process_frame
			rendered.set_frame(f,1)
			for j in 5:await RenderingServer.frame_post_draw
			var im:=view.get_texture().get_image()
			if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or im.save_png(out.path_join(NAMES[i]+".png"))!=OK:
				printerr("R6 LINK CAPTURE FAIL "+NAMES[i]);quit(4);return
			var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(im.get_data())
			var digest:=hash.finish().hex_encode()
			if seen_images.has(digest):printerr("DUPLICATE R6 LINK FRAME "+NAMES[i]);quit(5);return
			seen_images[digest]=true
			print("R6 RENDER RAW SHA ",NAMES[i]," ",digest," role=",f.players[1].role)
			view.queue_free();await process_frame
		print("R6 LINK FX PASS "+NAMES[i]+(" actual wire only" if probe else " actual wire and arena screenshot"))
	print("R6 SYNERGY VISUAL "+("PROBE" if probe else "RENDER")+" 6 PASS / 0 FAIL")
	quit(0)
