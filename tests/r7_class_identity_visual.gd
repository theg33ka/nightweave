extends SceneTree
# Explicitly arranged *visual* fixtures using genuine simulation objects,
# actual FX wire encoding, and the production arena. Not earned play.
const Sim=preload("res://src/simulation.gd")
const Wire=preload("res://src/wire.gd")
const Powers=preload("res://src/hero_power.gd")
const NAMES=["nema","rinn","mara","teira","essa","saya","luma","vega"]
var out:String
var view:SubViewport
var arena:Node2D
func _initialize()->void:
	call_deferred("test")
func die(reason:String)->void:
	printerr("R7 CLASS ART FAIL: "+reason)
	quit(3)
func base(role:int,with_mobs:bool=true):
	var s=Sim.new()
	s.seed_value=7041;s.rng.seed=7041;s.t=630.;s.lv=19
	s.add_player(1,role,0,0)
	if with_mobs:
		for j in range(10):
			s.spawn(Vector2.ZERO,j%8)
			var m:Dictionary=s.mobs.values().back()
			m.p=Vector2.from_angle(j*TAU/10.)*(175.+float(j%3)*49.)
	return s
func wire(s)->Dictionary:
	return Wire.unpack(Wire.pack(s.frame(),1))
func new_arena()->void:
	if is_instance_valid(arena):
		arena.queue_free()
		await process_frame
	arena=load("res://art/arena_art.gd").new()
	view.add_child(arena)
	await process_frame
func take(name:String)->Image:
	for i in range(4):await RenderingServer.frame_post_draw
	var im:=view.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1152,648):return null
	if not name.is_empty() and im.save_png(out.path_join(name+".png"))!=OK:return null
	return im
func arrangement(role:int)->Dictionary:
	var s=base(role)
	var p:Dictionary=s.players[1]
	var o:Vector2=p.p
	var a:=o+Vector2(-170,-80)
	var b:=o+Vector2(150,-105)
	var c:=o+Vector2(116,109)
	var types:Array=[]
	match role:
		0:
			p.ranks[18]=2
			p.hero.ward=true
			Powers.fx(s,role,"bastion",a,Vector2(65,0),.40)
			Powers.fx(s,role,"burst",o,Vector2(83,0),.33)
			types=["bastion","burst"]
		1:
			Powers.fx(s,role,"mirror",a,Vector2(14,0),.65)
			Powers.fx(s,role,"frost",a,b,.36)
			Powers.fx(s,role,"frost",b,c,.36)
			types=["mirror","frost"]
		2:
			p.ranks[18]=2
			p.hero.left=1.6;p.hero.phase=.6;p.hero.duration=2.2;p.hero.wells=[a,b]
			Powers.fx(s,role,"anchor_well",a,Vector2(84,1.2),.34)
			Powers.fx(s,role,"burst",c,Vector2(77,0),.33)
			types=["anchor_well","burst"]
		3:
			p.hero.waves=[{"p":b,"dir":Vector2(.9,-.35).normalized(),"slot":0,"born":s.t-.3}]
			p.mines=[{"p":a,"left":.50}]
			Powers.fx(s,role,"trapline",o+Vector2(-220,75),c,.4)
			Powers.fx(s,role,"cone",o,Vector2(137,-.5),.30)
			types=["trapline","cone"]
		4:
			p.mines=[{"p":o+Vector2(-62,85),"left":.50}]
			Powers.fx(s,role,"seed",a,Vector2(62,0),.65)
			Powers.fx(s,role,"vine",a,b,.4)
			Powers.fx(s,role,"sigil",b,Vector2(14,0),.4)
			types=["seed","vine","sigil"]
		5:
			p.kit_decoys=[{"p":a,"left":.81,"power":12.},{"p":b,"left":.6,"power":12.}]
			p.mines=[{"p":c,"left":.56}]
			Powers.fx(s,role,"lure",o+Vector2(70,80),Vector2(13,0),.4)
			Powers.fx(s,role,"fox",a,o+Vector2(180,-20),.4)
			types=["lure","fox"]
		6:
			p.hero.broadcast=[{"c":o,"anchor":1,"age":.39,"face":0.}]
			Powers.fx(s,role,"spark",a,Vector2(12,0),.40)
			Powers.fx(s,role,"spark",b,Vector2(12,0),.40)
			Powers.fx(s,role,"line",a,b,.40)
			types=["spark","line"]
		7:
			Powers.fx(s,role,"scan",o+Vector2(-110,110),b,.60)
			Powers.fx(s,role,"line",o,b+Vector2(156,50),.30)
			types=["scan","line"]
	for item in s.hero_fx:item.life=float(item.max)*.65
	# All source slots use their real role skin and the fixed shot schema.
	for j in range(3):
		s.shot(o+Vector2(-65+56*j,152),Vector2(.98,-.1).normalized(),[0,1,3][j],12.,1,role,190.)
	var f:=wire(s)
	if f.is_empty():return {}
	var seen:Dictionary={}
	for i in f.hero_fx:seen[String(i.kind)]=true
	for kind in types:
		if not seen.has(kind):return {}
	var shots:PackedVector2Array=f.shots
	for i in range(0,shots.size(),3):
		if floori(shots[i+1].y/4.)-1!=role:return {}
	if shots.size()!=9:return {}
	return f

func luma(c:Color)->float:
	return .2126*c.r+.7152*c.g+.0722*c.b
func diff_mask(im:Image,bg:Image,roi:Rect2i)->PackedByteArray:
	var bits:=PackedByteArray()
	bits.resize(roi.size.x*roi.size.y)
	var i:=0
	for y in range(roi.position.y,roi.end.y):
		for x in range(roi.position.x,roi.end.x):
			bits[i]=1 if absf(luma(im.get_pixel(x,y))-luma(bg.get_pixel(x,y)))>.075 else 0
			i+=1
	return bits
func count(bits:PackedByteArray)->int:
	var n:=0
	for b in bits:n+=int(b)
	return n
func overlap(a:PackedByteArray,b:PackedByteArray)->float:
	var joint:=0
	var union:=0
	for i in a.size():
		if a[i] or b[i]:union+=1
		if a[i] and b[i]:joint+=1
	return float(joint)/maxi(1,union)
func test()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():quit(2);return
	out=args[0];DirAccess.make_dir_recursive_absolute(out)
	view=SubViewport.new();view.size=Vector2i(1152,648)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for role in range(8):
		var f:=arrangement(role)
		if f.is_empty():die("production wire rejected arranged role "+str(role));return
		await new_arena()
		arena.set_frame(f,1)
		var im:=await take("class_"+NAMES[role])
		if im==null:die("actual role viewport "+str(role));return
		print("R7 CLASS ART ROLE PASS ",NAMES[role]," fx=",f.hero_fx.size()," shots=",f.shots.size()/3.)
	# Same renderer/hero/background/radius and lifetime; eight palettes and
	# actual vector contours measured with grayscale luminance foreground masks.
	var empty=base(0,false)
	await new_arena()
	arena.set_frame(wire(empty),1)
	var bg:=await take("")
	if bg==null:die("neutral image");return
	var masks:Array[PackedByteArray]=[]
	var roi:=Rect2i(695,110,205,205)
	for role in range(8):
		var sample=base(0,false)
		Powers.fx(sample,role,"burst",Vector2(sample.players[1].p)+Vector2(175,-90),Vector2(72,0),.33)
		sample.hero_fx[0].life=.165
		await new_arena();arena.set_frame(wire(sample),1)
		var im:=await take("burst_"+NAMES[role])
		if im==null:die("burst "+str(role));return
		var m:=diff_mask(im,bg,roi)
		if count(m)<48:die("insufficient contrast pixels "+str(role));return
		masks.append(m)
		print("R7 CLASS BURST MASK ",NAMES[role]," ",count(m))
	var max_iou:=0.
	var pair:=""
	for i in range(8):
		for j in range(i+1,8):
			var value:=overlap(masks[i],masks[j])
			if value>max_iou:
				max_iou=value;pair=NAMES[i]+"/"+NAMES[j]
	print("R7 CLASS GRAY MASK MAX IOU ",max_iou," ",pair)
	if max_iou>.88:die("burst shapes nearly identical in grayscale");return
	view.queue_free();await process_frame
	quit(0)
