extends SceneTree
const S=preload("res://src/simulation.gd")
const P=preload("res://src/hero_power.gd")
const K=preload("res://src/loadouts.gd")
const U=preload("res://src/upgrades.gd")
const M=preload("res://src/motion_model.gd")
const W=preload("res://src/wire.gd")
const A=preload("res://art/arena_art.gd")
const UI=preload("res://src/interface.gd")
const Sound=preload("res://src/sfx.gd")
var fail:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:fail+=1;printerr("FAIL "+what)
func _initialize()->void:call_deferred("test")
func mob(s,at:Vector2,hp:float=10000.)->int:
	s.spawn(at,0)
	var id:int=s.mobs.keys().back()
	s.mobs[id].p=at;s.mobs[id].hp=hp;s.mobs[id].max=hp
	return id
func targets()->void:
	var s:=S.new();s.add_player(1,5,0,2);s.add_player(2,7,1,0)
	var p:Dictionary=s.players[1]
	p.p=Vector2.ZERO;s.players[2].p=Vector2(12.,0.);p.form_mask=4
	p.hero={"auto":true,"fire":true,"cd":0.}
	P.theatre(s,p,1,.1)
	check(not p.hero.has("copies"),"Saya auto never drops trap with no nearby enemy")
	var a:=mob(s,Vector2(210,-110));var b:=mob(s,Vector2(215,130))
	p.hero.cd=0.;P.theatre(s,p,1,.1)
	var copies:Array=p.hero.get("copies",[])
	check(copies.size()==2,"Saya two actual placements")
	if copies.size()==2:
		check(Vector2(copies[0]).distance_to(Vector2(copies[1]))>=1.5*K.radius(5,2),"Saya separated distant clusters")
		check(Vector2(copies[0]).distance_to(s.mobs[a].p)<.1 or Vector2(copies[0]).distance_to(s.mobs[b].p)<.1,"Saya center on real enemy not owner's feet")
		check(Vector2(copies[1]).distance_to(s.mobs[a].p)<.1 or Vector2(copies[1]).distance_to(s.mobs[b].p)<.1,"Saya second center on distinct enemy")
		var middle:=mob(s,Vector2(copies[0]).lerp(copies[1],.5))
		p.hero.stage=.01;P.theatre(s,p,1,.1)
		check(float(s.mobs[middle].hp)<10000.,"Saya form corridor damages between centers")
	s=S.new();s.add_player(1,2,0,0);s.add_player(2,7,1,0)
	p=s.players[1];p.form_mask=4;p.hero={"auto":true,"fire":true,"cd":0.}
	a=mob(s,Vector2(190,-118));b=mob(s,Vector2(190,118))
	P.gravity(s,p,1,.1)
	var wells:Array=p.hero.get("wells",[])
	check(wells.size()==2,"Mara two wells")
	if wells.size()==2:
		check(Vector2(wells[0]).distance_to(wells[1])>=1.5*K.radius(2,0),"Mara separated wells")
		var middle:=mob(s,Vector2(wells[0]).lerp(wells[1],.5))
		p.hero.tick=0.;P.gravity(s,p,1,.1)
		check(float(s.mobs[middle].hp)<10000.,"Mara live corridor hits midpoint")
		check(s.hero_fx.any(func(e):return e.kind=="line" and int(e.k)==2),"Mara corridor visible during active cycle")
	s=S.new();s.add_player(1,0,0,0);s.add_player(2,7,1,0)
	p=s.players[1];p.form_mask=4;p.hero={"auto":true,"fire":true,"attack_cd":0.}
	a=mob(s,Vector2(180,0))
	P.ward(s,p,1,.1)
	check(float(s.mobs[a].hp)<10000.,"Nema offensive link reaches threat instead of overlapping allied shield")
	check(p.hero.has("link_post") and Vector2(p.hero.link_post).distance_to(s.mobs[a].p)<.1,"Nema link uses enemy-aware endpoint")
func progression()->void:
	var s:=S.new();s.add_player(1,1,0,0);var p:Dictionary=s.players[1]
	var original:=U.signature_cycle(1,0,0,p.ranks);var early:=U.radius_scale(p.ranks)
	p.ranks[5]=7
	check(is_equal_approx(original,U.signature_cycle(1,0,0,p.ranks)) and U.cadence(p.ranks)>1.,"secondary cadence distinct from main frequency")
	p.ranks[13]=3
	check(U.signature_cycle(1,0,0,p.ranks)<original,"real primary cooldown upgrade")
	p.ranks[U.RADIUS_CARD]=10;var radius10:=U.radius_scale(p.ranks)
	p.ranks[U.RADIUS_CARD]=50
	check(U.radius_scale(p.ranks)>radius10 and radius10>early,"radius growth continues past old cap")
	p.ranks[15]=12
	var ids:Array=[]
	for i in 12:ids.append(mob(s,Vector2(80.+i*35.,0.)))
	P.frost_chain(s,p,Vector2.ZERO,int(ids[0]),1.)
	var hits:=0
	for id in ids:
		if float(s.mobs[id].hp)<10000.:hits+=1
	check(hits==12,"Rin high rank chain jumps across 12 distinct enemies")
func latency()->void:
	# Roundtrip 180ms at 60Hz, six ticks in each direction (200ms quantized,
	# with alternate 5/6 tick legs averaging 183ms). Snapshot rate 15Hz.
	var dt:=1./60.
	var speed:=180.
	var initial={"p":Vector2.ZERO,"travel_v":Vector2.ZERO,"move_dir":Vector2.RIGHT}
	var host:Dictionary=initial.duplicate()
	var predicted:Dictionary=initial.duplicate()
	var server_frames:Array=[];var inputs:Array=[];var pending:Array=[]
	var last_move:=Vector2.ZERO;var ack:=-1
	var baseline:=Vector2.ZERO
	var first_pred:=-1;var first_baseline:=-1
	var max_error:=0.
	for tick in 240:
		var move:=Vector2.RIGHT if tick<90 else (Vector2.DOWN if tick<160 else Vector2.ZERO)
		var sample:={"seq":tick,"move":move,"dt":dt}
		pending.append(sample)
		if pending.size()>36:pending.pop_front()
		predicted=M.advance(predicted,move,speed,dt)
		if tick%2==0:inputs.append({"arrival":tick+5+(tick/2)%2,"sample":sample})
		while not inputs.is_empty() and int(inputs[0].arrival)<=tick:
			var received:Dictionary=inputs.pop_front().sample
			last_move=received.move;ack=int(received.seq)
		host=M.advance(host,last_move,speed,dt)
		if tick%4==0:server_frames.append({"arrival":tick+6-(tick/4)%2,"state":host.duplicate(),"ack":ack})
		while not server_frames.is_empty() and int(server_frames[0].arrival)<=tick:
			var f:Dictionary=server_frames.pop_front()
			baseline=f.state.p
			while not pending.is_empty() and int(pending[0].seq)<=int(f.ack):pending.pop_front()
			var previous:=Vector2(predicted.p)
			predicted=M.replay(f.state,pending,int(f.ack),speed)
			max_error=maxf(max_error,previous.distance_to(predicted.p))
		if first_pred<0 and Vector2(predicted.p).length()>.1:first_pred=tick
		if first_baseline<0 and baseline.length()>.1:first_baseline=tick
	print("LATENCY modeled RTT≈180ms: predicted first movement ",first_pred*dt*1000.,"ms; snapshot-only ",first_baseline*dt*1000.,"ms; max rebase ",max_error,"px; final error ",Vector2(predicted.p).distance_to(host.p),"px")
	check(first_pred<=1 and first_baseline>=9,"prediction responds before roundtrip")
	check(max_error<45.,"bounded client correction with 180ms RTT")
	check(Vector2(predicted.p).distance_to(host.p)<1.,"prediction converges after movement stop")
	var initial_v:=M.velocity(Vector2.ZERO,Vector2.RIGHT,speed,dt)
	check(initial_v.length()>0. and initial_v.length()<speed,"acceleration not instantly full speed")
	check(absf(M.direction(Vector2.RIGHT,Vector2.LEFT,dt).angle())<PI*.2,"turn angle bounded per physics tick")
func presentation()->void:
	var s:=S.new();s.add_player(1,0,0,0);s.add_player(2,7,1,0)
	var damaged:=mob(s,Vector2(40,0),1000.);s.mobs[damaged].hp=996.
	var full:=mob(s,Vector2(-120,0),1000.)
	var dead:=mob(s,Vector2(0,100),1.)
	s.damage(dead,15.,Vector2.ZERO,true)
	var f:=W.unpack(W.pack(s.frame(),1))
	check(not f.is_empty() and f.damage_events.size()==1,"damage event packed")
	if f.damage_events.size()==1:
		var e:Dictionary=f.damage_events[0]
		check(bool(e.crit) and is_equal_approx(float(e.amount),15.) and Vector2(e.p).distance_to(Vector2(0,100))<.2,"crit, amount and lethal-hit position survive wire")
	var nearfull:=false
	for i in range(0,f.mobs.size()-2,3):
		if int(f.mobs[i+1].x)==damaged:nearfull=f.mobs[i+2].x<.9999
	check(nearfull,"254/255 HP survives quantization")
	var art:=A.new();root.add_child(art);art.set_frame(f,1)
	art._select_hp_bars(f.mobs)
	check(art._hp_bar_ids.has(damaged) and not art._hp_bar_ids.has(full),"bar appears only on damaged mob, including 254/255")
	art.set_frame(f,1)
	check(art._damage_notes.size()==1,"repeated snapshot does not duplicate damage popup")
	art.queue_free()
	var ui:=UI.new();ui.ready_players=s.players;ui.ready_myid=1
	s.players[2].pending=1
	check(ui.readiness({"phase":"upgrade","blockers":[]})==[true,false],"upgrade wait readiness")
	check(ui.readiness({"phase":"paused","blockers":[{"peer":1}]})==[false,true],"pause wait readiness")
	ui.free()
	var sound:=Sound.new();root.add_child(sound);sound.audit_dry_run=true
	sound.blocked=true;sound.nudge()
	check(int(sound.heard.get("partner_nudge",0))==1,"nudge remains audible to paused/minimized peer through UI channel")
	sound.nudge()
	check(int(sound.heard.get("partner_nudge",0))==1,"nudge audio has local rate limit")
	sound.queue_free()
func test()->void:
	targets();progression();latency();presentation()
	print("R12 GAMEPLAY checks=",checks," FAIL=",fail)
	quit(1 if fail else 0)
