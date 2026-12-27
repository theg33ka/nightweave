extends SceneTree
# Default: in-memory checkpoint and late-round snapshots. ENet modes write synthetic saves/markers only to QA directories.
const Sim = preload("res://src/simulation.gd")
const Wire = preload("res://src/wire.gd")

class V4Client extends "res://src/game.gd":
	# All normal RPC handlers and UI are inherited. Change only the wire version a legacy client announces.
	func _connected() -> void:
		if mode=="client":
			myid=multiplayer.get_unique_id()
			hello.rpc_id(1,4,local_role,ui.armory)

class LossyPeer extends "res://src/game.gd":
	var suppress:=false
	var ignored:=0
	@rpc("authority","call_remote","unreliable_ordered",2)
	func snapshot(buf:PackedByteArray)->void:
		if suppress:
			ignored+=1
		else:
			super.snapshot(buf)

func _initialize() -> void:
	var options:=OS.get_cmdline_user_args()
	for arg in options:
		if arg.begins_with("--probe-v4-to="):
			call_deferred("run_legacy_peer",int(arg.trim_prefix("--probe-v4-to=")))
			return
		if arg=="--lossy-host" or arg=="--lossy-client":
			if options.size()!=3:
				fail("Usage: -- --lossy-host|--lossy-client PORT SHARED_TEST_DIR");return
			call_deferred("run_lossy",arg=="--lossy-host",int(options[1]),options[2])
			return
	call_deferred("run")

func fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func mark(folder:String,key:String)->void:
	var f:=FileAccess.open(folder.path_join(key),FileAccess.WRITE)
	if f: f.store_string("ok");f.close()

func until(probe:Callable,ms:int=10000)->bool:
	var end:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<end:
		if probe.call():return true
		await create_timer(.025).timeout
	return false

func menu_button(g:Node)->Button:
	if not is_instance_valid(g.ui.defeat_panel) or not g.ui.defeat_panel.is_visible_in_tree():return null
	for b in g.ui.defeat_panel.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and "НОВЫЙ ЗАБЕГ" in String(b.text):return b
	return null

func run_lossy(is_host:bool,port:int,folder:String)->void:
	if not DirAccess.dir_exists_absolute(folder) or not folder.is_absolute_path():
		fail("Pass an existing isolated, shared test directory");return
	var g:=LossyPeer.new()
	g.name="Nightweave"
	root.add_child(g)
	g.qa_role="lossy-host" if is_host else "lossy-client"
	g.qa_dir=folder;g.game_port=port
	if is_host:
		g.start_host(0,false)
		if not await until(func():return g.state=="run" and g.current.players.size()==2):
			fail("First host lobby not joined");return
		# A real normal save and its duplicate fallback must exist BEFORE a wipe.
		g.save_game();g.save_game()
		if g.read_save().is_empty() or not FileAccess.file_exists(g.save_path()+".prev"):
			fail("Test did not establish the old recoverable save + previous backup");return
		if not await until(func():return FileAccess.file_exists(folder.path_join("dropping-snapshots"))):
			fail("Client didn't acknowledge lossy channel");return
		for p in g.sim.players.values():g.sim.hit_player(p,p.maxhp+200.,p.p,.2)
		if not g.sim.defeated:
			fail("Authoritative lethal damage did not end run");return
	else:
		g.start_join("127.0.0.1",7)
		if not await until(func():return g.state=="run" and int(g.current.get("tick",-1))>=2):
			fail("Initial playable client snapshot missing");return
		g.suppress=true
		if not await until(func():return g.ignored>=2):
			fail("Did not prove actual loss of unreliable messages");return
		mark(folder,"dropping-snapshots")
	if not await until(func():return g.state=="defeated" and bool(g.current.get("defeated",false)) and menu_button(g)!=null):
		fail("No terminal UI and final summary with suppressed unreliable traffic; state="+g.state);return
	var label="host" if is_host else "client"
	var score:=str([int(g.current.tick),int(g.current.kills),int(g.current.lv),float(g.current.t)])
	var score_file:=FileAccess.open(folder.path_join(label+"-summary"),FileAccess.WRITE)
	score_file.store_string(score);score_file.close()
	print("R5 LOSSY ",label," terminal_screen=OK ignored_snapshots=",g.ignored)
	mark(folder,label+"-saw-terminal")
	if not await until(func():return FileAccess.file_exists(folder.path_join("host-saw-terminal")) and FileAccess.file_exists(folder.path_join("client-saw-terminal"))):
		fail("Partner did not reach terminal screen");return
	if FileAccess.get_file_as_string(folder.path_join("host-summary"))!=FileAccess.get_file_as_string(folder.path_join("client-summary")):
		fail("Final score/tick differed between peers");return
	if is_host:
		if not await until(func():return FileAccess.file_exists(folder.path_join("client-in-menu"))):
			fail("Client could not leave the result screen");return
		# Simulate ordinary post-loss save paths during peer disconnect; neither entry can resurrect.
		g.save_game()
		if not g.read_save().is_empty():
			fail("Lost run revived from previous checkpoint after peer departure");return
		if g.state!="menu":
			var b:=menu_button(g)
			if not b:fail("Host lost terminal navigation after guest departure");return
			b.pressed.emit()
		if g.state!="menu" or not g.read_save().is_empty():
			fail("Host returned to old save instead of fresh menu");return
		g.start_host(0,false)
		mark(folder,"fresh-lobby")
	else:
		menu_button(g).pressed.emit()
		if not await until(func():return g.state=="menu"):
			fail("Guest 'menu' button didn't leave terminal screen");return
		mark(folder,"client-in-menu")
		if not await until(func():return FileAccess.file_exists(folder.path_join("fresh-lobby"))):
			fail("Host did not create a fresh room");return
		g.suppress=false
		g.start_join("127.0.0.1",7)
	if not await until(func():return g.state=="run" and g.current.get("players",{}).size()==2 and not bool(g.current.get("defeated",false)) and float(g.current.get("t",99))<5.):
		fail("Fresh run did not restart from zero for both peers");return
	mark(folder,label+"-fresh")
	if not await until(func():return FileAccess.file_exists(folder.path_join("host-fresh")) and FileAccess.file_exists(folder.path_join("client-fresh"))):
		fail("Partner did not confirm fresh run");return
	print("R5 LOSSY PASS ",label," normal_v5_handshake lost_unreliable terminal_ui fresh_coop no_resurrection")
	quit(0)

func run_legacy_peer(port:int) -> void:
	var g := V4Client.new()
	g.name = "Nightweave"
	root.add_child(g)
	g.qa_role = "version_probe"
	g.qa_dir = OS.get_temp_dir()
	g.game_port=port
	g.start_join("127.0.0.1",0)
	if g.mode!="client":
		fail("Handshake setup failed");return
	var deadline:=Time.get_ticks_msec()+8000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if g.state=="run":
			fail("A v4 client was admitted to a v5 room");return
		if g.state=="menu":
			for label in g.ui.base.find_children("*","Label",true,false):
				if "Разные версии Nightweave" in str(label.text):
					print("R5 VERSION PASS old g4 hello rejected by host; distinct version mismatch message visible")
					quit(0);return
			fail("Client returned to menu WITHOUT version-mismatch notice");return
	fail("Version handshake timeout")

func check_frame(world: Dictionary, back: Dictionary, peer: int) -> bool:
	if back.is_empty() or back.get("tick",-1) != world.tick or back.get("cues",[]) != world.cues or back.get("defeated",false)!=world.get("defeated",false) or back.get("players",{}).size() != 2:
		return false
	for id in world.players:
		if back.players[id].hp != world.players[id].hp or back.players[id].weapon != world.players[id].weapon:
			return false
	# Match all visible IDs/types, not just number of observations. Peer positions differ.
	var center: Vector2 = Vector2(world.players[peer].p).round()
	var expected := {}
	for k in range(0,world.mobs.size(),3):
		var pos: Vector2 = world.mobs[k] - center
		if absf(pos.x)<=900. and absf(pos.y)<=630.:
			expected[int(world.mobs[k+1].x)] = [int(world.mobs[k+1].y),Vector2(world.mobs[k])]
	if back.mobs.size() != expected.size()*3:
		return false
	for k in range(0,back.mobs.size(),3):
		var id := int(back.mobs[k+1].x)
		if not expected.has(id) or expected[id][0] != int(back.mobs[k+1].y) or Vector2(back.mobs[k]).distance_to(expected[id][1]) > .1:
			return false
		expected.erase(id)
	return expected.is_empty()

func run() -> void:
	# Two v2 slots as written by the old retail build; tests slot/hero binding with NEW peer IDs.
	var legacy := {"version":2,"t":240.,"lv":8,"xp":2.5,"kills":301,"seed":472931,"elite_cd":6.,"elite_kills":2,"relics":2,
		"slots":[{"role":2,"weapon":2,"hp":58.,"maxhp":70.,"form":1,"form_mask":2,"autoup":true,"upgrade_version":1,"kit_version":1,"ranks":[1,1,1],"pos":Vector2(-30,20)},
			{"role":5,"weapon":1,"hp":62.,"maxhp":82.,"form":1,"form_mask":4,"autoup":true,"upgrade_version":1,"kit_version":1,"ranks":[2,0,1],"pos":Vector2(70,0)}]}
	var s := Sim.new()
	s.load_checkpoint(bytes_to_var(var_to_bytes(legacy)))
	s.add_player(1,0,0,0)
	s.add_player(9087,0,1,0)
	if s.t!=240. or s.earned<0 or s.lv!=8 or s.kills!=301 or s.players[1].role!=2 or s.players[9087].role!=5 or s.players[9087].ranks[0]<2 or int(s.players[9087].retired_ranks.get(2,0))!=1 or s.players[9087].form_mask!=4 or s.players[9087].weapon!=1:
		fail("Legacy v2 restore failed"); return
	var nframes:=0
	var maxpacket:=0
	var kinds:={}
	var last_tick:=-1
	var latest_live:Dictionary=legacy
	for j in 1800:
		# 4:00-6:00 wall-clock simulation, two play styles, tick-independent server/client framing.
		s.set_input(1,Vector2.ZERO,Vector2.RIGHT,true,false)
		s.set_input(9087,Vector2.from_angle(float(j)*.007),Vector2.LEFT,true,false)
		s.step(1./15.)
		if j%15!=0 and s.get("defeated")!=true:continue
		var f := s.frame()
		if f.tick<=last_tick:
			fail("Run returned same tick while not terminal");return
		last_tick=f.tick
		for value in s.mobs.values(): kinds[int(value.k)] = true
		for id:int in [1,9087]:
			var pkt := Wire.pack(f,id)
			maxpacket=maxi(maxpacket,pkt.size())
			if not check_frame(f,Wire.unpack(pkt),id):
				fail("Inconsistent client snapshot at %s peer %s"%[s.t,id]); return
			nframes+=1
		if f.get("defeated",false):break
		latest_live=s.checkpoint().duplicate(true)
	var saved := latest_live
	var restored := Sim.new()
	restored.load_checkpoint(bytes_to_var(var_to_bytes(saved)))
	restored.add_player(1,0,0); restored.add_player(440,0,1)
	if nframes<10 or not is_equal_approx(restored.t,saved.t) or restored.kills!=saved.kills or restored.players[440].ranks!=saved.slots[1].ranks or restored.players[440].form_mask!=saved.slots[1].form_mask:
		fail("New-format rejoin checkpoint failed"); return
	print("R7 SNAPSHOT PASS legacy_v2_migration=OK checkpoint_resume=OK frames=%d max_packet=%d kinds=%s"%( [nframes,maxpacket,kinds.keys()] ))
	quit(0)
