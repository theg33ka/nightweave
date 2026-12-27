extends SceneTree

const Sound=preload("res://src/sfx.gd")
const Sim=preload("res://src/simulation.gd")
const Wire=preload("res://src/wire.gd")
const Powers=preload("res://src/hero_power.gd")
var errors:PackedStringArray=[]
var count:=0
var sfx
func _initialize():call_deferred("test")
func check(ok:bool,desc:String)->void:
	count+=1
	if not ok:errors.append(desc)

func duo(role:int,slot:int):
	var s=Sim.new()
	s.rng.seed=177
	s.add_player(1,role,0,slot);s.add_player(2,7,1,1)
	s.set_input(2,Vector2.ZERO,Vector2.RIGHT,false,false)
	s.spawn(Vector2.ZERO,0)
	var m:Dictionary=s.mobs.values().back()
	m.p=Vector2(45.,0.);m.hp=10000.;m.max=10000.
	return s
func view(s):
	return Wire.unpack(Wire.pack(s.frame(),2))

func test():
	sfx=Sound.new();root.add_child(sfx)
	var cap:=AudioEffectCapture.new()
	cap.buffer_length=.7
	AudioServer.add_bus_effect(0,cap)
	for cue in sfx.MIX:
		var pair:Array=sfx.bank[cue]
		check(pair.size()>=2 and pair.size()<=3, "missing variants "+cue)
		if pair.size()>=2:check(pair[0].get_length()>.04 and pair[0].data!=pair[1].data,"bad PCM "+cue)
	check(sfx.channels.size()==10,"voice pool size")
	for role in 8:
		for slot in 3:
			var s=duo(role,slot)
			s.t=2.;sfx.halt();sfx.fresh(view(s))
			var cue:String=sfx.SLOT_CUES[role][slot]
			var n:=int(sfx.heard.get(cue,0))
			s.t+=.21;s.update_player(1,.21)
			var packet:Dictionary=view(s)
			check(int(packet.players[1].get("fired",-1))==1, "shot counter missing %s/%s"%[role,slot])
			sfx.observe(packet,2);sfx.observe(packet,2)
			check(int(sfx.heard.get(cue,0))==n+1,"real remote shot exactly once %s/%s"%[role,slot])
		var s=duo(role,0)
		s.t=3.;sfx.halt();sfx.fresh(view(s));var cue:String=sfx.CAST_CUES[role];var n:=int(sfx.heard.get(cue,0))
		var p:Dictionary=s.players[1]
		Powers.advance(s,p,1,1.3,Vector2.RIGHT,{"auto":true,"fire":false})
		if role==0:Powers.absorb(s,p,1)
		s.t+=.25
		sfx.observe(view(s),2)
		check(int(sfx.heard.get(cue,0))==n+1,"real signature specific sound %d"%role)
	var s=duo(0,0);s.t=10.;sfx.halt();sfx.fresh(view(s))
	var old:Dictionary=sfx.heard.duplicate()
	sfx.ui_tick()
	s.gain(maxf(2.,s.threshold()*.07));s.t+=.15;sfx.observe(view(s),2)
	s.gain(s.threshold());s.t+=.18;sfx.observe(view(s),2)
	sfx._silence()
	var p:Dictionary=s.players[2]
	s.hit_player(p,4.,p.p,.5);s.t+=.2;sfx.observe(view(s),2)
	s.hit_player(p,9999.,p.p,.5);s.t+=.2;sfx.observe(view(s),2)
	p.down=.001;s.update_player(2,.05);s.t+=.20;sfx.observe(view(s),2)
	sfx._silence()
	s.spawn(Vector2.ZERO,3)
	var e:Dictionary=s.mobs.values().back();e.p=p.p+Vector2(190,0)
	s.hazards.append({"p":p.p,"r":50.,"age":.01})
	s.t+=.2;sfx.observe(view(s),2)
	s.damage(int(s.mobs.keys()[0]),99999.,Vector2.ZERO)
	s.spawn(Vector2.ZERO,1);s.damage(int(s.mobs.keys().back()),99999.,Vector2.ZERO)
	s.t+=.4;sfx.observe(view(s),2)
	p.reloading=.31;p.moving=true;p.p+=Vector2.RIGHT*32.;s.t+=.2;sfx.observe(view(s),2)
	p.p+=Vector2.RIGHT*30.;s.t+=.2;sfx.observe(view(s),2)
	sfx._silence();p.evolve=[0,1,2];s.choose_form(2,0);s.t+=.2;sfx.observe(view(s),2)
	# Low priority step can be intentionally suppressed by a recent reload/attack.
	# Prove an actual quiet travel edge on its own rather than requiring spam.
	sfx.halt();p.moving=true;s.t+=.2;sfx.fresh(view(s))
	p.p+=Vector2.RIGHT*42.;s.t+=.34;sfx.observe(view(s),2)
	p.p+=Vector2.RIGHT*43.;s.t+=.34;sfx.observe(view(s),2)
	p.p+=Vector2.RIGHT*38.;s.t+=.30;sfx.observe(view(s),2)
	sfx.halt();p.reloading=0.;p.moving=false;s.t+=.2;sfx.fresh(view(s))
	p.reloading=.31;s.t+=.27;sfx.observe(view(s),2)
	for name in ["ui","shard_xp","level","hurt","down","revive","elite","danger","crumble","reload","evolve"]:
		check(int(sfx.heard.get(name,0))>int(old.get(name,0)),"event "+name)
	sfx.halt()
	var saved:Dictionary=sfx.heard.duplicate()
	sfx.observe(view(s),2)
	check(sfx.heard==saved,"no replay on resume/reconnect")
	sfx.muted=true;s.t+=.5;s.gain(1.);sfx.ui_tick();sfx.observe(view(s),2)
	check(sfx.heard==saved,"muted emits no cue")
	sfx.muted=false;sfx.observe(view(s),2);check(sfx.heard==saved,"unmute does not replay")
	sfx.halt()
	var warn=duo(0,0);warn.t=24.
	warn.spawn(Vector2.ZERO,4)
	var sickle:Dictionary=warn.mobs.values().back()
	sickle.p=warn.players[2].p+Vector2(100,0);sickle.f=PI;sickle.phase=0
	sfx.fresh(view(warn));var before_danger:=int(sfx.heard.get("danger",0))
	sickle.phase=1;warn.t+=.2;sfx.observe(view(warn),2);sfx.observe(view(warn),2)
	check(int(sfx.heard.get("danger",0))==before_danger+1,"actual braced Sicklewing emits one directional warning")
	warn.t+=.2;sfx.observe(view(warn),2)
	check(int(sfx.heard.get("danger",0))==before_danger+1,"braced warning respects global cooldown")
	# Same real pause status can be delivered many frames; countdown sounds only once.
	sfx.halt()
	var countdown_before:=int(sfx.heard.get("countdown",0))
	sfx.pause_gate({"phase":"countdown","seconds":5})
	for _i in 8:sfx.pause_gate({"phase":"countdown","seconds":5})
	check(int(sfx.heard.get("countdown",0))==countdown_before+1,"countdown repeated status is silent")
	for nsec in [4,3,2,1]:
		await create_timer(.24).timeout
		sfx.pause_gate({"phase":"countdown","seconds":nsec})
	check(int(sfx.heard.get("countdown",0))==countdown_before+5,"actual countdown distinct 5 4 3 2 1")
	var go_before:=int(sfx.heard.get("go",0))
	sfx.pause_gate({"phase":"live"});sfx.pause_gate({"phase":"live"})
	check(int(sfx.heard.get("go",0))==go_before+1,"resume cue once")
	sfx.halt();var hover_before:=int(sfx.heard.get("ui_hover",0))
	for _i in 60:sfx.ui_hover()
	check(int(sfx.heard.get("ui_hover",0))==hover_before+1,"hover flood globally debounced")
	sfx.halt()
	var late=duo(1,0);late.t=599.9;sfx.fresh(view(late));var milestone_before:=int(sfx.heard.get("milestone",0))
	late.t=600.1;sfx.observe(view(late),2);sfx.observe(view(late),2)
	check(int(sfx.heard.get("milestone",0))==milestone_before+1,"ten-minute milestone once on real forward state")
	sfx.halt();sfx.fresh(view(late));sfx.observe(view(late),2)
	check(int(sfx.heard.get("milestone",0))==milestone_before+1,"milestone is not replayed on reconnect")
	sfx.halt();sfx.stamp=625.;sfx.density=.91
	var accepted_before:int=sfx.play_count
	for kind in ["brace","shard","rift","signal","step","creature","crumble","shard_xp","cast_gravity","cast_frost"]:
		sfx._emit_cue(kind)
	check(sfx.play_count-accepted_before<=3,"dense regular event budget, role-cast reserve")
	var urgent_before:=int(sfx.heard.get("danger",0))
	sfx._emit_cue("danger")
	check(int(sfx.heard.get("danger",0))==urgent_before+1,"urgent warning never starved by crowded attack pool")
	# Eight real local body movements with unique physically authored shoe sets.
	# Movement-only fixture, no synthetic footsteps per frame or partner spam.
	for role in 8:
		var walk=Sim.new()
		walk.rng.seed=177;walk.add_player(1,role,0,0);walk.add_player(2,7,1,1)
		walk.t=15.;sfx.halt();sfx.fresh(Wire.unpack(Wire.pack(walk.frame(),1)))
		var footcue:String=sfx.STEP_CUES[role]
		var count_before:=int(sfx.heard.get(footcue,0))
		for _j in 12:
			walk.players[1].moving=true;walk.players[1].p+=Vector2(12.,0.)
			walk.players[2].moving=true;walk.players[2].p+=Vector2(12.,0.)
			walk.t+=.09;sfx.observe(Wire.unpack(Wire.pack(walk.frame(),1)),1)
		check(int(sfx.heard.get(footcue,0))==count_before+1,"distinct actual own movement footprint %d"%role)
		# Duplicate snapshots must not re-trigger foot motion.
		var frozen:Dictionary=sfx.heard.duplicate()
		for _j in 20:sfx.observe(Wire.unpack(Wire.pack(walk.frame(),1)),1)
		check(sfx.heard==frozen,"duplicate movement silent %d"%role)
	sfx.halt();sfx.stamp=25.;sfx.rng.seed=492
	await create_timer(.06).timeout
	cap.clear_buffer()
	for n in ["down","level","danger","elite","shard","brace","rift","signal","cast","step","comet"]:
		sfx._emit_cue(n)
	await create_timer(.39).timeout
	var frames:=cap.get_frames_available()
	var stereo:=cap.get_buffer(frames)
	var peak:=0.;var energy:=0.
	for v in stereo:
		peak=maxf(peak,maxf(absf(v.x),absf(v.y)));energy+=v.length_squared()*.5
	var rms:=sqrt(energy/maxi(1,frames))
	check(frames>1000 and peak>.01 and peak<.97,"runtime master peak %.3f frames %d"%[peak,frames])
	check(rms>.005,"runtime mix emits non-silent PCM")
	sfx.halt()
	var stopped:=true
	for ch in sfx.channels:stopped=stopped and not ch.playing
	check(stopped,"pause/leave stops active streams")
	print("Nightweave SFX: ",count," assertions, ", errors.size()," failures | capture ",frames," frames; peak ",snappedf(linear_to_db(peak),.1)," dBFS, RMS ",snappedf(linear_to_db(rms),.1)," dBFS | ",sfx.heard)
	for problem in errors:print("FAIL ",problem)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	sfx.queue_free()
	# Mixer drains the declick tail after stop(), on its own thread.
	await create_timer(.35).timeout
	quit(0 if errors.is_empty() else 1)

