extends Node

const Sim=preload("res://src/simulation.gd")
const Motion=preload("res://src/motion_model.gd")
const Upgrades=preload("res://src/upgrades.gd")
const UI=preload("res://src/interface.gd")
const Gate=preload("res://net/pause_gate.gd")
const Wire=preload("res://src/wire.gd")
const Sound=preload("res://src/sfx.gd")
const Discovery=preload("res://net/lan_discovery.gd")
const ReleaseUpdates = preload("res://src/release_updates.gd")
var release_updates: Node
const PORT:=27841
const VER:=12
const Lobby=preload("res://src/coop_lobby.gd")
# Revised progression is still save schema v2, but R6 owns its own checkpoint.
const LEGACY_R5_SAVE:="user://midnight-heroes.watch"
const LEGACY_SAVE:="user://midnight-heroes-r6.watch"
const SAVE:="user://midnight-heroes-r8.watch"
const PREF:="user://nightweave.cfg"
var sim
var ui
var gate
var sfx
var art
var lan:=Discovery.new()
var mode:="menu"
var state:="menu"
var local_role:=0
var lobby_state:=Lobby.new()
var lobby_view:Dictionary={}
var lobby_note:=""
var myid:=1
var address:=""
var auto_aim:=true
var current:Dictionary={}
var view_serial:=0
var muted:=false
var audio_levels:Dictionary=Sound.DEFAULT_LEVELS.duplicate()
var audio_pref_delay:=0.
var settings_pause_owned:=false
var wide:=false
var ctr:=0
var save_clock:=0.0
var checkpoint_owned:=false
var connect_clock:=0.0
var resume_requested:=false
var used_save:=false
var last_input:={}
var last_input_ms:Dictionary={}
var prediction_pending:Array=[]
var prediction_state:Dictionary={}
var prediction_error:=Vector2.ZERO
var prediction_blink:=-1
var prediction_ack:=-1
var nudge_local_ms:=-10000
var nudge_peer_ms:Dictionary={}
var preserve_orientation:=Vector2.RIGHT
var last_packet_ms:=0
var qa_dir:=""
var qa_role:=""
var qa_s:=0.
var qa_epoch:=0
var qa_logs:={}
var qa_stage:=0
var qa_tip_time:=0.
var qa_k_sent:=false
var qa_form_sent:=false
var qa_runsave:Dictionary={}
var game_port:=PORT
var capture_at:=2.0
var qa_hero:=0
var qa_manual_preview:=false
var inspect_held:=false
var alt_event_down:=false
var last_selection_key:=""
var qa_choice_start:=-1.
var qa_choice_serial:=-1

func _ready()->void:
	get_tree().auto_accept_quit=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-capture-at="):capture_at=clampf(arg.trim_prefix("--qa-capture-at=").to_float(),1.,44.)
		if arg.begins_with("--qa-role="):qa_role=arg.trim_prefix("--qa-role=")
		if arg.begins_with("--qa-hero="):qa_hero=clampi(arg.trim_prefix("--qa-hero=").to_int(),0,7)
		if arg=="--qa-manual-preview":qa_manual_preview=true
		if arg.begins_with("--qa-dir="):qa_dir=arg.trim_prefix("--qa-dir=")
		if arg.begins_with("--qa-port="):game_port=clampi(arg.trim_prefix("--qa-port=").to_int(),1024,65535)
	var config:=ConfigFile.new()
	if qa_role.is_empty() and config.load(PREF)==OK:
		address=config.get_value("user","host","")
		muted=config.get_value("user","mute",false)
		audio_levels=Sound.levels_from_config(config)
		auto_aim=config.get_value("user","auto",true)
		wide=config.get_value("user","fullscreen",false)
	update_display()
	sfx=Sound.new();add_child(sfx);sfx.set_levels(audio_levels);sfx.muted=muted
	art=load("res://art/arena_art.gd").new();art.name="Field";add_child(art);art.hide()
	ui=UI.new();ui.name="Overlay";add_child(ui);ui.action.connect(_action);ui.sound_action.connect(_ui_sound);ui.set_audio_settings(muted,audio_levels,wide)
	gate=Gate.new();gate.name="PauseGate";add_child(gate);gate.status_changed.connect(_pause_changed)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(func():leave("Не удалось подключиться. Проверь IP, порт и что хост ждёт в комнате.",false))
	multiplayer.server_disconnected.connect(func():
		if state!="defeated":leave("Связь с хостом потеряна. Хост хранит контрольную точку.",false))
	multiplayer.peer_disconnected.connect(_peer_left)
	if qa_role.is_empty() and DisplayServer.get_name() != "headless" and OS.get_environment("NIGHTWEAVE_PACK_LAUNCHER")!="1":
		release_updates = ReleaseUpdates.new()
		add_child(release_updates)
	_show_menu("")
	if release_updates != null: release_updates.check()
	# QA invokes the exact public buttons instead of bypassing gameplay startup.
	if not qa_role.is_empty() and not qa_dir.is_empty():call_deferred("_qa_begin")
func pref()->void:
	if not qa_role.is_empty():return
	var cfg:=ConfigFile.new()
	cfg.set_value("user","fullscreen",wide);cfg.set_value("user","host",address);cfg.set_value("user","mute",muted);cfg.set_value("user","auto",auto_aim)
	Sound.levels_to_config(cfg,audio_levels);cfg.save(PREF);audio_pref_delay=0.
var quit_pending:=false
func _quit_game()->void:
	if quit_pending:return
	quit_pending=true
	set_process(false);set_physics_process(false)
	if is_instance_valid(sfx):sfx.release_audio()
	# AudioServer mixes asynchronously. Allow a short final mix window after
	# stopping streams, rather than freeing active WAV playbacks mid-block.
	await get_tree().create_timer(.12,true).timeout
	get_tree().quit()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		if audio_pref_delay>0.:pref()
		save_game()
		if is_instance_valid(sfx):sfx.halt()
		_quit_game()
func _show_menu(msg:String)->void:
	inspect_held=false;alt_event_down=false;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	state="menu";mode="menu";myid=1;sim=null;current={};checkpoint_owned=false;art.hide();settings_pause_owned=false
	ui.menu(not read_save().is_empty(),msg,address,muted,wide)
	if release_updates != null: release_updates.bind_screen(ui.sheet, Rect2(674,29,239,35))
func _action(cmd:String,v:Variant)->void:
	match cmd:
		"solo":start_solo(int(v),false)
		"host":start_host(int(v),false)
		"continue":
			var data=read_save()
			if data.is_empty():
				ui.notice("Не удалось прочитать сохранение.")
			elif data.get("mode")=="host":start_host(int(v),true)
			else:start_solo(int(v),true)
		"join":
			if v.size()>2 and int(v[2])>=1024:game_port=int(v[2])
			start_join(str(v[0]),int(v[1]))
		"lobby_pick":
			if mode=="host":_lobby_select(1,int(v[0]),int(v[1]))
			elif mode=="client" and state=="lobby":lobby_pick.rpc_id(1,int(v[0]),int(v[1]))
		"lobby_ready":
			if mode=="host":_lobby_ready(1,bool(v))
			elif mode=="client" and state=="lobby":lobby_ready.rpc_id(1,bool(v))
		"exit":leave("Контрольная точка сохранена у хоста." if state=="run" and mode!="client" else "",true)
		"defeat_menu":leave("Забег окончен.",false)
		"ready":gate.set_manual(false)
		"mute":
			muted=not muted;sfx.muted=muted;pref();ui.set_audio_settings(muted,audio_levels,wide)
		"wide":
			wide=not wide;update_display();pref();ui.set_audio_settings(muted,audio_levels,wide)
		"audio_level":
			if v is Array and v.size()==2 and str(v[0]) in Sound.LEVEL_KEYS:
				var key:=str(v[0]);var value:=clampf(float(v[1]),0.,1.)
				audio_levels[key]=value;sfx.set_level(key,value);audio_pref_delay=.35
		"audio_settings_opened":
			if state=="run":
				settings_pause_owned=not bool(gate.get_status().local_manual)
				gate.settings_modal=true
				if settings_pause_owned:gate.set_manual(true)
		"audio_settings_closed":
			if audio_pref_delay>0.:pref()
			gate.settings_modal=false
			if state=="run" and settings_pause_owned:gate.set_manual(false)
			settings_pause_owned=false
		"upgrade":choose_offer(int(v))
		"inventory_state":gate.set_inventory(bool(v))
		"quit":
			if audio_pref_delay>0.:pref()
			save_game()
			sfx.halt()
			_quit_game()
func _ui_sound(kind:String)->void:
	match kind:
		"hover":sfx.ui_hover()
		"select":sfx.ui_select()
		"open":sfx.ui_open()
		"close":sfx.ui_close()

func _selection_key()->String:
	if sim==null:return ""
	var pending:Array=[]
	for id in sim.players:
		var p:Dictionary=sim.players[id]
		if not bool(p.autoup) and (int(p.pending)>0 or not p.evolve.is_empty()):
			pending.append([p.slot,p.pending,p.offer_seq,p.form_mask,p.evolve])
	return str(pending) if not pending.is_empty() else ""

func _update_mouse_mode()->void:
	if DisplayServer.get_name()=="headless":return
	# Absolute pointer aiming remains absolute. Auto mode hides the pointer
	# without trapping it; Alt, inventory, offer and pause show it.
	var visible:bool=state!="run" or not auto_aim or gate.blocks_simulation() or inspect_held or ui.wants_pointer()
	var wanted:=Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode!=wanted:Input.mouse_mode=wanted

func update_display()->void:
	if DisplayServer.get_name()=="headless":return
	get_window().mode=Window.MODE_FULLSCREEN if wide else Window.MODE_WINDOWED
func save_path()->String:return SAVE if qa_role.is_empty() else qa_dir.path_join("save-"+qa_role+".watch")
func read_save()->Dictionary:
	if not qa_role.is_empty():return read_checkpoint_pair(save_path())
	return read_checkpoint_pair(save_path())

# Read-only migration: if no R6 checkpoint exists, continue a compatible R5
# checkpoint in R6. The first R6 save uses SAVE, leaving the legacy file intact.
# Once any R6 primary/backup exists (including terminal markers), never fall
# back to the old version and accidentally resurrect an abandoned run.
static func read_checkpoint_pair(primary:String,legacy:String="")->Dictionary:
	var source:=primary
	if not legacy.is_empty() and not FileAccess.file_exists(primary) and not FileAccess.file_exists(primary+".prev"):
		source=legacy
	for name in [source,source+".prev"]:
		if not FileAccess.file_exists(name):continue
		var fh:=FileAccess.open(name,FileAccess.READ)
		if not fh:continue
		var obj=fh.get_var(false)
		if obj is Dictionary and obj.get("version")==2 and obj.get("slots",[]).size()==2:
			# A defeat marker is authoritative: do not fall back to a live .prev.
			if bool(obj.get("defeated",false)):return {}
			return obj
	return {}

func save_game()->void:
	if sim==null or mode not in ["solo","host"] or sim.players.is_empty() or state=="defeated" or sim.defeated:return
	if state=="lobby" and not checkpoint_owned:return
	var save_data:Dictionary=sim.checkpoint();save_data.mode=mode
	if _write_checkpoint(save_data):
		checkpoint_owned=true;last_selection_key=_selection_key()

func _write_checkpoint(save_data:Dictionary)->bool:
	var file:=FileAccess.open(save_path()+".tmp",FileAccess.WRITE)
	if not file:return false
	file.store_var(save_data,false);file.flush();file=null
	var from:=ProjectSettings.globalize_path(save_path()+".tmp")
	var to:=ProjectSettings.globalize_path(save_path())
	# Keep previous valid save intact if a write fails.
	if FileAccess.file_exists(save_path()):
		var backup:=to+".prev"
		var backup_file:=DirAccess.copy_absolute(to,backup)
		if backup_file!=OK:return false
		if DirAccess.remove_absolute(to)!=OK:return false
	if DirAccess.rename_absolute(from,to)!=OK:
		if FileAccess.file_exists(save_path()+".prev"):DirAccess.copy_absolute(to+".prev",to)
		return false
	return true
func start_solo(role:int,resume:bool)->void:
	mode="solo";myid=1;local_role=role;sim=Sim.new();checkpoint_owned=resume
	if resume:sim.load_checkpoint(read_save())
	sim.add_player(1,role,0,ui.armory)
	engage(sim.frame())

func local_ips()->String:
	var ips:=PackedStringArray()
	for raw in IP.get_local_addresses():
		var a:=str(raw)
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):continue
		if a.is_valid_ip_address():ips.append(a)
	return ", ".join(ips) if ips.size()>0 else "IP этого компьютера"
func start_host(role:int,resume:bool)->void:
	var peer:=ENetMultiplayerPeer.new()
	var result:=peer.create_server(game_port,1,3)
	if result!=OK:ui.notice("Не удалось открыть UDP %d (%s)." % [game_port,error_string(result)]);return
	multiplayer.multiplayer_peer=peer
	mode="host";state="lobby";myid=1;local_role=role;checkpoint_owned=resume
	sim=Sim.new()
	if resume:sim.load_checkpoint(read_save())
	sim.add_player(1,role,0,ui.armory)
	lobby_state=Lobby.new()
	lobby_state.add(1,int(sim.players[1].role),int(sim.players[1].weapon),resume)
	lobby_note="IP: %s  •  UDP %d"%[local_ips(),game_port]
	_publish_lobby()

func start_join(raw:String,role:int)->void:
	var a:=raw.strip_edges()
	if a.is_empty():ui.notice("Введи LAN- или VPN-адрес друга.");return
	if a.length()>180 or a.contains("/") or a.contains(" "):ui.notice("Нужен адрес компьютера, а не ссылка.");return
	var peer:=ENetMultiplayerPeer.new()
	var result:=peer.create_client(a,game_port,3)
	if result!=OK:ui.notice("Адрес не принят: "+error_string(result));return
	mode="client";state="connecting";local_role=role;address=a;pref()
	connect_clock=0.
	multiplayer.multiplayer_peer=peer
	ui.lobby(false,"Ищем комнату по адресу %s:%d…" % [a,game_port])
func _connected()->void:
	if mode!="client":return
	myid=multiplayer.get_unique_id()
	hello.rpc_id(1,VER,local_role,ui.armory)
func _peer_left(id:int)->void:
	last_input.erase(id);last_input_ms.erase(id);nudge_peer_ms.erase(id)
	if mode!="host" or sim==null or state=="defeated":return
	if state=="lobby":
		lobby_state.entries.erase(id)
		lobby_state.ready(1,false)
		_publish_lobby()
		return
	if not sim.players.has(id):return
	sim.remove_player(id)
	save_game()
	gate.end_session();sfx.halt();art.hide();state="lobby"
	lobby_state=Lobby.new()
	lobby_state.add(1,int(sim.players[1].role),int(sim.players[1].weapon),true)
	lobby_note="Друг вышел. Забег сохранён. IP: %s • UDP %d"%[local_ips(),game_port]
	_publish_lobby()
func leave(msg:String,save:bool)->void:
	if state=="leaving":return
	if save:save_game()
	state="leaving";mode="menu";gate.end_session()
	sfx.halt()
	var peer=multiplayer.multiplayer_peer
	if peer and not peer is OfflineMultiplayerPeer:peer.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	last_input.clear();last_input_ms.clear();nudge_peer_ms.clear();_clear_prediction()
	_show_menu(msg)

@rpc("any_peer","call_remote","reliable",0)
func hello(version:int,role:int,arm:int)->void:
	if mode!="host" or state!="lobby" or sim==null:return
	var id:=multiplayer.get_remote_sender_id()
	if id<=1 or not id in multiplayer.get_peers():return
	if version!=VER:
		reject_join.rpc_id(id,"Разные версии Nightweave. Скачайте одинаковый архив.")
		return
	if lobby_state.entries.has(id) or lobby_state.entries.size()>1:return
	var saved:Variant=sim.owner_stats[1]
	if saved is Dictionary:
		lobby_state.add(id,int(saved.role),int(saved.weapon),true)
	else:
		lobby_state.add(id,role,arm)
	_publish_lobby()

func _publish_lobby()->void:
	if mode!="host" or state!="lobby":return
	lobby_view=lobby_state.entries.duplicate(true)
	if lobby_view.has(1):local_role=maxi(0,int(lobby_view[1].role))
	ui.selection_lobby(lobby_view,1,lobby_note)
	for id in multiplayer.get_peers():
		if lobby_view.has(id):lobby_update.rpc_id(id,lobby_view,lobby_note)

@rpc("authority","call_remote","reliable",0)
func lobby_update(entries:Dictionary,note:String)->void:
	# The reserved reliable control message preserves the historic RPC
	# signature set, allowing an older VER peer to receive a clear rejection.
	if note=="__NW_WAITING_NUDGE" and entries.is_empty():
		_receive_waiting_nudge(multiplayer.get_remote_sender_id());return
	if mode!="client" or state not in ["connecting","lobby"]:return
	state="lobby";lobby_view=entries;ui.selection_lobby(entries,myid,note)

@rpc("any_peer","call_remote","reliable",0)
func lobby_pick(role:int,arm:int)->void:
	if role==-100 and arm==0:_receive_waiting_nudge(multiplayer.get_remote_sender_id());return
	_lobby_select(multiplayer.get_remote_sender_id(),role,arm)

func _lobby_select(id:int,role:int,arm:int)->void:
	if mode!="host" or state!="lobby":return
	lobby_state.select(id,role,arm)
	_publish_lobby()

@rpc("any_peer","call_remote","reliable",0)
func lobby_ready(value:bool)->void:
	_lobby_ready(multiplayer.get_remote_sender_id(),value)

func _lobby_ready(id:int,value:bool)->void:
	if mode!="host" or state!="lobby" or not lobby_state.ready(id,value):return
	_publish_lobby()
	if not lobby_state.can_start():return
	var host:Dictionary=lobby_state.entries[1]
	var guest_id:=-1
	for key in lobby_state.entries:
		if int(key)!=1:guest_id=int(key)
	if guest_id<0 or not guest_id in multiplayer.get_peers():return
	var guest:Dictionary=lobby_state.entries[guest_id]
	if not host.locked:
		sim=Sim.new()
		sim.add_player(1,int(host.role),0,int(host.arm))
	sim.add_player(guest_id,int(guest.role),1,int(guest.arm))
	var start:Dictionary=sim.frame()
	begin_remote.rpc_id(guest_id,start)
	engage(start)

@rpc("authority","call_remote","reliable",0)
func reject_join(reason:String)->void:
	if mode=="client":leave(reason,false)

@rpc("authority","call_remote","reliable",0)
func begin_remote(first:Dictionary)->void:
	if mode!="client":return
	if state=="lobby":engage(first)
	elif state=="run" and bool(first.get("defeated",false)):
		# Reuse the existing reliable RPC so older builds keep the same
		# RPC signature set and can receive the explicit version rejection.
		var packet=first.get("final_packet")
		if not packet is PackedByteArray:return
		var frame:Dictionary=Wire.unpack(packet)
		if frame.is_empty() or not bool(frame.get("defeated",false)):return
		current=frame;last_packet_ms=Time.get_ticks_msec()
		present(0.)
func engage(first:Dictionary)->void:
	state="run";current=first;view_serial=0;ctr=0;save_clock=0.;last_packet_ms=Time.get_ticks_msec();last_selection_key=_selection_key()
	_clear_prediction()
	ui.enter();art.show();ui.render(current,myid,auto_aim,mode_text())
	sfx.fresh(current)
	art.set_frame(current,myid)
	gate.begin_session()
	if mode!="client":gate.set_upgrade(sim.selection_pending())
	_pause_changed()

func mode_text()->String:return "Соло" if mode=="solo" else "Кооп • 2"
func _pause_changed()->void:
	if state!="run":return
	var status:Dictionary=gate.get_status()
	ui.pause_view(status)
	if gate.blocks_simulation():
		_clear_prediction()
		if mode=="host" and sim!=null:
			for id in sim.players:
				sim.set_input(int(id),Vector2.ZERO,Vector2(sim.players[id].f),false,false)
	sfx.pause_gate(status)
	if art.has_method("set_frozen"):art.set_frozen(gate.blocks_simulation())
	_update_mouse_mode()

@rpc("any_peer","call_remote","unreliable_ordered",1)
func input_packet(seq:int,move:Vector2,aim:Vector2,is_auto:bool,fire:bool)->void:
	if mode!="host" or state!="run":return
	var id=multiplayer.get_remote_sender_id()
	if not sim.players.has(id) or seq<=int(last_input.get(id,-1)) or not move.is_finite() or not aim.is_finite():return
	last_input[id]=seq;last_input_ms[id]=Time.get_ticks_msec()
	sim.set_input(id,move,aim,is_auto,fire)

@rpc("authority","call_remote","unreliable_ordered",2)
func snapshot(buf:PackedByteArray)->void:
	if mode!="client" or state!="run":return
	var frame:Dictionary=Wire.unpack(buf)
	if frame.is_empty():return
	if int(frame.get("view_serial",0))<int(current.get("view_serial",0)) or frame.get("tick",-1)<current.get("tick",-1):return
	current=frame;last_packet_ms=Time.get_ticks_msec()
	_reconcile_prediction()
	present(.05)
@rpc("authority","call_remote","reliable",0)
func selection_snapshot(buf:PackedByteArray)->void:
	if mode!="client" or state!="run":return
	var frame:Dictionary=Wire.unpack(buf)
	if frame.is_empty() or int(frame.get("view_serial",0))<int(current.get("view_serial",0)) or int(frame.get("tick",-1))<int(current.get("tick",-1)):return
	current=frame;last_packet_ms=Time.get_ticks_msec();_reconcile_prediction();present(0.)

# Only presentation is predicted; all combat, damage, loot and readiness stay
# on the authority. Replaying a bounded queue over the last acknowledged
# input makes the local character respond before a 180 ms round trip.
func _clear_prediction()->void:
	prediction_pending.clear();prediction_state.clear();prediction_error=Vector2.ZERO
	prediction_blink=-1;prediction_ack=-1
	if is_instance_valid(art):art.clear_prediction()

func _reconcile_prediction()->void:
	if mode!="client" or not current.get("players",{}).has(myid):return
	var authority:Dictionary=current.players[myid]
	if float(authority.down)>0. or bool(current.get("selection_pending",false)) or gate.blocks_simulation():
		_clear_prediction();return
	var ack:=int(current.get("input_ack",{}).get(myid,-1))
	if ack<prediction_ack:return
	prediction_ack=ack
	var blink:=int(authority.get("blink_id",0))
	if prediction_blink!=blink or prediction_state.is_empty():
		prediction_pending.clear();prediction_state=authority.duplicate(false)
		prediction_error=Vector2.ZERO;prediction_blink=blink
	else:
		while not prediction_pending.is_empty() and int(prediction_pending[0].seq)<=ack:prediction_pending.pop_front()
		var displayed:=Vector2(prediction_state.p)+prediction_error
		prediction_state=Motion.replay(authority,prediction_pending,ack,Upgrades.hero_speed(int(authority.role),authority.ranks))
		prediction_error=displayed-Vector2(prediction_state.p)
		if prediction_error.length()>120.:prediction_error=Vector2.ZERO
	art.present_prediction(Vector2(prediction_state.p)+prediction_error,Vector2(prediction_state.get("move_dir",Vector2.RIGHT)),bool(prediction_state.get("moving",false)))

func _predict_local(move:Vector2,dt:float)->void:
	if not current.get("players",{}).has(myid):return
	var own:Dictionary=current.players[myid]
	if float(own.down)>0. or Time.get_ticks_msec()-last_packet_ms>750:
		_clear_prediction();return
	if prediction_state.is_empty():_reconcile_prediction()
	if prediction_state.is_empty():return
	prediction_pending.append({"seq":ctr,"move":move,"dt":dt})
	if prediction_pending.size()>36:prediction_pending.pop_front()
	prediction_state=Motion.advance(prediction_state,move,Upgrades.hero_speed(int(own.role),own.ranks),dt)
	prediction_error=prediction_error.move_toward(Vector2.ZERO,maxf(55.,prediction_error.length()*10.)*dt)
	art.present_prediction(Vector2(prediction_state.p)+prediction_error,Vector2(prediction_state.move_dir),bool(prediction_state.moving))

func present(_dt:float)->void:
	art.set_frame(current,myid)
	art.set_frozen(gate.blocks_simulation() or bool(current.get("defeated",false)))
	ui.render(current,myid,auto_aim,mode_text())
	sfx.observe(current,myid)
	if bool(current.get("defeated",false)):_show_defeat()

func _show_defeat()->void:
	if state=="defeated":return
	state="defeated";gate.end_session();art.set_frozen(true);sfx.stop_soundscape()
	var recorded:=true
	# Only retire a checkpoint that belongs to this run; an unrelated prior
	# run remains intact if the current run never saved or resumed it.
	if mode in ["solo","host"] and checkpoint_owned:
		recorded=_write_checkpoint({"version":2,"slots":[null,null],"mode":mode,"defeated":true,"t":current.get("t",0.),"lv":current.get("lv",1),"kills":current.get("kills",0)})
		if recorded:
			# Retire the matching fallback too, preserving the old data under
			# a non-resumable name in case the owner needs recovery/diagnosis.
			var primary:=ProjectSettings.globalize_path(save_path())
			var previous:=primary+".prev"
			if FileAccess.file_exists(previous):
				var retired:=primary+".retired-"+str(Time.get_ticks_usec())
				recorded=DirAccess.copy_absolute(previous,retired)==OK
				if recorded:recorded=DirAccess.copy_absolute(primary,previous)==OK
	ui.defeat(current,mode_text(),recorded)
	if release_updates != null:
		release_updates.bind_screen(ui.defeat_panel, Rect2(494,556,292,32))
		release_updates.check()

func _exit_tree()->void:
	lan.close()

func _process(dt:float)->void:
	if audio_pref_delay>0.:
		audio_pref_delay-=dt
		if audio_pref_delay<=0.:pref()
	var focused:bool=DisplayServer.get_name()=="headless" or get_window().has_focus()
	if not focused:alt_event_down=false
	var held:bool=state=="run" and focused and (alt_event_down or Input.is_key_pressed(KEY_ALT) or Input.is_physical_key_pressed(KEY_ALT))
	if held!=inspect_held:inspect_held=held;ui.set_inspect(held)
	_update_mouse_mode()
	if qa_role.is_empty():
		var lan_mode:="search" if state=="menu" else ("host" if mode=="host" and state=="lobby" else "off")
		var rooms:=lan.tick(lan_mode,VER,game_port,local_role,dt)
		if lan_mode=="search":ui.set_lan_rooms(rooms)
	if state=="connecting":
		connect_clock+=dt
		if connect_clock>12.:leave("Хост не ответил. Нужен IP из его комнаты и доступ к UDP %d."%game_port,false)
	if not qa_role.is_empty():_qa_tick(dt)

func _publish_frame(send_to_peers:bool=true,dt:float=0.,reliable:bool=false)->void:
	if sim==null:return
	current=sim.frame();view_serial+=1;current["view_serial"]=view_serial
	current["input_ack"]=last_input.duplicate()
	if mode!="client":gate.set_upgrade(sim.selection_pending())
	# Terminal state is reliable, independent of the last lossy snapshot.
	if bool(current.get("defeated",false)) and mode=="host":
		for id in multiplayer.get_peers():
			if current.players.has(id):begin_remote.rpc_id(id,{"defeated":true,"final_packet":Wire.pack(current,id)})
	present(dt)
	if state=="defeated":return
	if send_to_peers and mode=="host":
		for id in multiplayer.get_peers():
			if current.players.has(id):
				var packet:PackedByteArray=Wire.pack(current,id)
				if reliable:selection_snapshot.rpc_id(id,packet)
				else:snapshot.rpc_id(id,packet)

func _physics_process(dt:float)->void:
	if state!="run" or gate.blocks_simulation():return
	ctr+=1
	var move:=Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var pointer_blocked:bool=inspect_held or ui.inventory_open() or ui.pointer_over_game_ui()
	if not pointer_blocked:
		var pos:=Vector2(get_viewport().get_mouse_position()-art.get_local_screen())
		if pos.length_squared()>.01:preserve_orientation=pos.normalized()
	var fire:bool=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not pointer_blocked
	if mode=="client":
		_predict_local(move,dt)
		if ctr%2==0:input_packet.rpc_id(1,ctr,move,preserve_orientation,auto_aim,fire)
	else:
		sim.set_input(1,move,preserve_orientation,auto_aim,fire)
		if mode=="host":
			var now:=Time.get_ticks_msec()
			for id in sim.players:
				if int(id)!=1 and now-int(last_input_ms.get(id,-10000))>500:
					sim.set_input(int(id),Vector2.ZERO,Vector2(sim.players[id].f),bool(sim.keys[id].auto),false)
		# Freeze at the first authority tick that earns an offer; publish a
		# reliable frame so choices can never be lost while simulation is paused.
		if sim.selection_pending():
			_publish_frame(true,0.,true);return
		sim.step(dt)
		if sim.selection_pending():
			_publish_frame(true,dt,true);save_game();return
		if sim.defeated:
			_publish_frame(true,dt);return
		if ctr%2==0:_publish_frame(ctr%4==0,dt*2)
		var selection:=_selection_key()
		if selection!=last_selection_key:
			last_selection_key=selection
			if not selection.is_empty():save_game()
		save_clock+=dt
		if save_clock>=35.:save_clock=0.;save_game()

func _waiting_for_peer(id:int)->bool:
	if mode not in ["host","client"]:return false
	if state=="lobby":
		if lobby_view.size()<2 or not lobby_view.has(id) or not bool(lobby_view[id].ready):return false
		for other in lobby_view:
			if int(other)!=id and not bool(lobby_view[other].ready):return true
		return false
	if state!="run" or current.get("players",{}).size()<2 or not current.players.has(id):return false
	var status:Dictionary=gate.get_status()
	if status.phase not in ["paused","inventory","upgrade"]:return false
	for row in status.blockers:
		if int(row.peer)==id:return false
	var p:Dictionary=current.players[id]
	if status.phase=="upgrade" and not bool(p.autoup) and (int(p.pending)>0 or not p.evolve.is_empty()):return false
	return true

func _send_waiting_nudge()->void:
	if not _waiting_for_peer(myid):return
	var now:=Time.get_ticks_msec()
	if now-nudge_local_ms<850:return
	nudge_local_ms=now
	if mode=="client":lobby_pick.rpc_id(1,-100,0)
	elif mode=="host":
		for id in multiplayer.get_peers():lobby_update.rpc_id(id,{},"__NW_WAITING_NUDGE")

func _receive_waiting_nudge(sender:int)->void:
	var now:=Time.get_ticks_msec()
	if now-int(nudge_peer_ms.get(sender,-10000))<850:return
	if mode=="host" and sender in multiplayer.get_peers() and _waiting_for_peer(sender):
		nudge_peer_ms[sender]=now;sfx.nudge()
	elif mode=="client" and sender==1 and state in ["lobby","run"]:
		nudge_peer_ms[sender]=now;sfx.nudge()

func _input(ev:InputEvent)->void:
	if is_instance_valid(ui) and ui.settings_open():
		if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode==KEY_ESCAPE:
			ui.close_settings();get_viewport().set_input_as_handled()
		return
	# Pause shades deliberately consume GUI events; inspect the hovered
	# control here so empty-area clicks still work without stealing buttons.
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT and ev.pressed:
		var control:Node=get_viewport().gui_get_hovered_control()
		while control!=null:
			if control is BaseButton or control is LineEdit or control is ScrollContainer:return
			control=control.get_parent()
		_send_waiting_nudge()
		return
	if not ev is InputEventKey:return
	var key:int=ev.physical_keycode if ev.physical_keycode!=0 else ev.keycode
	if key==KEY_ALT:
		# Track press/release events, but never consume Alt: Windows keeps its
		# own shortcuts, including Alt+Tab. Focus pause resets the latch.
		alt_event_down=ev.pressed
		if state=="run":
			inspect_held=ev.pressed;ui.set_inspect(inspect_held);_update_mouse_mode()
		return
	if state!="run" or not ev.pressed or ev.echo:return
	# Preserve system chords, especially OS Alt+Tab. Top-row choice keys
	# remain usable while holding Alt to inspect the live offer.
	if ev.ctrl_pressed or ev.meta_pressed:return
	if key==KEY_TAB:
		if ev.alt_pressed or alt_event_down or Input.is_key_pressed(KEY_ALT):return
		ui.toggle_inventory();_update_mouse_mode();get_viewport().set_input_as_handled()
	elif key in [KEY_1,KEY_2,KEY_3,KEY_4] and gate.permits_selection() and not ui.inventory_open() and current.players.has(myid):
		var own:Dictionary=current.players[myid]
		var index:int=key-KEY_1
		var offers:Array=own.evolve if not own.evolve.is_empty() else own.cards
		if index<offers.size():
			sfx.ui_select();choose_offer(index);get_viewport().set_input_as_handled()

func _unhandled_key_input(ev:InputEvent)->void:
	if is_instance_valid(ui) and ui.settings_open():return
	if not ev is InputEventKey or not ev.pressed or ev.echo:return
	var key:int=ev.physical_keycode if ev.physical_keycode!=0 else ev.keycode
	if key==KEY_F11:
		wide=not wide;update_display();pref()
		if state=="menu":_show_menu("")
		return
	if state=="defeated" and key==KEY_ESCAPE:
		leave("Забег окончен.",false);get_viewport().set_input_as_handled();return
	if state!="run" or not gate.permits_selection():return
	if key==KEY_F:
		auto_aim=not auto_aim;pref()
	elif key==KEY_K:
		if current.players.has(myid):
			var on=not current.players[myid].autoup
			if mode=="client":option.rpc_id(1,on)
			else:
				sim.set_autoup(myid,on);_publish_frame(true,0.,true);save_game()
func choose_offer(i:int)->void:
	if state!="run" or not gate.permits_selection() or ui.inventory_open() or not current.players.has(myid):return
	var p:Dictionary=current.players[myid]
	var evolution:Array=p.get("evolve",[])
	if not evolution.is_empty():
		if i<0 or i>=evolution.size():return
		if mode=="client":form_request.rpc_id(1,int(evolution[i]))
		else:
			sim.choose_form(myid,int(evolution[i]));_publish_frame(true,0.,true);save_game()
		return
	var cards:Array=p.cards
	if i<0 or i>=cards.size():return
	if mode=="client":card_request.rpc_id(1,int(cards[i]),int(p.get("offer_seq",-1)))
	else:
		sim.choose(myid,int(cards[i]),int(p.get("offer_seq",-1)));_publish_frame(true,0.,true);save_game()

@rpc("any_peer","call_remote","reliable",0)
func option(on:bool)->void:
	if mode=="host" and state=="run" and gate.permits_selection():
		sim.set_autoup(multiplayer.get_remote_sender_id(),on);_publish_frame(true,0.,true);save_game()
@rpc("any_peer","call_remote","reliable",0)
func form_request(index:int)->void:
	if mode=="host" and state=="run" and gate.permits_selection():
		sim.choose_form(multiplayer.get_remote_sender_id(),index);_publish_frame(true,0.,true);save_game()
@rpc("any_peer","call_remote","reliable",0)
func card_request(card:int,serial:int)->void:
	if mode=="host" and state=="run" and gate.permits_selection():
		sim.choose(multiplayer.get_remote_sender_id(),card,serial);_publish_frame(true,0.,true);save_game()

func _qa_begin()->void:
	if qa_role=="release_visual":
		_qa_release_visual();return
	if qa_role=="release_late":
		_qa_release_late();return
	if qa_role=="menu":
		for h in range(8):
			for filename in ["portrait.png","body.png","motion.png","cast_walk.png","run4.png"]:
				var path:="res://assets/heroes/h%02d/%s"%[h+1,filename]
				var image:Texture2D=load(path) if ResourceLoader.exists(path) else null
				if image==null or image.get_width()<32:
					push_error("Missing runtime hero resource "+path);get_tree().quit(8);return
		_qa_note("assets_verified")
		ui.pick_role(qa_hero);return
	if qa_role=="solo":ui.pick_role(qa_hero)
	var buttons=ui.base.find_children("*","Button",true,false)
	if qa_role in ["join","compat"]:
		ui.pick_role(7);ui.pick_gear(2);ui.ip.text="127.0.0.1"
		for b in buttons:
			if b.text=="Войти":b.pressed.emit();break
		if qa_role=="compat":
			if state!="connecting":push_error("Compatibility test did not use the join button");get_tree().quit(4);return
			qa_stage=1
	else:
		for b in buttons:
			if b.text==("Играть соло" if qa_role=="solo" else "Создать кооп"):b.pressed.emit();break
func _qa_note(what:String)->void:
	print("NIGHTWEAVE ",qa_role," ",what)
	var f:=FileAccess.open(qa_dir.path_join(qa_role+"-"+what+".ok"),FileAccess.WRITE)
	if f:f.store_string(str(current.get("t",0.0)))
func _qa_exists(role:String,n:String)->bool:return FileAccess.file_exists(qa_dir.path_join(role+"-"+n+".ok"))
func _qa_tick(dt:float)->void:
	qa_s+=dt
	if qa_role in ["release_visual","release_late"]:return
	if qa_role=="compat":
		if state=="run":push_error("Different protocol was accepted");get_tree().quit(7);return
		if state=="menu" and qa_stage==1:
			for label in ui.base.find_children("*","Label",true,false):
				if label.is_visible_in_tree() and "Разные версии Nightweave" in String(label.text):
					_qa_note("version_rejected_visible");_qa_note("done");_quit_game();return
			push_error("Compatibility refusal message not visible");get_tree().quit(7);return
		if qa_s>16.:push_error("Compatibility test timeout");get_tree().quit(4);return
		return
	if qa_role=="menu":
		if qa_s>capture_at:
			if DisplayServer.get_name()!="headless":get_viewport().get_texture().get_image().save_png(qa_dir.path_join("menu.png"))
			_qa_note("done");_quit_game()
		return
	if qa_stage==9 and _qa_exists("host","done") and _qa_exists("join","done"):_quit_game();return
	if qa_role=="host" and qa_stage==7 and state=="lobby":
		_qa_note("guest_left")
		leave("",false)
		var data=read_save()
		if data.is_empty() or data.t<qa_runsave.t or data.slots[1]==null or data.slots[1].weapon!=qa_runsave.slots[1].weapon:push_error("Lost co-op checkpoint");get_tree().quit(5);return
		for b in ui.base.find_children("*","Button",true,false):
			if b.text=="Продолжить":b.pressed.emit();break
		if mode!="host" or state!="lobby" or sim==null or absf(sim.t-data.t)>.0001:push_error("Continue did not rehost checkpoint");get_tree().quit(5);return
		_qa_note("restored");qa_stage=8
	if qa_role=="join" and qa_stage==7 and state=="menu" and _qa_exists("host","restored"):
		qa_stage=8;_qa_begin()
	if qa_stage==8 and state=="run" and current.get("players",{}).size()==2 and current.t>4.5:
		var guest:Dictionary={}
		for pid in current.players:
			if int(pid)!=1:guest=current.players[pid]
		if guest.get("role",-1)!=7 or guest.get("weapon",-1)!=2 or guest.get("form_mask",0)!=4:push_error("Lost guest hero, weapon or evolution");get_tree().quit(5);return
		_qa_note("rejoined");_qa_note("done");qa_stage=9
	if qa_s>48.0:push_error("QA timeout state=%s stage=%d"%[state,qa_stage]);get_tree().quit(4);return
	if state=="lobby" and qa_role in ["host","join"]:
		if lobby_view.size()==2 and lobby_view.has(myid) and not lobby_view[myid].ready:
			for button in ui.base.find_children("*","Button",true,false):
				if button.name=="LobbyReady" and not button.disabled:button.pressed.emit();break
	if state!="run" or current.is_empty():return
	var now:float=current.t
	if qa_role=="solo":
		if qa_manual_preview and sim.lv<5 and now>1.:
			sim.set_autoup(myid,false)
			while sim.lv<5:sim.gain(sim.threshold())
		if now>capture_at and qa_stage==0:
			_qa_note("solo_started");qa_stage=1
			if DisplayServer.get_name()!="headless":
				get_viewport().get_texture().get_image().save_png(qa_dir.path_join("solo.png"))
		if now>capture_at+2.: _qa_note("done");_quit_game()
		return
	if current.players.size()!=2:return
	if qa_stage==0 and now>2 and current.mobs.size()>0:
		qa_stage=1;_qa_note("two_players")
	if qa_role=="join" and qa_stage==1 and _qa_exists("host","two_players"):
		var esc:=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=true
		Input.parse_input_event(esc);qa_stage=2
	if qa_role=="host" and qa_stage==1 and gate.get_status().phase=="paused":
		qa_stage=2;qa_tip_time=sim.t;qa_epoch=Time.get_ticks_msec();_qa_note("paused")
	if qa_role=="host" and qa_stage==2 and Time.get_ticks_msec()-qa_epoch>650:
		if not is_equal_approx(qa_tip_time,sim.t):push_error("Simulation moved during remote ESC");get_tree().quit(3);return
		_qa_note("frozen");qa_stage=3
	if qa_role=="join" and qa_stage==2 and _qa_exists("host","frozen"):
		ui.veil_ready.pressed.emit();qa_stage=3
	if qa_stage==3 and gate.get_status().phase=="countdown":
		qa_epoch=Time.get_ticks_msec();qa_stage=4;_qa_note("countdown")
	if qa_stage==4 and not gate.blocks_simulation():
		var measured=Time.get_ticks_msec()-qa_epoch
		if measured<4750:push_error("Too short "+str(measured));get_tree().quit(3);return
		_qa_note("resumed");qa_stage=5
	if qa_stage==5 and now>3.5:
		if qa_role=="join" and not qa_k_sent:
			qa_k_sent=true;option.rpc_id(1,false)
		if qa_role=="host" and sim.lv<5:
			for id in sim.players:
				if int(id)!=1 and not sim.players[id].autoup:
					while sim.lv<5:sim.gain(sim.threshold())
					_publish_frame(true,0.,true)
					_qa_note("hero_milestone");break
		if qa_role=="join" and current.players[myid].evolve.size()==3 and not qa_form_sent:
			if qa_choice_start<0.:
				qa_choice_start=qa_s;qa_tip_time=now;qa_choice_serial=int(current.players[myid].offer_seq)
			elif qa_s>=qa_choice_start+.55:
				if not is_equal_approx(now,qa_tip_time) or int(current.players[myid].offer_seq)!=qa_choice_serial:push_error("Offer or frozen clock changed while pending");get_tree().quit(6);return
				qa_form_sent=true;_qa_note("choice_time_frozen")
				if not ui.cards.visible or not ui.slots[2].visible:push_error("Missing form card");get_tree().quit(6);return
				ui.slots[2].pressed.emit()
		if qa_role=="join" and int(current.players[myid].form_mask)==4 and not _qa_exists("join","hero_selected"):
			_qa_note("hero_selected")
		# Resolve each real visible offer through the button while the arena
		# keeps ticking; the guest first deliberately waits above.
		var qa_me:Dictionary=current.players[myid]
		if qa_me.get("autoup",false)==false and ui.cards.visible and ui.slots[0].visible:
			var own_form:bool=not qa_me.get("evolve",[]).is_empty()
			if (own_form and qa_role=="host") or (not own_form and int(qa_me.pending)>0):
				var key:=str([own_form,qa_me.form_mask,qa_me.offer_seq,qa_me.pending])
				if not qa_logs.has(key):
					qa_logs[key]=true
					ui.slots[0].pressed.emit()
		if now>4 and current.get("cues",[0])[0]>0 and _qa_exists("join","hero_selected"):
			_qa_note("fire");qa_stage=6
	if qa_role=="host" and qa_stage==6 and _qa_exists("join","fire"):
		save_game();qa_runsave=read_save()
		if qa_runsave.is_empty():push_error("Save not found");get_tree().quit(5);return
		_qa_note("checkpoint");qa_stage=7
	if qa_role=="join" and qa_stage==6 and _qa_exists("host","checkpoint"):
		qa_stage=7;leave("",false)

# Explicit QA-only live render of the ordinary retail entry, used to retain
# visual proof of every major screen. XP/terminal stimuli below are deliberately
# labeled fixtures, not a human playthrough or statistical balance result.
func _qa_visual_button(label:String)->bool:
	for b in ui.base.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and String(b.text)==label:
			b.pressed.emit();return true
	return false

func _qa_visual_check(ok:bool,what:String)->bool:
	if not ok:
		push_error("R6 VISUAL FAIL "+what);get_tree().quit(17)
	else:print("R6 VISUAL PASS ",what)
	return ok

func _qa_visual_shot(name:String)->bool:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(qa_dir.path_join(name+".png"))==OK

func _qa_release_visual()->void:
	if not _qa_visual_check(DisplayServer.get_name()!="headless" and DirAccess.dir_exists_absolute(qa_dir),"native renderer and isolated QA folder"):return
	if not _qa_visual_check(await _qa_visual_shot("01-title"),"title frame"):return
	ui.pick_role(qa_hero);ui.pick_gear(1)
	if not _qa_visual_check(await _qa_visual_shot("02-hero"),"hero selection frame"):return
	if not _qa_visual_check(_qa_visual_button("Настройки"),"ordinary Settings button"):return
	if not _qa_visual_check(await _qa_visual_shot("03-settings"),"settings frame"):return
	if not _qa_visual_check(_qa_visual_button("Назад"),"settings navigation"):return
	await get_tree().process_frame
	if not _qa_visual_check(_qa_visual_button("Создать кооп") and state=="lobby", "ordinary host creation"):return
	if not _qa_visual_check(await _qa_visual_shot("04-lobby"),"actual listening lobby"):return
	if not _qa_visual_check(_qa_visual_button("Назад") and state=="menu", "lobby back"):return
	if not _qa_visual_check(_qa_visual_button("Играть соло") and state=="run", "ordinary Solo entry"):return
	await get_tree().create_timer(.25).timeout
	var start:Vector2=sim.players[myid].p
	var movement:=InputEventKey.new();movement.physical_keycode=KEY_D;movement.keycode=KEY_D;movement.pressed=true
	Input.parse_input_event(movement)
	var pressed:=Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_D)
	var deadline:=Time.get_ticks_msec()+13000
	while sim.t<2.1 and Time.get_ticks_msec()<deadline:
		await get_tree().process_frame
	movement.pressed=false;Input.parse_input_event(movement)
	print("R6 INPUT DIAG t=",sim.t," distance=",start.distance_to(sim.players[myid].p)," synthetic_pressed=",pressed," focus=",get_window().has_focus()," gate=",gate.get_status())
	if not (sim.t>=2.1 and start.distance_to(sim.players[myid].p)>30.):await _qa_visual_shot("05-movement-diagnostic")
	if not _qa_visual_check(sim.t>=2.1 and start.distance_to(sim.players[myid].p)>30.,"normal ticks and actual movement input"):return
	if not _qa_visual_check(await _qa_visual_shot("05-battle"),"battle HUD frame"):return
	# Create a genuine level-up via the normal gain API to make screenshot
	# captures deterministic without pretending that the fixture played 20 min.
	var p:Dictionary=sim.players[myid]
	sim.set_autoup(myid,false)
	if p.pending==0:sim.gain(sim.threshold())
	_publish_frame(false)
	if not _qa_visual_check(sim.selection_pending() and ui.cards.visible and ui.slots[0].visible and p.cards.size()==3,"actual manual offer"):return
	if not _qa_visual_check(await _qa_visual_shot("06-upgrade"),"upgrade card frame"):return
	var card:int=p.cards[0];var rank:int=p.ranks[card];var stamp:float=sim.t;var serial:int=p.offer_seq
	var offer_move:=InputEventKey.new();offer_move.physical_keycode=KEY_D;offer_move.keycode=KEY_D;offer_move.pressed=true
	var offer_pos:Vector2=p.p
	Input.parse_input_event(offer_move)
	await get_tree().create_timer(.4).timeout
	offer_move.pressed=false;Input.parse_input_event(offer_move)
	if not _qa_visual_check(is_equal_approx(sim.t,stamp) and int(p.offer_seq)==serial and int(p.cards[0])==card and offer_pos.distance_to(p.p)<.01,"time and movement frozen with stable visible offer"):return
	var fake_chord:=InputEventKey.new();fake_chord.keycode=KEY_TAB;fake_chord.physical_keycode=KEY_TAB;fake_chord.pressed=true;fake_chord.alt_pressed=true
	_input(fake_chord)
	if not _qa_visual_check(not ui.inventory_open(),"Alt+Tab chord is not inventory") : return
	fake_chord.alt_pressed=false;_input(fake_chord)
	if not _qa_visual_check(ui.inventory_open(),"plain Tab opens actual inventory"):return
	if not _qa_visual_check(await _qa_visual_shot("10-inventory"),"inventory frame"):return
	_input(fake_chord)
	if not _qa_visual_check(not ui.inventory_open() and ui.cards.visible,"inventory returns to live actual offer"):return
	ui.slots[0].pressed.emit()
	if not _qa_visual_check(int(p.ranks[card])>rank,"visible card applies real rank"):return
	while not p.evolve.is_empty() or p.pending>0:
		if not p.evolve.is_empty():sim.choose_form(myid,p.evolve[0])
		elif not p.cards.is_empty():sim.choose(myid,p.cards[0])
		else:break
	if sim.lv<5:
		while sim.lv<5:sim.gain(sim.threshold())
	_publish_frame(false)
	if not _qa_visual_check(p.evolve.size()==3 and ui.cards.visible and ui.slots[2].visible,"genuine level 5 evolution offers"):return
	if not _qa_visual_check(await _qa_visual_shot("07-evolution"),"evolution card frame"):return
	ui.slots[2].pressed.emit()
	if not _qa_visual_check((int(p.form_mask)&4)!=0,"visible evolution applied"):return
	while p.pending>0 and not p.cards.is_empty():sim.choose(myid,p.cards[0])
	_publish_frame(false)
	gate.set_manual(true)
	if not _qa_visual_check(gate.blocks_simulation() and ui.veil.visible,"real pause overlay"):return
	if not _qa_visual_check(await _qa_visual_shot("08-pause"),"pause frame"):return
	gate.end_session()
	sim.hit_player(p,p.maxhp+200.,p.p,.2)
	_publish_frame(false)
	if not _qa_visual_check(state=="defeated" and ui.defeat_panel.visible,"authoritative defeat UI"):return
	if not _qa_visual_check(await _qa_visual_shot("09-result"),"result frame"):return
	_qa_note("done");_quit_game()

# Real retail rendering from a late checkpoint created by an independent,
# entirely normal 60 Hz simulation. Explicit fixture, not a 20-minute human run.
func _qa_release_late()->void:
	if not _qa_visual_check(DisplayServer.get_name()!="headless" and _qa_visual_button("Продолжить") and state=="run","late continue uses ordinary button"):return
	var elapsed:float=sim.t
	if not _qa_visual_check(elapsed>=600. and sim.lv>=15,"restored actual prior progression"):return
	var key:=InputEventKey.new();key.physical_keycode=KEY_D;key.keycode=KEY_D;key.pressed=true
	Input.parse_input_event(key)
	var frame_us:Array=[];var last:=Time.get_ticks_usec();var stop:=Time.get_ticks_msec()+41000;var max_mobs:=0;var shot_card:=false
	while state=="run" and sim.t-elapsed<15. and Time.get_ticks_msec()<stop:
		await get_tree().process_frame
		var now:=Time.get_ticks_usec()
		if sim.t-elapsed>2.:frame_us.append(now-last)
		last=now
		max_mobs=maxi(max_mobs,sim.mobs.size())
		if sim.selection_pending() and ui.cards.visible and ui.slots[0].visible and gate.permits_selection():
			if not shot_card:
				shot_card=await _qa_visual_shot("late-offer");last=Time.get_ticks_usec()
			ui.slots[0].pressed.emit()
	key.pressed=false;Input.parse_input_event(key)
	if not _qa_visual_check(state=="run" and sim.t-elapsed>=15. and max_mobs>=8 and frame_us.size()>100,"late normal live ticks and actual visible load"):return
	if not _qa_visual_check(await _qa_visual_shot("late-battle"),"late loaded battle render"):return
	frame_us.sort()
	var total:=0.
	for n in frame_us:total+=n
	print("R6 LATE REAL RENDER: from_s=",elapsed," to_s=",sim.t," level=",sim.lv," peak_actual_mobs=",max_mobs," frames=",frame_us.size()," mean_frame_ms=",total/float(frame_us.size())/1000.," p95_frame_ms=",float(frame_us[int((frame_us.size()-1)*.95)])/1000.)
	_qa_note("done");_quit_game()