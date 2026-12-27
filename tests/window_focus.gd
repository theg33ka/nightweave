extends SceneTree
# OS-level integration driven by run_window_pair.ps1, not a synthetic focus signal.
var game
var role:=""
var folder:=""
var port:=27951
var st:=0
var mark:=0
var tick:=0
var start:=0
var stamp:=0
func _initialize()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--osrole="):role=a.get_slice("=",1)
		if a.begins_with("--report="):folder=a.trim_prefix("--report=")
		if a.begins_with("--port="):port=a.trim_prefix("--port=").to_int()
	if role not in ["host","client"] or folder.is_empty():quit(2);return
	call_deferred("setup")
func note(code:String,value:Variant=true)->void:
	var f=FileAccess.open(folder.path_join(role+"-"+code),FileAccess.WRITE)
	f.store_string(str(value));f.close();print("OSWINDOW ",role," ",code," ",value)
func setup()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene);game=scene
	game.qa_role="oscheck";game.qa_dir=folder;game.game_port=port;game.set_process(false)
	start=Time.get_ticks_msec()
	if role=="host":game.start_host(0,false)
	else:
		root.mode=Window.MODE_WINDOWED;root.size=Vector2i(640,360)
		root.focus_exited.connect(func():print("EXIT_EVENT ",Time.get_ticks_msec()))
		root.focus_entered.connect(func():print("ENTER_EVENT ",Time.get_ticks_msec()))
		note("hwnd",DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))
		game.start_join("127.0.0.1",1)
func _process(_dt:float)->bool:
	if game==null:return false
	var now:=Time.get_ticks_msec()
	if now-start>38000:push_error("OS timeout "+role+" at "+str(st)+" "+str(game.gate.get_status()));quit(3);return false
	if game.state!="run":return false
	var gate=game.gate.get_status()
	if now>stamp:
		stamp=now+500;print("OS diag ",role," ",st," t=",game.current.get("t",0.)," focus=",root.has_focus()," mode=",root.mode," phase=",gate.phase," reasons=",gate.blockers)
	if st==0 and gate.phase=="live" and game.current.get("t",0.)>=.75 and (role=="host" or root.has_focus()):
		st=1;note("ready")
	elif st==1 and gate.phase=="paused" and (role=="host" or gate.focus_blocked):
		st=2;mark=now;tick=game.sim.net_tick if role=="host" else int(game.current.tick);note("paused",tick)
	elif st==2 and role=="host" and now-mark>700:
		if tick!=game.sim.net_tick:push_error("Authoritative simulation advanced");quit(4);return false
		note("frozen",tick);st=3
	elif (st==3 or (role=="client" and st in [1,2])) and gate.phase=="countdown":
		st=4;mark=now;note("countdown",gate.seconds)
	elif st==4 and gate.phase=="live":
		if now-mark<4720:push_error("Early resume");quit(5);return false
		st=5;note("pass",now-mark)
	if st==5 and FileAccess.file_exists(folder.path_join("finish")):quit()
	return false
