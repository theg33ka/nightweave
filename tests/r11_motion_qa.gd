extends SceneTree
const Motion=preload("res://assets/heroes/hero_motion.gd")
const S=preload("res://src/simulation.gd")
const Art=preload("res://art/arena_art.gd")
var fail:=0
func check(ok:bool,what:String)->void:
	if not ok:fail+=1;printerr("FAIL "+what)
func _initialize()->void:call_deferred("test")
func test()->void:
	var turn:Dictionary={}
	check(Motion.turn_step(turn,2,0.)==2,"initial east")
	check(Motion.turn_step(turn,0,.01)==1,"90° crosses NE")
	check(Motion.turn_step(turn,0,.035)==1,"diagonal held for display")
	check(Motion.turn_step(turn,0,.061)==0,"reaches north")
	turn.clear()
	Motion.turn_step(turn,0,0.)
	var frames:Array=[]
	for i in 4:frames.append(Motion.turn_step(turn,4,.01+.051*i))
	check(frames==[1,2,3,4],"180° four separate sectors")
	var last:=4
	for i in 100:
		var q:=Motion.turn_step(turn,(i*7)%8,.3+.017*i)
		check(mini(posmod(q-last,8),posmod(last-q,8))<=1,"no jump "+str(i));last=q
	for d in 8:
		var region:=Motion.movement_region({"render_sector":d,"run_distance":56.},0.)
		var expected:int=[0,0,3,1,1,2,2,3][d]
		check(region==Vector2i(2,expected),"frame mapping "+str(d))
	for role in 8:
		var path:="res://assets/heroes/h%02d/run_diag.png"%(role+1)
		if not ResourceLoader.exists(path):
			if role in [0,1,6,7]:check(false,"missing atlas "+str(role))
			continue
		var tex:=load(path) as Texture2D;check(tex.get_size()==Vector2(384,384),"atlas size")
		var im:=tex.get_image()
		for row in 4:
			for col in 4:
				var crop:=im.get_region(Rect2i(col*96,row*96,96,96));check(crop.get_used_rect().has_area(),"frame "+str([role,row,col]))
	var art:=Art.new();root.add_child(art)
	var sim:=S.new();sim.add_player(1,1,0);sim.players[1].moving=true;sim.players[1].action_age=999.;sim.players[1].move_dir=Vector2.RIGHT
	art.set_frame(sim.frame(),1);await process_frame
	if DisplayServer.get_name()!="headless":
		var out:=OS.get_cmdline_user_args()[0]
		for d in [1,3,5,7]:
			sim.players[1].move_dir=Motion.sector_vector(d)
			for i in 8:
				sim.t+=.06;art.set_frame(sim.frame(),1);art.queue_redraw();await process_frame
			await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(out.path_join("run-direction-%d.png"%d))
	print("R11 MOTION FAIL=",fail);quit(1 if fail else 0)
