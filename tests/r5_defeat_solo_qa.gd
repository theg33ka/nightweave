extends SceneTree
func _initialize()->void:
	call_deferred("test")
func check(ok:bool,msg:String)->bool:
	if not ok:push_error("R5 SOLO DEFEAT: "+msg);quit(2)
	return ok
func test()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():quit(3);return
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="r5defeat";game.qa_dir=args[0]
	game.set_process(false);game.set_physics_process(false)
	game.start_solo(0,false)
	game.sim.t=50.;game.save_game()
	game.sim.t=62.;game.save_game()
	if not check(not game.read_save().is_empty() and FileAccess.file_exists(game.save_path()+".prev"),"precondition checkpoint and backup"):return
	var p=game.sim.players[1]
	game.sim.hit_player(p,p.maxhp+1.,Vector2(12,0),.7)
	game._publish_frame(false,0.)
	if not check(game.sim.defeated and game.state=="defeated" and game.current.defeated and is_instance_valid(game.ui.defeat_panel) and game.ui.defeat_panel.visible,"authoritative death and visual overlay"):return
	var t:float=game.sim.t
	game.sim.step(3.)
	if not check(game.sim.t==t,"terminal simulation frozen"):return
	var f:=FileAccess.open(game.save_path(),FileAccess.READ)
	if not check(f!=null,"marker exists"):return
	var marker=f.get_var(false);f=null
	if not check(marker.get("defeated",false) and marker.get("version")==2 and game.read_save().is_empty(),"tombstone overrides previous checkpoint"):return
	var old:=FileAccess.open(game.save_path()+".prev",FileAccess.READ)
	if not check(old!=null and bool(old.get_var(false).get("defeated",false)),"fallback retired as terminal too"):return
	old=null
	# The old data must be retained for diagnosis, not discarded.
	var archived:=false
	for name in DirAccess.get_files_at(game.qa_dir):
		if name.begins_with("save-r5defeat.watch.retired-"):archived=true
	if not check(archived,"previous save archived outside resume path"):return
	game.save_game()
	if not check(game.read_save().is_empty(),"post-defeat autosave refused"):return
	var button:Button=null
	for b in game.ui.defeat_panel.find_children("*","Button",true,false):
		if String(b.text).contains("НОВЫЙ ЗАБЕГ"):button=b;break
	if not check(button!=null,"return button"):return
	button.pressed.emit()
	if not check(game.state=="menu" and game.read_save().is_empty(),"cannot resume defeated run"):return
	game.start_solo(3,false)
	if not check(not game.sim.defeated and game.sim.t==0.,"new run starts fresh"):return
	game.sim.t=42.;game.save_game();game.leave("",false)
	game.start_solo(6,false)
	var q=game.sim.players[1]
	game.sim.hit_player(q,q.maxhp+1.,Vector2(12,0),.7)
	game._publish_frame(false,0.)
	var retained:Dictionary=game.read_save()
	if not check(game.state=="defeated" and not retained.is_empty() and absf(float(retained.t)-42.)<.001,"separate prior save retained if new run never saved"):return
	print("R5 SOLO DEFEAT PASS: real death, frozen clock, styled end panel, tombstone/prev, autosave refusal, menu/new-run, prior independent checkpoint preserved")
	game.sfx.halt();await create_timer(.2).timeout
	game.queue_free();await process_frame;quit()