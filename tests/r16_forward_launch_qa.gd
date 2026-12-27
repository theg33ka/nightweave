extends SceneTree
const S=preload("res://src/simulation.gd")
const P=preload("res://src/hero_power.gd")
const M=preload("res://src/motion_model.gd")
const H=preload("res://assets/heroes/hero_motion.gd")
const W=preload("res://src/wire.gd")
const A=preload("res://art/arena_art.gd")
var passes:=0
var fails:=0
func check(ok:bool,label:String)->void:
	if ok:passes+=1
	else:fails+=1;printerr("FAIL "+label)
func arena(role:int)->Variant:
	var s=S.new();s.first_wave=false;s.spawn_cd=999.;s.pack_cd=999.;s.elite_cd=999.;s.harvest_cd=999.;s.add_player(1,role,0,0);s.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,false);return s
func enemy(s,at:Vector2)->int:
	s.spawn(Vector2.ZERO,0,0.);var id:int=int(s.mobs.keys()[-1]);s.mobs[id].p=at;s.mobs[id].hp=100000.;s.mobs[id].max=100000.;s.mobs[id].speed=0.;return id
func _initialize()->void:call_deferred("test")
func test()->void:
	for role in 8:
		for sector in 8:
			var f:=M.sector_vector(sector)
			var turn:Dictionary={}
			for i in 4:
				var d:Dictionary={"role":role,"f":f,"move_dir":f,"moving":true,"cast_dir":-f,"action_age":0.,"cast_serial":i}
				check(H.prepare_pose(d,turn,i*.06)==sector and d.action_age==999.,"moving cast keeps body %d/%d"%[role,sector])
			var stopped:Dictionary={"role":role,"f":f,"moving":false,"cast_dir":-f,"action_age":.1,"cast_serial":3}
			check(H.prepare_pose(stopped,turn,.28)==sector and stopped.action_age==999.,"no delayed cast replay")
			if not M.directional_role(role):
				stopped.action_age=0.;stopped.cast_serial=4
				check(H.prepare_pose(stopped,turn,.35)==sector and stopped.get("render_cast_sector",-1)==sector,"aura holds facing")
	var s=arena(7);s.add_player(11,7,1,0)
	s.set_input(1,Vector2.RIGHT,Vector2.LEFT,false,false);s.set_input(11,Vector2.DOWN,Vector2.UP,false,false)
	for i in 20:s.step(1./60.)
	var starts:Dictionary={};var forwards:Dictionary={};var ids:Array=[]
	for id in [1,11]:
		var p:Dictionary=s.players[id];var f:=M.visible_forward(p);forwards[id]=f;starts[id]=Vector2(p.p)+f*M.PROJECTILE_MUZZLE_OFFSET
		var received:Dictionary=W.unpack(W.pack(s.frame(),11)).players[id]
		var rendered:=H.prepare_pose(received,{},s.t)
		check(M.sector_vector(rendered).dot(f)>.999,"snapshot body agrees with muzzle for player %d"%id)
		enemy(s,Vector2(p.p)-f*220.)
		var sid:int=s.shot(p.p,-f,1,10.,id,7,600.,260.);ids.append(sid)
		check(Vector2(s.shots[sid].p).distance_to(starts[id])<.001 and Vector2(s.shots[sid].v).normalized().dot(f)>.999,"actual forward launch")
	var turned:Dictionary={};var heading:Dictionary={ids[0]:forwards[1],ids[1]:forwards[11]}
	for tick in 15:
		for i in 2:
			var sid:int=ids[i]
			if not s.shots.has(sid):continue
			var shot:Dictionary=s.shots[sid];var v:=Vector2(shot.v).normalized();var prev:Vector2=heading[sid];var change:=absf(prev.angle_to(v))
			check(change<=S.HOMING_TURN_SPEED/60.+.001,"rate limited homing")
			if change>.001 and not turned.has(sid):
				turned[sid]=true;check(float(shot.travelled)-260./60.>=39.99,"first homing turn after 40 px")
			heading[sid]=v
		s.step(1./60.)
	check(turned.size()==2,"both projectiles eventually homed")
	# Joining peer receives no intermediate packets for ~250ms: first visible
	# frame still contains actual original muzzle origin/direction/40px path.
	var packet:PackedByteArray=W.pack(s.frame(),11);var snapshot:Dictionary=W.unpack(packet)
	var art:=A.new();root.add_child(art);art.set_frame(snapshot,11);await process_frame
	for e in snapshot.shot_launches:
		if not ids.has(e.id):continue
		var id:int=1 if e.id==ids[0] else 11
		check(Vector2(e.p).distance_to(starts[id])<.18 and Vector2(e.dir).dot(forwards[id])>.999 and absf(float(e.span)-40.)<.26,"delayed remote real launch path")
		check(absf(float(snapshot.t)-float(e.born)-.25)<.02,"delayed trace retained timestamp")
	check(snapshot.shot_launches.size()==2,"both delayed traces survive remote packet")
	art.free()
	for k in [0,2,3]:
		var p:Dictionary=s.players[1];var f:=M.visible_forward(p);var sid:int=s.shot(p.p,-f,k,10.,1,7,600.,260.)
		var shot:Dictionary=s.shots[sid];shot.travelled=80.;shot.home=0.;s.steer_projectile(shot,1.)
		check(Vector2(shot.v).normalized().dot(f)>.999,"non-homing remains straight")
	s=arena(7);var p:Dictionary=s.players[1];p.f=Vector2.RIGHT;p.move_dir=Vector2.RIGHT;p.moving=true
	var mid:=enemy(s,Vector2(p.p)+Vector2.LEFT*180.)
	P.advance(s,p,1,.25,Vector2.LEFT,{"auto":true});check(p.hero.has("star_pending"),"rear Vega target can still charge")
	var charge:Dictionary=s.frame().players[1].attached_fx.star;var axis:=Vector2(charge.dir)
	check(axis.dot(Vector2.LEFT)>.999 and absf(float(charge.focus_offset)-M.BEAM_FOCUS_OFFSET)<.01,"visible detached rear focus")
	s.mobs[mid].p=Vector2(p.p)+Vector2.RIGHT*180.
	P.advance(s,p,1,float(p.hero.star_pending.left)+.01,Vector2.RIGHT,{"auto":true})
	var line:Dictionary={}
	for e in s.hero_fx:
		if e.kind=="line" and int(e.k)==7:line=e;break
	check(not line.is_empty(),"Vega fired")
	if not line.is_empty():check(Vector2(line.a).distance_to(Vector2(p.p)+axis*M.BEAM_FOCUS_OFFSET)<.01 and (Vector2(line.b)-Vector2(line.a)).normalized().dot(axis)>.999 and Vector2(p.cast_dir).dot(axis)>.999,"beam originates at locked visible focus, no retarget")
	check(Vector2(p.f).dot(Vector2.RIGHT)>.999,"Vega doesn't rotate running torso")
	s=arena(3);p=s.players[1];p.f=Vector2.RIGHT;p.move_dir=Vector2.RIGHT;p.moving=true
	enemy(s,Vector2(p.p)+Vector2.LEFT*140.)
	P.advance(s,p,1,.23,Vector2.LEFT,{"auto":true})
	check(p.hero.has("waves") and not p.hero.waves.is_empty(),"Tide rear target retains attack cadence")
	if p.hero.has("waves") and not p.hero.waves.is_empty():check(Vector2(p.hero.waves[0].dir).dot(Vector2.RIGHT)>.999 and Vector2(p.hero.waves[0].p).x>Vector2(p.p).x,"Tide starts forwards")
	var returned:=false
	for i in 120:
		s.t+=1./60.;P.advance(s,p,1,1./60.,Vector2.LEFT,{"auto":false,"fire":false})
		for wave in s.frame().players[1].attached_fx.get("tide",[]):
			if int(wave.get("leg",0))==2:returned=true
	check(returned and p.hero.waves.is_empty(),"Tide returns and completes")
	print("R16 FORWARD %d PASS / %d FAIL"%[passes,fails]);quit(1 if fails else 0)
