extends SceneTree
# Opt-in actual renderer and production simulation/wire fixture. Deliberately
# arranged entities (not a normal run); compare at exact 1152x648/1280x720.
const Sim=preload("res://src/simulation.gd")
const Wire=preload("res://src/wire.gd")
var out: String
var view: SubViewport
var arena: Node2D
func _initialize()->void:
	call_deferred("test")
func die(reason:String)->void:
	printerr("R7 ART FAIL: "+reason)
	quit(3)
func take(name:String, size:Vector2i)->Image:
	for i in range(4):await RenderingServer.frame_post_draw
	var im:=view.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=size or im.save_png(out.path_join(name+".png"))!=OK:
		return null
	return im
func sha(im:Image)->String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(im.get_data())
	return h.finish().hex_encode()
func wire(s)->Dictionary:
	return Wire.unpack(Wire.pack(s.frame(),1))
func spawn_at(s,kind:int,pos:Vector2,angle:float,braced:bool=false)->int:
	s.spawn(Vector2.ZERO,kind)
	var id:int=int(s.mobs.keys().back())
	var m:Dictionary=s.mobs[id]
	m.p=pos
	m.f=angle
	if braced:
		m.phase=1
		m.heading=Vector2.from_angle(angle)
	return id
func phase_time(id:int,phase:float)->float:
	var offset:=float(id%71)*2.1
	return (ceil((780.*21.+offset)/TAU)*TAU+phase-offset)/21.
func test()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():quit(2);return
	out=args[0]
	DirAccess.make_dir_recursive_absolute(out)
	view=SubViewport.new()
	view.name="R7EnemyArtQA"
	view.size=Vector2i(1152,648)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	arena=load("res://art/arena_art.gd").new()
	view.add_child(arena)
	var s=Sim.new()
	s.seed_value=7074;s.rng.seed=7074;s.t=780.;s.lv=19
	s.add_player(1,7,0,0)
	var pos0:Vector2=s.players[1].p
	var positions: Array[Vector2]=[Vector2(-320,-126),Vector2(-160,-126),Vector2(0,-126),Vector2(160,-126),Vector2(320,-126),Vector2(-295,108),Vector2(-106,108),Vector2(121,108),Vector2(297,108)]
	var kinds:=[0,1,2,3,4,5,4,6,7]
	var ids: Array[int]=[]
	for i in range(9):ids.append(spawn_at(s,kinds[i],pos0+positions[i],.35*float(i),i==6))
	var f:=wire(s)
	if f.is_empty():die("production wire rejected one enemy kind");return
	var got: Dictionary={}
	for i in range(0,f.mobs.size(),3):
		got[int(f.mobs[i+1].x)]=int(f.mobs[i+1].y)
	for i in range(9):
		if got.get(ids[i],-1)!=i:die("visual ID mismatch "+str(i));return
	print("R7 ART IDs PASS ",got)
	arena.set_frame(f,1)
	var lineup:=await take("lineup_1152",Vector2i(1152,648))
	if lineup==null:die("lineup empty");return
	# Two authoritative timestamps put the same wisp in different wing art.
	# Nothing else is reset or moved. Crop a tight ROI to exclude other actors.
	s.t=phase_time(ids[8],PI*.5)
	f=wire(s);arena.set_frame(f,1)
	await create_timer(.18).timeout
	var open:=await take("wing_open",Vector2i(1152,648))
	if open==null:die("open wing frame");return
	s.t=phase_time(ids[8],PI*1.5)
	f=wire(s);arena.set_frame(f,1)
	await create_timer(.18).timeout
	var tuck:=await take("wing_tuck",Vector2i(1152,648))
	if tuck==null:die("tuck wing frame");return
	var point: Vector2=Vector2(576,324)+positions[8]*1.25
	var roi:=Rect2i(Vector2i(point)-Vector2i(29,31),Vector2i(58,62))
	var a:=open.get_region(roi)
	var b:=tuck.get_region(roi)
	if sha(a)==sha(b):die("same two wisp pose pixels");return
	# A *shared pause* freezes visual motion; wait well beyond one cycle.
	arena.set_frozen(true)
	var paused:=await take("frozen",Vector2i(1152,648))
	await create_timer(.6).timeout
	var delayed:=await take("frozen_delayed",Vector2i(1152,648))
	if paused==null or delayed==null or sha(paused)!=sha(delayed):
		die("shared freeze not visually stable");return
	arena.set_frozen(false)
	print("R7 ART WING/PAUSE PASS ",sha(a)," ",sha(b)," ",sha(paused))
	# New independent context: dense, genuine spawned IDs with overlapping
	# silhouettes. This also stresses the wisp-after-ground painter ordering.
	view.size=Vector2i(1280,720)
	arena.queue_free()
	await process_frame
	arena=load("res://art/arena_art.gd").new()
	view.add_child(arena)
	s=Sim.new();s.seed_value=7075;s.rng.seed=7075;s.t=1320.;s.lv=35
	s.add_player(1,7,0,0)
	pos0=s.players[1].p
	var rng:=RandomNumberGenerator.new();rng.seed=7075
	for i in range(105):
		var point2:=Vector2(rng.randf_range(-480.,480.),rng.randf_range(-258.,258.))
		if point2.length()<45.:point2+=Vector2(120.,0.)
		spawn_at(s,[0,1,2,4,5,6,7,7,3][i%9],pos0+point2,(-point2).angle(),false)
	f=wire(s)
	if f.is_empty() or f.mobs.size()/3<100:
		die("dense production wire fixture incomplete");return
	arena.set_frame(f,1)
	var dense:=await take("dense_1280",Vector2i(1280,720))
	if dense==null:die("dense capture empty");return
	print("R7 ART DENSE PASS ",f.mobs.size()/3," actors ",sha(dense))
	view.queue_free()
	await process_frame
	quit(0)
