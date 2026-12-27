extends SceneTree
# Real ENet peers through the actual retail game node and UI buttons.
var g
var side:="host"
var out:=""
var failures:=0
func _initialize()->void:call_deferred("test")
func mark(name:String)->void:
	var f:=FileAccess.open(out.path_join(side+"-"+name+".ok"),FileAccess.WRITE)
	if f:f.store_string("ok")
func exists(who:String,name:String)->bool:return FileAccess.file_exists(out.path_join(who+"-"+name+".ok"))
func wait_for(pred:Callable,tag:String,seconds:float=12.)->bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000.)
	while Time.get_ticks_msec()<deadline:
		if pred.call():return true
		await process_frame
	printerr(side+" TIMEOUT "+tag);failures+=1;return false
func check(ok:bool,tag:String)->void:
	if not ok:failures+=1;printerr(side+" FAIL "+tag)
	else:print(side+" PASS "+tag)
func phase(which:String)->bool:return g.gate.get_status().phase==which
func press(name:String)->void:
	var b:Button=g.ui.base.find_child(name,true,false)
	if b!=null and not b.disabled:b.pressed.emit()
	else:check(false,"missing enabled button "+name)
func alt(value:bool)->void:
	var e:=InputEventKey.new();e.keycode=KEY_ALT;e.physical_keycode=KEY_ALT;e.pressed=value;e.alt_pressed=value;g._input(e)
func my_pending()->bool:
	var p:Dictionary=g.current.get("players",{}).get(g.myid,{})
	return not p.is_empty() and (int(p.pending)>0 or not p.evolve.is_empty())
func choose_all()->void:
	var deadline:=Time.get_ticks_msec()+8000
	while my_pending() and Time.get_ticks_msec()<deadline:
		var old:=str(g.current.players[g.myid].get("offer_seq",-1))+":"+str(g.current.players[g.myid].get("form_mask",0))+":"+str(g.current.players[g.myid].get("pending",0))
		var index:=2 if not g.current.players[g.myid].evolve.is_empty() else 0
		g.ui.slots[index].pressed.emit()
		await wait_for(func():return not my_pending() or old!=str(g.current.players[g.myid].get("offer_seq",-1))+":"+str(g.current.players[g.myid].get("form_mask",0))+":"+str(g.current.players[g.myid].get("pending",0)),"choice confirmation")
	check(not my_pending(),"all own choices confirmed")
func finish()->void:
	print(side+" RESULT ",failures)
	g.leave("",false);quit(1 if failures>0 else 0)
func test()->void:
	var args:=OS.get_cmdline_user_args()
	side=args[0];out=args[1]
	var host:=side=="host"
	g=load("res://main.tscn").instantiate();root.add_child(g)
	g.qa_role=side+"-live";g.qa_dir=out;g.set_process(false);g.game_port=int(args[2])
	if host:g.start_host(2,false)
	else:g.start_join("127.0.0.1",2)
	if not await wait_for(func():return g.state=="lobby" and g.lobby_view.size()==2,"shared room"):finish();return
	if not host:
		check(int(g.lobby_view[g.myid].role)==-1 and g.ui.base.find_child("LobbyHero2",true,false).disabled,"duplicate disabled in guest real UI")
		press("LobbyHero6")
		if not await wait_for(func():return int(g.lobby_view[g.myid].role)==6,"guest selection confirmed"):finish();return
		mark("selected")
	else:
		if not await wait_for(func():return exists("guest","selected"),"guest selection"):finish();return
		check(g.ui.base.find_child("LobbyHero6",true,false).disabled,"guest reservation visible on host")
		check(g.state=="lobby","no automatic start")
	press("LobbyReady")
	if not await wait_for(func():return g.state=="run","both ready"):finish();return
	check(g.current.players[1].role==2,"host is Mara")
	var guest_role:=-1
	for id in g.current.players:
		if int(id)!=1:guest_role=int(g.current.players[id].role)
	check(guest_role==6,"guest is Luma, no duplicate")
	mark("run")
	if host:
		g.sim.first_wave=false;g.sim.spawn_cd=999.;g.sim.pack_cd=999.;g.sim.elite_cd=999.
		await wait_for(func():return exists("guest","run"),"guest running")
		while g.sim.lv<5:g.sim.gain(g.sim.threshold())
		g._publish_frame(true,0.,true)
	if not await wait_for(func():return phase("upgrade") and my_pending() and g.ui.cards.visible,"both receive paused choices"):finish();return
	var stamp:float=g.current.t
	await create_timer(.30).timeout
	check(is_equal_approx(stamp,float(g.current.t)),"level choice freezes authoritative time")
	alt(true);check(g.ui.inspector.held and g.ui.ability_rail.opened,"Alt and ability rail work in upgrade pause");alt(false)
	if host:
		await choose_all()
		g.gate.set_focus_blocked(true)
		check(phase("upgrade") and not g.ui.veil.visible and g.ui.wait_panel.visible,"host waiting in upgrade UI despite focus loss")
		mark("host_chosen")
		await wait_for(func():return exists("guest","guest_chosen"),"guest choices")
		check(phase("upgrade") and not g.ui.veil.visible and is_equal_approx(stamp,float(g.sim.t)),"no ordinary pause or clock advance after both chose while blurred")
		g.gate.set_focus_blocked(false)
	else:
		await wait_for(func():return exists("host","host_chosen"),"host waiting")
		check(phase("upgrade") and not g.ui.veil.visible,"friend blur during choice stays in upgrade")
		await choose_all();mark("guest_chosen")
	if not await wait_for(func():return phase("live"),"choices and focus resolved"):finish();return
	check(int(g.current.players[g.myid].form_mask)==4,"one authoritative form")
	mark("resumed")
	if not host:
		await wait_for(func():return exists("host","resumed"),"host resumed")
		g.ui.toggle_inventory()
	if not await wait_for(func():return phase("inventory"),"TAB shared pause"):finish();return
	stamp=float(g.current.t);await create_timer(.35).timeout
	check(is_equal_approx(stamp,float(g.current.t)),"TAB freezes both peers")
	if not host:
		check(g.ui.inventory_open(),"real inventory opened")
		await wait_for(func():return exists("host","tab_checked"),"host confirmed TAB freeze")
		g.ui.toggle_inventory()
	else:
		check(g.ui.inventory_wait.visible,"friend inventory status")
		mark("tab_checked")
	await wait_for(func():return phase("live"),"TAB close resumes")
	mark("tab_done")
	if host:
		await wait_for(func():return exists("guest","tab_done"),"guest tab closed")
		g.gate.set_focus_blocked(true)
	if not await wait_for(func():return phase("paused"),"ordinary focus pause"):finish();return
	check(g.ui.veil.visible,"ordinary pause screen outside upgrades")
	alt(true);check(g.ui.inspector.held and g.ui.ability_rail.opened,"Alt works over ordinary pause");alt(false)
	mark("ordinary")
	if host:
		await wait_for(func():return exists("guest","ordinary"),"guest ordinary pause")
		g.gate.set_focus_blocked(false)
	await wait_for(func():return phase("countdown"),"normal countdown")
	await wait_for(func():return phase("live"),"normal resume",8.)
	mark("done")
	await wait_for(func():return exists("guest" if host else "host","done"),"both test complete")
	finish()
