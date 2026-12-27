extends SceneTree
# Test-only peer exercising the real game RPC path behind a delayed localhost UDP relay.
func _initialize()->void:call_deferred("test")
func key(pressed:bool)->void:
	var e:=InputEventKey.new();e.keycode=KEY_D;e.physical_keycode=KEY_D;e.pressed=pressed
	Input.parse_input_event(e)
func test()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<4:quit(2);return
	var role:=String(args[0]);var out:=String(args[2])
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	g.qa_role="latency_fixture";g.qa_dir=out;g.game_port=int(args[1]);g.sfx.audit_dry_run=true
	g.sfx.muted=false
	if role=="host":g.start_host(0,false)
	else:g.start_join("127.0.0.1",7)
	var deadline:=Time.get_ticks_msec()+15000
	var ready:=false;var nudged:=false
	while Time.get_ticks_msec()<deadline and g.state!="run":
		if g.state=="lobby" and g.lobby_view.size()==2:
			if role=="host":
				if not ready:g._action("lobby_ready",true);ready=true
				if not nudged and g._waiting_for_peer(1):g._send_waiting_nudge();nudged=true
			elif not ready and int(g.sfx.heard.get("partner_nudge",0))>0:
				print("NUDGE received over actual relay")
				g._action("lobby_ready",true);ready=true
		await process_frame
	if g.state!="run":printerr("FAIL lobby/nudge rendezvous");quit(3);return
	if role=="host":
		g.sim.first_wave=false;g.sim.spawn_cd=999.;g.sim.pack_cd=999.;g.sim.elite_cd=999.
	while g.gate.blocks_simulation() and Time.get_ticks_msec()<deadline:await process_frame
	if g.gate.blocks_simulation():printerr("FAIL live gate");quit(4);return
	if role=="host":
		while not FileAccess.file_exists(out.path_join("client-result.json")) and Time.get_ticks_msec()<deadline:await process_frame
		if not FileAccess.file_exists(out.path_join("client-result.json")):printerr("FAIL no client report");quit(5);return
		print("HOST real delayed RPC integration completed")
		quit(0);return
	var origin:Vector2=g.current.players[g.myid].p
	var start:=Time.get_ticks_msec()
	var first_pred:=-1;var first_auth:=-1
	key(true)
	while Time.get_ticks_msec()-start<650:
		var elapsed:=Time.get_ticks_msec()-start
		if first_pred<0 and g.art._pred_active and Vector2(g.art._pred_position).distance_to(origin)>1.:first_pred=elapsed
		if first_auth<0 and Vector2(g.current.players[g.myid].p).distance_to(origin)>1.:first_auth=elapsed
		await process_frame
	key(false)
	await create_timer(.8).timeout
	var correction:=Vector2(g.art._pred_position).distance_to(Vector2(g.current.players[g.myid].p))
	var result:={"predicted_ms":first_pred,"snapshot_ms":first_auth,"settled_error_px":correction,"nudge":ready}
	print("REAL 180ms LOOPBACK ",JSON.stringify(result))
	var ok:=first_pred>=0 and first_auth>=0 and first_auth-first_pred>=90 and first_pred<=100 and correction<18.
	result["pass"]=ok
	var file:=FileAccess.open(out.path_join("client-result.json"),FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(result));file.close()
	await create_timer(.15).timeout
	quit(0 if ok else 6)
