extends SceneTree
const Discovery=preload("res://net/lan_discovery.gd")
func _initialize():
	call_deferred("test")
func test():
	var token:="1234567890abcdef"
	if Discovery.parse(Discovery.query(2,token),2).get("type")!="query":quit(1);return
	var offer:=Discovery.parse(Discovery.offer(2,token,27841,6),2,token)
	if offer.get("role",-1)!=6 or offer.get("port",0)!=27841:quit(2);return
	for bad in [Discovery.offer(1,token,27841,6),Discovery.offer(2,token,27841,9),Discovery.offer(2,token,0,6),Discovery.offer(2,"0000000000000000",27841,6),"broken".to_utf8_buffer()]:
		if not Discovery.parse(bad,2,token).is_empty():quit(3);return
	var lan:=Discovery.new()
	lan._start("search",2,27841)
	var radmin:=false
	for entry in lan._sockets:
		if "26.255.255.255" in entry.targets:radmin=true
	print("DISCOVERY interfaces=",lan._sockets.size()," Radmin directed broadcast=",radmin)
	lan.close()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="lan_menu_qa"
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.set_lan_rooms([{"ip":"26.0.0.2","role":6,"port":27841},{"ip":"192.168.0.2","role":2,"port":27841}])
	game.ui._lan_selected(1)
	if game.ui.ip.text!="26.0.0.2" or game.ui.lan_port!=27841:
		quit(4);return
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("lan-menu-demo.png"))
	game.ui.set_lan_rooms([])
	if not game.ui.lan_select.disabled:quit(5);return
	print("LAN PASS parser/version/nonce/limits, selectable room, expiry UI, manual address")
	game.queue_free()
	await process_frame
	quit()
