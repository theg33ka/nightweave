extends SceneTree
const UI=preload("res://src/interface.gd")
const S=preload("res://src/simulation.gd")
const Motion=preload("res://assets/heroes/hero_motion.gd")
const Art=preload("res://art/arena_art.gd")
var failures:=0
var out:String
func _initialize()->void:call_deferred("test")
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;printerr("FAIL "+msg)
func snap(n:String)->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		check(im.save_png(out.path_join(n+".png"))==OK,n)
func test()->void:
	out=OS.get_cmdline_user_args()[0]
	var art=Art.new();root.add_child(art)
	var ui=UI.new();root.add_child(ui);await process_frame
	ui.enter()
	var sim=S.new();sim.add_player(1,1,0);sim.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,false)
	sim.first_wave=false;sim.spawn_cd=999.;sim.pack_cd=999.;sim.elite_cd=999.
	for i in 5:sim.spawn(Vector2.ZERO,0)
	art.set_frame(sim.frame(),1);ui.render(sim.frame(),1,true,"Соло")
	await snap("01-hud")
	check(ui.ability_rail.slots.size()==3,"three skill slots")
	var coords:Array=[]
	for slot in ui.ability_rail.slots.values():
		coords.append(slot.get_global_rect().position)
		check(slot.icon_texture!=null,"icon assigned")
	check(is_equal_approx(coords[0].x,coords[1].x) and coords[0].y<coords[1].y and coords[1].y<coords[2].y,"vertical compact rail")
	sim.gain(sim.threshold());ui.render(sim.frame(),1,true,"Соло")
	await snap("02-four-cards")
	check(ui.slots.size()==4 and ui.own_offer_visible,"four card choices")
	for i in 4:
		check(ui.slots[i].visible and ui.slots[i].size.y>=360. and not ui.card_desc[i].text.is_empty(),"full card "+str(i))
		check(ui.card_desc[i].get_visible_line_count()>=ui.card_desc[i].get_line_count(),"full description visible "+str(i))
	sim.choose(1,sim.players[1].cards[0]);ui.render(sim.frame(),1,true,"Соло")
	ui.set_inspect(true)
	await process_frame
	await process_frame
	# A viewport-local mouse motion enables tooltip without moving desktop cursor.
	var pos:Vector2=ui.ability_rail.slots[-1].get_global_rect().get_center()
	ui.ability_rail.set_process(false);ui.ability_rail.update_hover(pos)
	await snap("03-alt-tooltip")
	check(ui.ability_rail.opened and not ui.inventory_open() and ui.ability_rail.popup!=null and ui.ability_rail.popup.visible,"alt tooltip visible without inventory pause")
	ui.set_inspect(false)
	for role in 8:
		var texture:=load("res://assets/heroes/h%02d/attack8.png"%(role+1)) as Texture2D
		check(texture.get_size()==Vector2(384,768),"atlas dimensions "+str(role))
		var im:=texture.get_image()
		for row in 8:
			var used:=im.get_region(Rect2i(0,row*96,96,96)).get_used_rect()
			check(used.has_area(),"direction "+str(row))
			check(Motion.attack_row(Vector2.from_angle(-PI*.5+PI*.25*row))==row,"row "+str(row))
		# Actual render per hero, including NW and SW (8 directions).
		var p:Dictionary=sim.players[1];p.role=role;p.action_age=.14;p.moving=true
		for row in 8:
			p.cast_dir=Vector2.from_angle(-PI*.5+PI*.25*row);p.f=p.cast_dir
			sim.t+=.06;art.set_frame(sim.frame(),1);art.queue_redraw()
			if row in [5,7]:await snap("hero-%d-dir-%d"%[role,row])
	print("R9 VISUAL FAIL=",failures)
	quit(1 if failures else 0)
