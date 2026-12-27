extends SceneTree
const S=preload("res://src/simulation.gd")
const W=preload("res://src/wire.gd")
const Sound=preload("res://src/sfx.gd")
const P=preload("res://src/hero_power.gd")
var good:=0
var bad:=0
func check(ok:bool,what:String)->void:
	if ok:good+=1
	else:bad+=1;printerr("FAIL "+what)
func packet(s,id:int=1)->Dictionary:return W.unpack(W.pack(s.frame(),id))
func _initialize()->void:call_deferred("test")
func test()->void:
	var audio:=Sound.new();root.add_child(audio);await process_frame
	audio.audit_dry_run=true
	for cue in ["cast_ward","cast_tide","cast_frost","cast_gravity","cast_veil","cast_comet","vega_charge","vega_impact","critical_hit","partner_nudge"]:
		check(audio.real_loaded.get(cue,0)==Sound.REAL_SAMPLES[cue].size() and not audio.bank[cue].is_empty(),"reviewed pool "+cue)
	check(audio.bank.cast_frost.size()==6 and audio.bank.cast_frost[0].get_length()<.7,"six single lightning takes instead of audition sequence")
	check(audio.bank.mara_impact[0].get_length()>1.1 and audio.bank.mara_impact[0].get_length()<1.6,"extended reviewed Mara tail")
	var s=S.new();s.add_player(1,1,0,0);s.add_player(2,7,1,0);s.t=10.
	var v:Dictionary=s.players[2];v.p=Vector2(0,0);s.players[1].p=Vector2(0,0)
	s.spawn(Vector2(100,0),7,0.);var mid:int=s.mobs.keys().back();s.mobs[mid].p=Vector2(100,0);s.mobs[mid].hp=1000.
	audio.fresh(packet(s))
	# Actual charge and release by partner, not listener role. A real hit's
	# target kind 7 (stone) must not override its source-role 7 (Vega).
	v.hero.star_cd=0.;s.t+=.10;P.advance(s,v,2,.10,Vector2.RIGHT,{"auto":false,"fire":true})
	var f:=packet(s);check(f.players[2].attached_fx.has("star") and int(v.get("cast_serial",0))==0,"actual Vega charge precedes hit")
	audio.observe(f,1)
	check(audio.requested.get("vega_charge",0)==1 and audio.requested.get("cast_comet",0)==0,"remote charge distinct from fire")
	s.t+=.40;P.advance(s,v,2,.40,Vector2.RIGHT,{"auto":false,"fire":true})
	f=packet(s);check(f.damage_events.size()>0 and int(f.damage_events[0].source)==7 and int(f.damage_events[0].kind)==7,"actual beam source and mob kind survive wire")
	audio.observe(f,1)
	check(audio.requested.get("cast_comet",0)==1 and audio.requested.get("vega_impact",0)==1 and audio.requested.get("creature_guardian",0)==0 and audio.requested.get("blunt_impact",0)==0,"beam report and contact independent, no blunt")
	var old:=audio.requested.duplicate();audio.observe(f,1);s.t+=.1;audio.observe(packet(s),1)
	check(audio.requested==old,"duplicate packet and retained hit silent")
	# Critical and death flags independent of the actual target/source.
	audio.halt();audio.fresh(packet(s));old=audio.requested.duplicate()
	s.t+=.12;s.primary_hit(2,mid,2000.,Vector2.ZERO,true);f=packet(s)
	var last:Dictionary=f.damage_events.back()
	check(bool(last.crit) and bool(last.dead) and int(last.kind)==7 and int(last.source)==7,"crit, death, target, role roundtrip independent")
	audio.observe(f,1)
	check(audio.requested.get("vega_impact",0)==old.get("vega_impact",0)+1 and audio.requested.get("critical_hit",0)==old.get("critical_hit",0)+1 and audio.requested.get("crumble",0)==old.get("crumble",0)+1,"actual crit and death receive approved cues")
	# Generic armor, Nema blunt and orbital blade are explicitly different.
	check(audio._impact_cue(7,-1)=="creature_guardian" and audio._impact_cue(0,0)=="blunt_impact" and audio._impact_cue(7,8)=="blade_impact","contact family uses source and kind")
	# Repeated well ticks never play per-tick impact/voice. Test actual damage
	# path with 10 retained events on consecutive authoritative snapshots.
	s=S.new();s.add_player(1,2,0,0);s.t=20.;s.spawn(Vector2(60,0),0,0.)
	mid=int(s.mobs.keys().back());s.mobs[mid].p=Vector2(60,0);s.mobs[mid].hp=1000.
	audio.halt();audio.fresh(packet(s));var n:=int(audio.heard.get("mara_impact",0));var nv:=int(audio.requested.get("creature_voice",0))
	for i in 10:
		s.t+=.20;s.primary_hit(1,mid,.2,Vector2.ZERO);audio.observe(packet(s),1)
	check(int(audio.heard.get("mara_impact",0))-n<=2 and int(audio.heard.get("mara_impact",0))>n,"gravity damage ticks bounded")
	check(audio.requested.get("creature_voice",0)==nv,"no creature hurt grunt per gravity tick")
	# Actual Nema shield consumption, not the main wave.
	s=S.new();s.add_player(1,0,0,0);s.t=30.;var p:Dictionary=s.players[1]
	P.advance(s,p,1,.20,Vector2.RIGHT,{"auto":false,"fire":false})
	audio.halt();audio.fresh(packet(s));old=audio.requested.duplicate()
	s.t+=.2;P.ward_pop(s,p,p.p,false);audio.observe(packet(s),1)
	check(audio.requested.get("nema_shield",0)==old.get("nema_shield",0)+1 and audio.requested.get("cast_ward",0)==old.get("cast_ward",0),"blocked hit shield separate")
	# Refresh, then consume and refresh within the same received interval.
	p.hero.guard_cd=0.;P.advance(s,p,1,.05,Vector2.RIGHT,{"auto":false,"fire":false})
	s.t+=.10;audio.halt();audio.fresh(packet(s));old=audio.requested.duplicate()
	s.t+=.10;P.ward_pop(s,p,p.p,false);p.hero.guard_cd=0.;P.advance(s,p,1,.05,Vector2.RIGHT,{"auto":false,"fire":false})
	f=packet(s);audio.observe(f,1)
	check(f.players[1].get("guard_serial",0)==2 and f.players[1].attached_fx.ward.size()==1 and audio.requested.get("nema_shield",0)==old.get("nema_shield",0)+1 and audio.requested.get("cast_ward",0)==old.get("cast_ward",0),"actual shield pop preserved when visible shield count unchanged")
	# Actual returning crest, exactly one quiet variation at leg 2.
	s=S.new();s.add_player(1,3,0,0);s.t=35.;p=s.players[1];p.hero.cd=0.
	audio.halt();audio.fresh(packet(s));old=audio.requested.duplicate()
	s.t+=.1;P.advance(s,p,1,.1,Vector2.RIGHT,{"auto":false,"fire":true});audio.observe(packet(s),1)
	for i in 12:
		s.t+=.1;P.advance(s,p,1,.1,Vector2.RIGHT,{"auto":false,"fire":false});audio.observe(packet(s),1)
	check(audio.requested.get("cast_tide",0)==old.get("cast_tide",0)+1 and audio.requested.get("tide_return",0)==old.get("tide_return",0)+1,"actual launch and return each emit once")
	# Actual Sai double sets then expires, even with no hit.
	s=S.new();s.add_player(1,5,0,0);s.t=40.;p=s.players[1];p.hero.cd=0.
	audio.halt();audio.fresh(packet(s));old=audio.requested.duplicate()
	s.t+=.1;P.advance(s,p,1,.1,Vector2.RIGHT,{"auto":false,"fire":true});audio.observe(packet(s),1)
	check(audio.requested.get("cast_veil",0)==old.get("cast_veil",0)+1 and audio.requested.get("sai_trigger",0)==old.get("sai_trigger",0),"trap placement separate from trigger")
	s.t+=1.2;P.advance(s,p,1,1.2,Vector2.RIGHT,{"auto":false,"fire":false});audio.observe(packet(s),1)
	check(audio.requested.get("sai_trigger",0)==old.get("sai_trigger",0)+1,"trap expiry sounds even without hits")
	# Enemy enters view silently (no fake injury). Actual hit emits hurt cue.
	s=S.new();s.add_player(1,3,0,0);s.t=45.;audio.halt();audio.fresh(packet(s));old=audio.requested.duplicate()
	s.spawn(Vector2(30,0),0,0.);mid=int(s.mobs.keys().back());s.mobs[mid].p=Vector2(30,0);s.mobs[mid].hp=1000.
	s.t+=.2;audio.observe(packet(s),1)
	check(audio.requested.get("creature_voice",0)==old.get("creature_voice",0),"no hurt vocal on approach")
	s.t+=.2;s.damage(mid,1.,Vector2.ZERO);audio.observe(packet(s),1)
	check(audio.requested.get("creature_voice",0)==old.get("creature_voice",0)+1,"actual wound vocal")
	audio.halt();audio.pause_gate({"phase":"paused"});n=int(audio.heard.get("partner_nudge",0));audio.nudge();audio.nudge()
	check(audio.heard.get("partner_nudge",0)==n+1,"approved waiting nudge bypasses pause exactly once")
	check(audio.background.keys().size()==2 and audio.background.has("wind") and audio.background.has("crickets"),"only approved ambience is loaded")
	print("R15 REVIEWED AUDIO ",good," PASS / ",bad," FAIL")
	quit(1 if bad>0 else 0)
