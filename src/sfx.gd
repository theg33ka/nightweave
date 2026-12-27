extends Node

# R7 receiver-local audio director. No gameplay authority, network fields or
# simulated extra attacks. Cues are actual snapshot edges, grouped and prioritised.
const SLOT_CUES := [
	["brace","rift","comet"],["shard","signal","veil"],["rift","rift","shard"],
	["surf","surf","rift"],["thorn","veil","thorn"],["veil","signal","thorn"],
	["signal","comet","signal"],["comet","shard","rift"]]
const CAST_CUES:=["cast_ward","cast_frost","cast_gravity","cast_tide","cast_thorn","cast_veil","cast_radio","cast_comet"]
# Actual body-art footwear: metal Nema, soft sole, heavy boot, thin marine
# shoe, actual narrow heel, covered robe, light boot, steady dark boot.
const STEP_CUES:=["step_iron","step_softsole","step_heavyboot","step_tideheel","step_heel","step_robe","step_lightboot","step_steadyboot"]
const STEP_DISTANCE:=[96.,84.,100.,87.,82.,98.,87.,94.]
# Authored local WAV assets cover actual combat events. Old authored cues are
# retained only for unavailable / unmatched UI, alarms, footsteps and effects.
const REAL_SAMPLES:Dictionary={
	"brace":["ref_blunt"],"shard":["rin_ice"],"rift":["r2_mara_a","r2_mara_b"],
	"surf":["r3_teira_wave_a","r3_teira_wave_b"],"thorn":["essa_thorn"],"veil":["r2_sai_set"],
	"signal":["luma_signal"],"comet":["vega_fire_a","vega_fire_b"],"cast":["r2_sword_swing_a","r2_sword_swing_b"],
	"cast_ward":["r3_nema_wave_a","r3_nema_wave_b"],
	"cast_frost":["r2_rin_a_take1","r2_rin_a_take2","r2_rin_a_take3","r2_rin_b_take1","r2_rin_b_take2","r2_rin_b_take3"],
	"cast_gravity":["r2_mara_a","r2_mara_b"],"cast_tide":["r3_teira_wave_a","r3_teira_wave_b"],"tide_return":["r3_teira_wave_a","r3_teira_wave_b"],
	"cast_thorn":["essa_thorn"],"cast_veil":["r2_sai_set"],"cast_radio":["luma_signal"],"cast_comet":["vega_fire_a","vega_fire_b"],
	"vega_charge":["vega_charge"],"vega_impact":["r2_vega_hit_a","r2_vega_hit_b"],"mara_impact":["mara_impact"],
	"rin_impact":["rin_ice"],"sai_trigger":["r2_sai_trigger"],"nema_shield":["nema_shield"],
	"blade_swing":["r2_sword_swing_a","r2_sword_swing_b"],"blade_impact":["r2_sword_contact"],"critical_hit":["r2_crit_a","r2_crit_b"],
	"creature":["hit_flesh"],"creature_guardian":["hit_armor"],"blunt_impact":["ref_blunt"],"creature_wisp":["hit_flesh"],"crumble":["mob_die"],
	"creature_voice":["mob_hurt_a","mob_hurt_b"],"hurt":["hero_hurt_a","hero_hurt_b"],
	"down":["hero_hurt_a","hero_hurt_b"],"effort":["hero_effort_a","hero_effort_b"],
	"step":["footstep"],"step_iron":["footstep"],"step_softsole":["footstep"],"step_heavyboot":["footstep"],
	"step_tideheel":["footstep"],"step_heel":["footstep"],"step_robe":["footstep"],"step_lightboot":["footstep"],"step_steadyboot":["footstep"],
	"shard_xp":["pickup"],"ui":["ui_click"],"ui_hover":["ui_click"],"ui_open":["ui_click"],"ui_close":["ui_click"],
	"partner_nudge":["r2_nudge_a","r2_nudge_b"],"level":["level"],"revive":["heal"],"heal":["heal"],"evolve":["level"],"milestone":["level"]
}
const DEFAULT_LEVELS:Dictionary={"master":1.0,"sfx":1.0,"voices":.90,"ambience":.80,"music":.83}
const LEVEL_KEYS=["master","sfx","voices","ambience","music"]
const VOICE_CUES=["hurt","down","effort","creature_voice","crumble"]
const BACKGROUND_FILES={"wind":"ambient_wind","crickets":"ambient_crickets"}
# trim dB, own retrigger gap, priority. Master mute owns all categories.
const MIX := {
	"brace":[-14.0,.20,2],"shard":[-13.0,.20,2],"rift":[-14.5,.32,2],"surf":[-14.5,.24,2],
	"thorn":[-14.0,.22,2],"veil":[-14.0,.23,2],"signal":[-14.5,.22,2],"comet":[-14.0,.22,2],
	"cast":[-12.0,.40,3],"cast_ward":[-10.0,.40,3],"cast_frost":[-9.5,.40,3],
	"cast_gravity":[-10.5,.62,3],"cast_tide":[-11.0,.50,3],"cast_thorn":[-11.5,.40,3],
	"cast_veil":[-11.0,.40,3],"cast_radio":[-11.0,.40,3],"cast_comet":[-10.5,.42,3],
	"creature":[-14.0,.38,2],"creature_guardian":[-13.0,.46,2],"creature_wisp":[-15.0,.40,2],"crumble":[-15.5,.65,2],"shard_xp":[-22.5,.70,1],
	"creature_voice":[-22.0,2.1,1],"effort":[-15.0,1.7,2],
	"hurt":[-8.5,.70,5],"down":[-7.5,1.15,8],"revive":[-9.5,1.1,7],
	"level":[-10.5,1.1,6],"elite":[-9.0,5.,6],"danger":[-7.8,1.02,7],"sickle":[-7.8,1.02,7],
	"step":[-26.0,.65,0],"step_iron":[-22.5,.57,0],"step_softsole":[-24.0,.52,0],
	"step_heavyboot":[-23.,.63,0],"step_tideheel":[-23.5,.54,0],"step_heel":[-23.,.54,0],
	"step_robe":[-24.5,.64,0],"step_lightboot":[-24.,.55,0],"step_steadyboot":[-23.5,.60,0],"reload":[-20.0,.48,1],"evolve":[-10.5,1.1,6],"milestone":[-11.0,2.,5],
	"ui":[-13.0,.12,3],"ui_hover":[-18.0,.30,0],"ui_open":[-15.5,.26,2],"ui_close":[-15.5,.26,2],
	"countdown":[-10.2,.22,7],"go":[-10.5,.25,7],
	"vega_charge":[-13.,.38,3],"vega_impact":[-10.,.52,3],"mara_impact":[-13.,1.45,2],
	"rin_impact":[-15.,.65,2],"tide_return":[-19.,.6,2],"sai_trigger":[-11.,.7,3],"nema_shield":[-10.,.45,4],
	"blunt_impact":[-14.,.52,2],"blade_swing":[-15.,.85,1],"blade_impact":[-13.,.52,2],"critical_hit":[-11.,.7,3],
	"partner_nudge":[-12.,.60,3],"heal":[-16.,1.3,1]}
const MIXBUS:= &"NW Mix"
const VOICE_CENTER:= &"NW Voices"
const VOICE_LEFT:= &"NW Voices L"
const VOICE_RIGHT:= &"NW Voices R"
const AMBIENCE_BUS:= &"NW Ambience"
const MUSIC_BUS:= &"NW Music"
const CENTER := &"NW Effects"
const LEFT := &"NW Effects L"
const RIGHT := &"NW Effects R"
const VOICES := 10
const COMBAT_VOICES:=5
const CRITICAL_VOICES:=3
const CASTS:=["cast","cast_ward","cast_frost","cast_gravity","cast_tide","cast_thorn","cast_veil","cast_radio","cast_comet"]
const UI_CUES:=["ui","ui_hover","ui_open","ui_close","countdown","go","partner_nudge"]
const MILESTONE_SECONDS:=300
var bank:Dictionary={}
var channels:Array[AudioStreamPlayer]=[]
var priorities:Array[int]=[]
var voice_until:Array[float]=[]
var base_db:Array[float]=[]
var voice_players:Array[AudioStreamPlayer]=[]
var voice_ends:Array[float]=[]
var voice_cooldown:Dictionary={}
var background:Dictionary={}
var real_loaded:Dictionary={}
var levels:Dictionary=DEFAULT_LEVELS.duplicate()
var soundscape_active:=false
var released:=false
var combat_intensity:=0.
var recent_combat:=0.
var combat_music:=false
var music_blend:=0.
var pause_gain:=1.
var creature_seen:Dictionary={}
var seen_damage:Dictionary={}
var variation:Dictionary={}
var heard:Dictionary={}
var requested:Dictionary={}
var dropped:Dictionary={}
var muted:=false:
	set(value):
		muted=value
		if value:_silence()
		_apply_volume()
var volume:=1.0:
	set(value):
		volume=clampf(value,0.0,1.0)
		levels["master"]=volume
		_apply_volume()
var previous:Dictionary={}
var cooldown_until:Dictionary={}
var group_until:Dictionary={}
var wall_until:Dictionary={}
var regular_recent:Array[float]=[]
var elite_ids:Dictionary={}
var urgent_ids:Dictionary={}
var next_threat_scan:=0.0
var step_travel:=0.0
var stamp:=0.
var density:=0.0
var close_mobs_live:=0
var xp_pending:=0.0
var kills_pending:=0
var blocked:=false
var countdown_last:=-1
var rng:=RandomNumberGenerator.new()
# Isolated test trace only. Production never enables this, never records a microphone.
var audit_dry_run:=false
var audit_events:Array=[]
var audit_enabled:=false
var max_regular_rolling:=0
var max_active:=0
var play_count:=0

static func normalize_levels(input:Variant)->Dictionary:
	var result:=DEFAULT_LEVELS.duplicate()
	if input is Dictionary:
		for key in LEVEL_KEYS:
			var value=input.get(key,result[key])
			if (value is float or value is int) and is_finite(float(value)):result[key]=clampf(float(value),0.,1.)
	return result
static func levels_from_config(cfg:ConfigFile)->Dictionary:
	var raw:Dictionary={}
	for key in LEVEL_KEYS:raw[key]=cfg.get_value("audio",key,DEFAULT_LEVELS[key])
	return normalize_levels(raw)
static func levels_to_config(cfg:ConfigFile,input:Dictionary)->void:
	var clean:=normalize_levels(input)
	for key in LEVEL_KEYS:cfg.set_value("audio",key,clean[key])

func set_levels(input:Dictionary)->void:
	levels=normalize_levels(input)
	volume=float(levels.master)
	_apply_volume()
func set_level(key:String,value:float)->void:
	if key not in LEVEL_KEYS or not is_finite(value):return
	levels[key]=clampf(value,0.,1.)
	if key=="master":volume=float(levels[key])
	_apply_volume()

func _load_wav(path:String)->AudioStreamWAV:
	if not ResourceLoader.exists(path):return null
	return load(path) as AudioStreamWAV

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	_ensure_buses()
	_apply_volume()
	for key in MIX:
		var pair:Array[AudioStreamWAV]=[]
		for sample in REAL_SAMPLES.get(key,[]):
			var stream:=_load_wav("res://assets/audio/reviewed/%s.wav"%sample)
			if stream!=null:pair.append(stream)
		if not pair.is_empty():real_loaded[key]=pair.size()
		elif not REAL_SAMPLES.has(key):
			# Legacy warning/countdown cues only; never substitute a rejected sound.
			for v in 3:
				var stream:=_load_wav("res://assets/audio/r7/%s_%d.wav"%[key,v])
				if stream!=null:pair.append(stream)
		bank[key]=pair
	for i in VOICES:
		var ch:=AudioStreamPlayer.new()
		ch.bus=CENTER
		add_child(ch);channels.append(ch);priorities.append(-1);voice_until.append(-100.);base_db.append(-80.)
	for i in 2:
		var ch:=AudioStreamPlayer.new();ch.bus=VOICE_CENTER
		add_child(ch);voice_players.append(ch);voice_ends.append(-100.)
	for key in BACKGROUND_FILES:
		var wave:=_load_wav("res://assets/audio/reviewed/%s.wav"%str(BACKGROUND_FILES[key]))
		if wave==null:continue
		var loop:=wave.duplicate() as AudioStreamWAV
		loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin=0;loop.loop_end=maxi(1,roundi(loop.get_length()*loop.mix_rate))
		var ch:=AudioStreamPlayer.new();ch.stream=loop
		ch.bus=AMBIENCE_BUS
		ch.volume_db=-80.;add_child(ch);background[key]=ch

func release_audio()->void:
	if released:return
	released=true
	# Explicit release while playback still has a live audio server; an
	# immediate quit with looping ambience otherwise retains WAV playback refs.
	halt()
	for ch in channels:
		if is_instance_valid(ch):ch.stream=null
	for ch in voice_players:
		if is_instance_valid(ch):ch.stream=null
	for ch in background.values():
		if is_instance_valid(ch):ch.stream=null

func _exit_tree()->void:
	for ch in channels:
		if is_instance_valid(ch):ch.stop();ch.stream=null
	for ch in voice_players:
		if is_instance_valid(ch):ch.stop();ch.stream=null
	for ch in background.values():
		if is_instance_valid(ch):ch.stop();ch.stream=null
	bank.clear();background.clear();channels.clear();voice_players.clear()

func _bus(name:StringName,send:StringName,pan:float=0.,limited:bool=false)->void:
	var idx:=AudioServer.get_bus_index(name)
	if idx<0:
		AudioServer.add_bus();idx=AudioServer.bus_count-1
		AudioServer.set_bus_name(idx,name)
		if limited:
			var limiter:=AudioEffectHardLimiter.new();limiter.ceiling_db=-2.
			AudioServer.add_bus_effect(idx,limiter)
		if absf(pan)>.001:
			var panner:=AudioEffectPanner.new();panner.pan=pan
			AudioServer.add_bus_effect(idx,panner)
	AudioServer.set_bus_send(idx,send)

func _ensure_buses()->void:
	# Buses send only toward earlier entries in AudioServer's topology;
	# keep a dedicated game master so no external system volume is touched.
	_bus(MIXBUS,&"Master",0.,true)
	_bus(CENTER,MIXBUS,0.,true)
	_bus(LEFT,CENTER,-.42);_bus(RIGHT,CENTER,.42)
	_bus(VOICE_CENTER,MIXBUS);_bus(VOICE_LEFT,VOICE_CENTER,-.42);_bus(VOICE_RIGHT,VOICE_CENTER,.42)
	_bus(AMBIENCE_BUS,MIXBUS);_bus(MUSIC_BUS,MIXBUS)

func _apply_volume()->void:
	var buses:Dictionary={"master":MIXBUS,"sfx":CENTER,"voices":VOICE_CENTER,"ambience":AMBIENCE_BUS,"music":MUSIC_BUS}
	for key in LEVEL_KEYS:
		var idx:=AudioServer.get_bus_index(buses[key])
		if idx<0:continue
		var value:=float(levels[key])
		AudioServer.set_bus_mute(idx,value<=0. or (key=="master" and muted))
		AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(.0001,value*value)))

func _route(cue:String,offset:Vector2)->StringName:
	if cue in VOICE_CUES:return VOICE_LEFT if offset.x< -80. else (VOICE_RIGHT if offset.x>80. else VOICE_CENTER)
	return LEFT if offset.x< -80. else (RIGHT if offset.x>80. else CENTER)

func _stop_voice()->void:
	for i in voice_players.size():
		voice_players[i].stop();voice_ends[i]=-100.
	voice_cooldown.clear()

func _quiet_effort(tag:String,offset:Vector2,trim:float)->bool:
	if float(levels.voices)<=0. or bank.get("effort",[]).is_empty():return _drop("voice_muted_or_missing")
	if stamp<float(voice_cooldown.get(tag,-100.)):return _drop("voice_cooldown")
	var index:=-1
	for i in voice_players.size():
		if voice_ends[i]<=stamp and (audit_dry_run or not voice_players[i].playing):index=i;break
	if index<0:return _drop("voice_budget")
	var ch:=voice_players[index]
	var pair:Array=bank.effort;var version:=int(variation.get("effort",0))%pair.size()
	variation["effort"]=version+1
	var pitch:=rng.randf_range(.96,1.05)
	var gain:=-8.+trim-clampf(offset.length()/600.,0.,1.)*10.
	voice_ends[index]=stamp+float(pair[version].get_length())/pitch
	voice_cooldown[tag]=stamp+1.7+.6*density
	if not audit_dry_run:
		ch.stop();ch.stream=pair[version];ch.bus=_route("effort",offset)
		ch.pitch_scale=pitch;ch.volume_db=gain;ch.play()
	heard["effort"]=int(heard.get("effort",0))+1
	return true

func _start_background()->void:
	if released or soundscape_active:return
	soundscape_active=true;combat_intensity=0.;recent_combat=0.;combat_music=false
	music_blend=0.;pause_gain=1.
	if audit_dry_run:return
	for key in BACKGROUND_FILES:
		if background.has(key):background[key].play()

func stop_soundscape()->void:_stop_background()

func _stop_background()->void:
	soundscape_active=false;combat_intensity=0.;recent_combat=0.;combat_music=false;music_blend=0.;pause_gain=1.
	for ch in background.values():ch.stop();ch.volume_db=-80.

func _level_background(key:String,amplitude:float)->void:
	if not background.has(key):return
	var ch:AudioStreamPlayer=background[key]
	ch.volume_db=linear_to_db(maxf(.0001,amplitude*pause_gain))

func advance_soundscape(dt:float)->void:
	if not soundscape_active:return
	dt=clampf(dt,0.,.25)
	pause_gain=move_toward(pause_gain,.20 if blocked else 1.,dt*2.)
	# Only reviewed wind and crickets; retain Music bus/settings but no
	# unapproved track. Let the environment recede gently during combat.
	if not audit_dry_run:
		for key in BACKGROUND_FILES:
			if background.has(key) and not background[key].playing:background[key].play()
	_level_background("wind",.74*(1.-.24*combat_intensity))
	_level_background("crickets",.58*(1.-.55*combat_intensity))


func _update_soundscape(f:Dictionary,listener:Vector2,dt:float)->void:
	var threats:=0.
	var ms:PackedVector2Array=f.get("mobs",PackedVector2Array())
	for i in range(0,ms.size()-2,3):
		var distance:=listener.distance_squared_to(ms[i])
		if distance<315.*315.:threats+=2.5 if int(ms[i+1].y)==3 else 1.
		elif distance<480.*480.:threats+=.24
	var damage:=0.
	for e in f.get("damage_events",[]):
		if float(e.born)>stamp-dt-.001 and listener.distance_squared_to(Vector2(e.p))<360.*360.:damage+=1.2 if bool(e.crit) else .7
	recent_combat=maxf(recent_combat*exp(-dt/2.5),clampf(damage/5.,0.,1.))
	var target:=clampf((threats-2.)/15.+recent_combat*.46,0.,1.)
	var pace:=3.4 if target>combat_intensity else .72
	combat_intensity=lerpf(combat_intensity,target,1.-exp(-dt*pace))
	combat_music=false;music_blend=0.

func _active(i:int,now:float)->bool:
	return voice_until[i]>now if audit_dry_run else channels[i].playing or voice_until[i]>now

func _stop_range(begin:int,end:int)->void:
	for i in range(begin,mini(end,channels.size())):
		channels[i].stop()
		voice_until[i]=-100.
		priorities[i]=-1

func _silence()->void:
	_stop_range(0,VOICES);_stop_voice()

func _stop_game()->void:
	_stop_range(0,COMBAT_VOICES+CRITICAL_VOICES);_stop_voice()
	previous={};elite_ids.clear();urgent_ids.clear();creature_seen.clear();seen_damage.clear();cooldown_until.clear();group_until.clear()
	regular_recent.clear();step_travel=0.;density=0.;close_mobs_live=0;xp_pending=0.;kills_pending=0

func halt()->void:
	_silence();_stop_game();_stop_background();wall_until.clear();blocked=false;countdown_last=-1

func fresh(f:Dictionary)->void:
	_start_background()
	previous=f;stamp=float(f.get("t",0.))
	_stop_range(0,COMBAT_VOICES+CRITICAL_VOICES);_stop_voice()
	cooldown_until.clear();group_until.clear();regular_recent.clear()
	elite_ids.clear();urgent_ids.clear();creature_seen.clear();seen_damage.clear()
	for e in f.get("damage_events",[]):seen_damage[int(e.id)]=stamp
	step_travel=0.;xp_pending=0.;kills_pending=0;close_mobs_live=0;next_threat_scan=stamp
	density=0.
	var ms:PackedVector2Array=f.get("mobs",PackedVector2Array())
	for i in range(0,ms.size()-2,3):
		if int(ms[i+1].y)==3:elite_ids[int(ms[i+1].x)]=true
		creature_seen[int(ms[i+1].x)]=true

func _drop(reason:String)->bool:
	dropped[reason]=int(dropped.get(reason,0))+1
	return false

func _group(cue:String)->String:
	if cue in CASTS:return "signature"
	if cue in ["brace","shard","rift","surf","thorn","veil","signal","comet"]:return "attack"
	if cue in ["creature","creature_guardian","creature_wisp","vega_impact","mara_impact","rin_impact","blade_impact","blunt_impact"]:return "impact"
	if cue=="crumble":return "monster_death"
	if cue=="sai_trigger" or cue=="nema_shield" or cue=="tide_return":return "hero_effect"
	if cue=="creature_voice":return "monster_voice"
	if cue in STEP_CUES or cue in ["shard_xp","step","reload"]:return "foley"
	if cue in ["danger","sickle"]:return "warning"
	return cue

func _group_gap(group:String)->float:
	match group:
		"signature":return .34+.24*density
		"attack":return .29+.27*density
		"impact":return .45+.60*density
		"critical_hit":return .65+.5*density
		"hero_effect":return .36+.26*density
		"foley":return .43+.60*density
		"warning":return 1.02
		"monster_voice":return 2.3
		"monster_death":return 1.4+.8*density
		_:return 0.

func _emit_cue(cue:String,tag:String="",offset:Vector2=Vector2.ZERO,trim:float=0.)->bool:
	if released:return false
	requested[cue]=int(requested.get(cue,0))+1
	if muted or volume<=0. or channels.is_empty() or not bank.has(cue):return _drop("muted_or_unavailable")
	var pair:Array=bank[cue]
	if pair.is_empty():return _drop("missing")
	var ui:bool=cue in UI_CUES
	if blocked and not ui:return _drop("paused")
	var distance:=offset.length()
	if distance>760.:return _drop("out_of_range")
	if float(levels.voices if cue in VOICE_CUES else levels.sfx)<=0.:return _drop("category_muted")
	if cue=="effort":return _quiet_effort(tag,offset,trim)
	var mix:Array=MIX[cue]
	var pri:=int(mix[2])
	var key:=cue+":"+tag
	var group:=_group(cue)
	var now:float=float(Time.get_ticks_msec())*.001 if ui else stamp
	var domain:Dictionary=wall_until if ui else cooldown_until
	if now<float(domain.get(key,-100.)):return _drop("cue_cooldown")
	if not ui and now<float(group_until.get(group,-100.)):return _drop("group_cooldown")
	if not ui and pri<5:
		if cue in STEP_CUES or cue=="step":
			# Quiet local walking is intentional; a crowded combat stream must
			# not turn each animated footfall into another foreground impact.
			if close_mobs_live>(3 if density>.7 else 9) or _critical_active():return _drop("crowd_foley")
		if pri<2 and now<float(group_until.get("background",-100.)):return _drop("background_cooldown")
		while not regular_recent.is_empty() and regular_recent[0]<=now-1.:
			regular_recent.pop_front()
		# High density reserves ears for meaningful cues: no more than 4 ordinary starts/second.
		var cap:=maxi(3,int(floorf(5.9-3.*density)))
		# A signature is more important than another ordinary hit. At speed, hold
		# one of the late rolling slots for the actual character identity.
		var limit:=cap-1 if density>.56 and pri<3 else cap
		if regular_recent.size()>=limit:return _drop("regular_budget")
	var begin:=COMBAT_VOICES+CRITICAL_VOICES if ui else (COMBAT_VOICES if pri>=5 else 0)
	var end:=VOICES if ui else (COMBAT_VOICES+CRITICAL_VOICES if pri>=5 else COMBAT_VOICES)
	if not ui and pri>=5:
		# One warning-only slot stays physically available even when both heroes
		# are down/hurt/evolving. Other high-priority events share two slots.
		if group=="warning":end=COMBAT_VOICES+1
		else:begin=COMBAT_VOICES+1
	var ix:=-1
	var lowest:=99
	for i in range(begin,end):
		if not _active(i,now):ix=i;break
		if (pri>=5 or ui) and priorities[i]<pri and priorities[i]<lowest:
			ix=i;lowest=priorities[i]
	if ix<0:return _drop("voice_budget")
	var ch:=channels[ix]
	var v:=int(variation.get(cue,0))%pair.size()
	variation[cue]=v+1
	var pitch:=rng.randf_range(.96,1.04) if not ui else rng.randf_range(.99,1.01)
	var gain:float=float(mix[0])+trim+rng.randf_range(-.9,0.)-clampf(distance/600.,0.,1.)*10.
	# New cleaned WAVs already have conservative peaks (unlike the louder
	# legacy synthesis), so compensate ONLY real samples without boosting UI.
	if real_loaded.has(cue):gain=minf(-2.,gain+8.)
	if not ui and pri<5:
		gain-=density*(4.0 if pri<2 else (1.7 if pri==2 else 1.15))
		if pri<2 and stamp>=600.:gain-=1.5
	base_db[ix]=gain
	voice_until[ix]=now+float(pair[v].get_length())/pitch
	priorities[ix]=pri
	if not audit_dry_run:
		ch.stop();ch.stream=pair[v];ch.bus=_route(cue,offset)
		ch.pitch_scale=pitch
		ch.volume_db=gain-(5. if pri<5 and not ui and _critical_active() else 0.)
		ch.play()
	domain[key]=now+float(mix[1])
	if not ui:
		group_until[group]=now+_group_gap(group)
		if pri<5:
			regular_recent.append(now)
			if pri<2:group_until["background"]=now+.32+.65*density
			max_regular_rolling=maxi(max_regular_rolling,regular_recent.size())
	heard[cue]=int(heard.get(cue,0))+1
	if cue in CASTS and cue!="cast":heard["cast"]=int(heard.get("cast",0))+1
	if cue=="sickle":heard["danger"]=int(heard.get("danger",0))+1
	if cue in STEP_CUES:heard["step"]=int(heard.get("step",0))+1
	play_count+=1
	var active:=0
	for i in channels.size():
		if _active(i,float(Time.get_ticks_msec())*.001 if i>=COMBAT_VOICES+CRITICAL_VOICES else stamp):active+=1
	max_active=maxi(max_active,active)
	if audit_enabled:audit_events.append([stamp,cue,pri,ix,v,gain,density,pitch,offset.x,offset.y])
	return true

func _critical_active()->bool:
	for i in range(COMBAT_VOICES,COMBAT_VOICES+CRITICAL_VOICES):
		if _active(i,stamp):return true
	return false

func _process(delta:float)->void:
	advance_soundscape(delta)
	if audit_dry_run or channels.size()!=VOICES:return
	# Brief tame duck of ongoing regular effects; never alters actual user volume.
	var duck:=_critical_active()
	for i in COMBAT_VOICES:
		if channels[i].playing:
			channels[i].volume_db=move_toward(channels[i].volume_db,base_db[i]-(5. if duck else 0.),delta*(80. if duck else 14.))

func ui_tick()->void:ui_select()
func ui_select()->void:_emit_cue("ui")
func ui_hover()->void:_emit_cue("ui_hover")
func ui_open()->void:_emit_cue("ui_open")
func ui_close()->void:_emit_cue("ui_close")
# A quiet wall-clock UI cue remains audible on the paused/minimized peer.
func nudge()->void:_emit_cue("partner_nudge","partner_nudge",Vector2.ZERO,-3.)

func countdown(status:Dictionary)->void:
	var phase:=str(status.get("phase","live"))
	if phase!="countdown":
		if phase=="live" and countdown_last==1:_emit_cue("go")
		countdown_last=-1
		return
	var sec:=int(status.get("seconds",0))
	if sec<1 or sec>5 or sec==countdown_last:return
	if countdown_last>0 and sec>countdown_last:
		# An actual fresh countdown can restart at five after a cancelled gate.
		countdown_last=-1
	countdown_last=sec
	_emit_cue("countdown",str(sec))

func pause_gate(status:Dictionary)->void:
	var was:=blocked
	blocked=str(status.get("phase","live"))!="live"
	if blocked and not was:_stop_game()
	if not blocked and was:previous={}
	countdown(status)

func _item(q:Array,cue:String,tag:String="",offset:Vector2=Vector2.ZERO,trim:float=0.)->void:
	q.append({"cue":cue,"tag":tag,"offset":offset,"trim":trim,"priority":int(MIX[cue][2])})

func _threats(f:Dictionary,listener:Vector2,q:Array)->void:
	if stamp<next_threat_scan:return
	next_threat_scan=stamp+.12
	var ms:PackedVector2Array=f.get("mobs",PackedVector2Array())
	var visible:Dictionary={}
	var threats:Dictionary={}
	var nearby:Dictionary={}
	var monster_voice:Variant=null
	for i in range(0,ms.size()-2,3):
		var kind:=int(ms[i+1].y)
		var eid:=int(ms[i+1].x)
		var offset:=ms[i]-listener
		if offset.length_squared()<290.*290.:
			nearby[eid]=true
			if not creature_seen.has(eid) and (monster_voice==null or offset.length_squared()<Vector2(monster_voice).length_squared()):monster_voice=offset
		if kind==6 and offset.length_squared()<220.*220. and (-offset).dot(Vector2.from_angle(ms[i+2].y))>=-16.:
			var token:="wing:"+str(eid);threats[token]=true
			if not urgent_ids.has(token):_item(q,"sickle","",offset)
		if kind!=3:continue
		if offset.length_squared()>620.*620.:continue
		visible[eid]=true
		if not elite_ids.has(eid):_item(q,"elite","",offset)
	elite_ids=visible
	creature_seen=nearby
	# Hurt voices are emitted only on actual damage, not enemy proximity.
	var hs:PackedVector2Array=f.get("hazards",PackedVector2Array())
	for i in range(0,hs.size()-1,2):
		var offset:=hs[i]-listener
		if hs[i+1].y<.16 and offset.length_squared()<185.*185.:
			var token:="ring:"+str(Vector2i(hs[i]/8.))
			threats[token]=true
			if not urgent_ids.has(token):_item(q,"danger","",offset)
	urgent_ids=threats

func _impact_cue(kind:int,source:int)->String:
	match source:
		0:return "blunt_impact"
		7:return "vega_impact"
		2:return "mara_impact"
		1:return "rin_impact"
		8:return "blade_impact"
	return "creature_guardian" if kind==7 else ("creature_wisp" if kind==8 else "creature")

func _mob_impact(f:Dictionary,prior:Dictionary,centre:Vector2,q:Array)->void:
	var best:=660.*660.
	var chosen:Dictionary={}
	for id in seen_damage.keys():
		if stamp-float(seen_damage[id])>1.5:seen_damage.erase(id)
	for e in f.get("damage_events",[]):
		var id:int=int(e.id)
		if seen_damage.has(id):continue
		seen_damage[id]=stamp
		# Don't replay old hits entering a different interest region.
		if stamp-float(e.get("born",stamp))>.42:continue
		var point:=Vector2(e.p);var dist:=point.distance_squared_to(centre)
		var src:=int(e.get("source",-1))
		if src!=7 and dist>360.*360.:continue
		var score:=dist*(.55 if src==7 else (.78 if bool(e.crit) else 1.))
		if score>=best:continue
		best=score;chosen=e
	if not chosen.is_empty():
		var offset:=Vector2(chosen.p)-centre
		var source:=int(chosen.get("source",-1));var target:=int(chosen.get("kind",0))
		# An illusion's explosion is already its own phase cue, not another
		# blunt impact. A beam always uses its beam contact, even on a guardian.
		if source!=5:_item(q,_impact_cue(target,source),"",offset,-1.5 if density>.7 else 0.)
		if bool(chosen.get("crit",false)):_item(q,"critical_hit","",offset,-2.)
		if source==8:_item(q,"blade_swing","",offset,-5.)
		if bool(chosen.get("dead",false)):_item(q,"crumble","",offset,-3.)
		elif source!=2 and source!=7:_item(q,"creature_voice","",offset,-8.)
		return
	# Only legacy/local fixtures without authoritative events use HP-delta.
	if f.has("damage_events"):return
	var ms:PackedVector2Array=f.get("mobs",PackedVector2Array())
	var old:PackedVector2Array=prior.get("mobs",PackedVector2Array())
	var hp:Dictionary={}
	for i in range(0,old.size()-2,3):hp[int(old[i+1].x)]=old[i+2].x
	best=360.*360.
	var focus:=Vector2.ZERO;var kind:=-1
	for i in range(0,ms.size()-2,3):
		var id:=int(ms[i+1].x);var dist:=centre.distance_squared_to(ms[i])
		if dist>=best or not hp.has(id) or ms[i+2].x>=float(hp[id])-.015:continue
		best=dist;focus=ms[i]-centre;kind=int(ms[i+1].y)
	if kind>=0:_item(q,_impact_cue(kind,-1),"",focus)


func observe(f:Dictionary,listener_id:int)->void:
	if released:return
	var now:=float(f.get("t",0.))
	if blocked:return
	if previous.is_empty() or now<stamp or now-stamp>1.5:
		fresh(f);return
	var team:Dictionary=f.get("players",{})
	if not team.has(listener_id):fresh(f);return
	if now==stamp:return # duplicate packet / render frame
	var before:Dictionary=previous.get("players",{})
	var centre:=Vector2(team[listener_id].p)
	var old_stamp:=stamp
	stamp=now
	var ms:PackedVector2Array=f.get("mobs",PackedVector2Array())
	var close_mobs:=0
	for i in range(0,ms.size()-2,3):
		if centre.distance_squared_to(ms[i])<480.*480.:close_mobs+=1
	close_mobs_live=close_mobs
	var dt:=maxf(0.,stamp-old_stamp)
	_update_soundscape(f,centre,dt)
	var crowd:=clampf((float(close_mobs)-7.)/38.,0.,1.)
	# Gradual local adaptation, not an abrupt ten-minute global volume drop.
	density=lerpf(density,maxf(crowd,clampf((stamp-420.)/210.,0.,.90)),1.-exp(-dt*3.0))
	var q:Array=[]
	if int(f.get("lv",1))>int(previous.get("lv",1)):
		xp_pending=0.;_item(q,"level")
	else:
		xp_pending+=maxf(0.,float(f.get("xp",0.))-float(previous.get("xp",0.)))
		if xp_pending>=maxf(1.,float(f.get("threshold",20.))*(.12 if density>.6 else .055)):
			xp_pending=0.;_item(q,"shard_xp")
	if int(stamp/MILESTONE_SECONDS)>int(old_stamp/MILESTONE_SECONDS):_item(q,"milestone")
	for id in team:
		if not before.has(id):continue
		var p:Dictionary=team[id];var old:Dictionary=before[id]
		var local:=int(id)==listener_id
		var tag:=str(id)
		var offset:=Vector2(p.p)-centre
		var trim:=0. if local else -4.5
		var was_down:=float(old.get("down",0.))>0.
		var down:=float(p.get("down",0.))>0.
		var role:=clampi(int(p.get("role",0)),0,7)
		var slot:=clampi(int(p.get("weapon",0)),0,2)
		if down and not was_down:_item(q,"down",tag,offset,trim)
		elif not down and was_down:_item(q,"revive",tag,offset,trim)
		elif float(p.get("hp",0.))<float(old.get("hp",0.))-.01:_item(q,"hurt",tag,offset,trim)
		if int(p.get("form_mask",0))!=int(old.get("form_mask",0)):_item(q,"evolve",tag,offset,trim)
		if down:continue
		var attached:Dictionary=p.get("attached_fx",{});var old_attached:Dictionary=old.get("attached_fx",{})
		if role==7 and attached.has("star") and not old_attached.has("star"):
			_item(q,"vega_charge",tag,offset,trim)
		var guard_changes:=0
		if role==0:
			# guard_pop and the main pulse share the historic cast counter.
			# Keep them separate even when shield restoration and consumption
			# happen between the same two received packets.
			guard_changes=maxi(0,int(p.get("guard_serial",0))-int(old.get("guard_serial",0))) if p.has("guard_serial") else maxi(0,old_attached.get("ward",[]).size()-attached.get("ward",[]).size())
			if guard_changes>0:_item(q,"nema_shield",tag,offset,trim)
		if role==3:
			# The attached crest carries the authoritative path leg. Sound the
			# actual return once, not every moving crest or every damaged mob.
			var return_at:Variant=null
			for wave in attached.get("tide",[]):
				if int(wave.get("leg",0))!=2:continue
				for old_wave in old_attached.get("tide",[]):
					if wave.get("born")==old_wave.get("born") and wave.get("slot")==old_wave.get("slot") and int(old_wave.get("leg",0))<2:
						if return_at==null or Vector2(wave.p).distance_squared_to(centre)<Vector2(return_at).distance_squared_to(centre):return_at=wave.p
						break
			if return_at is Vector2:_item(q,"tide_return",tag,Vector2(return_at)-centre,trim)
		if role==5 and not old_attached.get("decoys",[]).is_empty() and attached.get("decoys",[]).is_empty():
			var source_pos:=Vector2(old_attached.decoys[0].p)
			_item(q,"sai_trigger",tag,source_pos-centre,trim)
		if float(p.get("hp",0.))>float(old.get("hp",0.))+2.0 and not was_down:
			_item(q,"heal",tag,offset,trim-3.)
		if int(p.get("cast_serial",0))-int(old.get("cast_serial",0))>guard_changes:
			_item(q,str(CAST_CUES[role]),tag,offset,trim)
			_item(q,"effort",tag,offset,trim-1.)
		if local and p.get("moving",false):
			var moved:=Vector2(p.p).distance_to(Vector2(old.p))
			if moved<55.:step_travel+=moved
			var stride:float=float(STEP_DISTANCE[role])*(1.60 if density>.7 else 1.)
			if step_travel>=stride:
				step_travel=fmod(step_travel,stride)
				if close_mobs_live<=(3 if density>.7 else 9):_item(q,str(STEP_CUES[role]))
		elif local:step_travel=0.
	var kills_delta:=maxi(0,int(f.get("kills",0))-int(previous.get("kills",0)))
	kills_pending+=kills_delta
	# Authoritative hit/death metadata prevents a distant kill from drowning
	# out the listener's actual beam hit. Legacy fixtures retain coarse cue.
	if not f.has("damage_events") and (kills_pending>=(4 if density>.6 else 2) or int(f.get("elite_kills",0))>int(previous.get("elite_kills",0))):
		kills_pending=0;_item(q,"crumble")
	_mob_impact(f,previous,centre,q)
	_threats(f,centre,q)
	# Important cues first. Equally relevant events prefer local/nearer origin;
	# group cooldown then turns bursts/multi-hit/team events into a single audible gesture.
	q.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		if a.priority!=b.priority:return int(a.priority)>int(b.priority)
		return Vector2(a.offset).length_squared()<Vector2(b.offset).length_squared())
	for event in q:_emit_cue(str(event.cue),str(event.tag),Vector2(event.offset),float(event.trim))
	previous=f

