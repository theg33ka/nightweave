extends SceneTree
var game
func _initialize():
	call_deferred("test")
func test():
	var args:=OS.get_cmdline_user_args()
	var host:=args[0]=="host"
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="live_fx_"+args[0]
	game.qa_dir=args[1]
	game.set_process(false)
	game.game_port=int(args[2])
	if host:game.start_host(6,false)
	else:game.start_join("127.0.0.1",0)
	print("LAN START ",args[0]," state=",game.state)
	var limit:=Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<limit and game.state!="run":
		await process_frame
	if game.state!="run":
		push_error("LAN start timeout: "+game.state)
		quit(2)
		return
	print("LAN CONNECTED ",args[0])
	var seen:=false
	var started:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-started<3500:
		for id in game.current.get("players",{}):
			var data:Dictionary=game.current.players[id]
			for wave in data.get("attached_fx",{}).get("radio",[]):
				if int(wave.anchor)==int(id):seen=true
		await process_frame
	if not seen:
		push_error("No anchored wave received")
		quit(3)
		return
	print("LAN PASS ",args[0]," both players, attached wave")
	game.leave("",false)
	quit()
