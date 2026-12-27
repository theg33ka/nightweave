extends SceneTree
const S=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
const UI=preload("res://src/interface.gd")
var fail:=0
func check(ok:bool,what:String)->void:
	if not ok:fail+=1;printerr("FAIL "+what)
func _initialize()->void:call_deferred("test")
func test()->void:
	var ui=UI.new();root.add_child(ui);await process_frame
	var n:=0
	for role in 8:
		for arm in 3:
			var s=S.new();s.add_player(1,role,0,arm);s.lv=7
			var p:Dictionary=s.players[1]
			var text:=U.signature_description(p,7)
			check(text.length()>75 and text.contains("интервал применения"),"signature "+str(role))
			for card in U.available_cards(role):
				if card==26:continue
				var view:=U.presentation(card,role,0,0,p,7)
				check(not String(view.effect).is_empty() and not String(view.delta).is_empty(),"effect "+str(card))
				n+=1
	var s=S.new();s.add_player(1,5,0,1);s.lv=7
	var p:Dictionary=s.players[1]
	var m:=U.presentation(25,5,0,0,p,7)
	check(m.effect.contains("3,60") and m.effect.contains("0,75") and m.effect.contains("радиусе"),"explosive trail timing")
	var d:=U.mechanic(37,5,1,p,7)
	check(d.contains("240") and d.contains("220") and d.contains("приманку"),"fox bait details")
	ui.enter();p.pending=1;p.cards=[25,17,U.RADIUS_CARD,13];p.card_rarity=[0,1,1,2]
	ui.render(s.frame(),1,true,"Соло")
	await process_frame
	await process_frame
	for i in 4:
		check(ui.card_desc[i].get_visible_line_count()>=ui.card_desc[i].get_line_count(),"visible complete card "+str(i))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var out:=OS.get_cmdline_user_args()[0]
		root.get_texture().get_image().save_png(out.path_join("04-saya-description.png"))
	print("R9 DESCRIPTIONS ",n," checks; failed=",fail)
	quit(1 if fail else 0)
