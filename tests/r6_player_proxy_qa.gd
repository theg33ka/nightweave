extends SceneTree
# Independent gameplay proxy: only current on-screen actor positions plus a
# fixed, imperfect movement reaction and ordinary offered card choices.
# Never injects stats, XP, enemies, health or time jumps.
const Sim=preload("res://src/simulation.gd")
var policy:="normal"
var movement:={}
func _initialize()->void:
	var a:=OS.get_cmdline_user_args()
	if not a.size() in [5,6]:quit(2);return
	policy=a[0]
	var roles:=a[1];var weapons:=a[2];var seed:=int(a[3]);var duration:=int(a[4])
	var checkpoint_dir:=a[5] if a.size()==6 else ""
	if not checkpoint_dir.is_empty() and not DirAccess.dir_exists_absolute(checkpoint_dir):quit(2);return
	if not policy in ["idle","casual","normal","expert"] or roles.length()!=weapons.length() or not roles.length() in [1,2]:quit(2);return
	var s:=Sim.new()
	s.seed_value=seed;s.rng.seed=seed
	for n in roles.length():
		s.add_player(n+1,int(roles[n]),n,int(weapons[n]));s.set_autoup(n+1,policy in ["idle","casual"])
		movement[n+1]=Vector2.ZERO
	var first_hit:=-1.;var hit_prev:=0;var kinds:=0;var peak:=0;var peak_h:=0;var samples:=[];var downs:=0;var was_down:={};var selected:={};var steps:=0
	var start:=Time.get_ticks_msec()
	for tick in duration*60:
		for id in s.players:
			var p:Dictionary=s.players[id]
			var cadence:=9 if policy=="expert" else 24
			if tick%cadence==0:
				movement[id]=decide(s,p,id)
			s.set_input(id,movement[id],Vector2.RIGHT,true,false)
			var down:bool=p.down>0
			if down and not bool(was_down.get(id,false)):downs+=1
			was_down[id]=down
			if not p.autoup:
				while not p.evolve.is_empty():s.choose_form(id,p.evolve[0])
				var guard:=0
				while p.pending>0 and not p.cards.is_empty() and guard<16:
					guard+=1
					var pick:=card_pick(p,id)
					var old:int=p.ranks[pick]
					s.choose(id,pick,p.offer_seq)
					if int(p.ranks[pick])<=old:break
					selected[pick]=int(selected.get(pick,0))+1
		if s.upgrade_waiting():push_error("Proxy blocked on legitimate card choices");quit(3);return
		s.step(1./60.)
		steps+=1
		var hits:int=s.sound_cues[2]
		if first_hit<0 and hits>hit_prev:first_hit=s.t
		hit_prev=hits
		peak=maxi(peak,s.mobs.size());peak_h=maxi(peak_h,s.hazards.size())
		if tick%60==0:
			for m in s.mobs.values():kinds=kinds|(1<<int(m.k))
		if (tick+1)%3600==0:
			var hps:Array=[]
			for p in s.players.values():hps.append(snappedf(float(p.hp)/float(p.maxhp),.001))
			samples.append([roundi(s.t),s.lv,s.kills,hits,s.mobs.size(),s.hazards.size(),downs,hps])
			if not checkpoint_dir.is_empty() and roles.length()==1 and not s.defeated and s.t>=600.:
				var cp:=s.checkpoint();cp.mode="solo"
				var f:=FileAccess.open(checkpoint_dir.path_join("proxy-late.watch"),FileAccess.WRITE)
				if f==null:quit(4);return
				f.store_var(cp,false);f.close()
		if s.defeated:break
	print("R6_PROXY "+JSON.stringify({"policy":policy,"roles":roles,"weapons":weapons,"seed":seed,"duration":snappedf(s.t,.1),"defeat":s.defeated,"first_hit":snappedf(first_hit,.1),"hits":hit_prev,"downs":downs,"types":kinds,"peak_mob":peak,"peak_hazards":peak_h,"level":s.lv,"kills":s.kills,"choices":selected,"minutes":samples,"ticks":steps,"sim_hz":60,"runtime_ms":Time.get_ticks_msec()-start}))
	quit(0 if peak<=116 and peak_h<=10 else 1)

func card_pick(p:Dictionary,id:int)->int:
	var prefer:Array=[7,18,0,20,2,17,5,21,6,12,25,24] if id==1 else [18,0,5,7,2,21,8,6,20,24,12,25]
	var top:=-999.;var best:int=p.cards[0]
	for i in p.cards.size():
		var c:int=p.cards[i]
		var rank:int=p.ranks[c]
		var pref:=prefer.find(c)
		var value:=4.0 if pref<0 else 12.-float(pref)*.45
		# Normal favors some variety; expert specializes on the stronger
		# already chosen mechanics. Both have only current card information.
		value+=minf(4.,float(rank)*.65) if policy=="expert" else maxf(0.,2.-float(rank)*.3)
		value+=float(p.card_rarity[i])*1.9
		if c==26:value+=9.
		if c==7 and p.hp<p.maxhp*.6:value+=5.
		if value>top:top=value;best=c
	return best

func decide(s,p:Dictionary,id:int)->Vector2:
	if policy=="idle" or p.down>0:return Vector2.ZERO
	var wander:=Vector2.from_angle(.085*s.t+float(id-1)*.08)
	if policy=="casual":return wander if fmod(s.t,10.)<6.7 else Vector2.ZERO
	var pos:Vector2=p.p
	var threat:Array=[]
	var loots:Array=[]
	var mate:=Vector2.ZERO;var has_mate:=false;var rescue:=false
	for peer in s.players:
		if peer!=id:
			mate=s.players[peer].p;has_mate=pos.distance_to(mate)<630.;rescue=s.players[peer].down>0
	for m in s.mobs.values():
		if pos.distance_squared_to(m.p)<360.*360.:threat.append(Vector2(m.p))
	for gem in s.gems.values():
		if pos.distance_squared_to(gem.p)<250.*250.:loots.append(Vector2(gem.p))
	var selection:=wander;var rating:=-INF
	var step_length:=45. if policy=="normal" else 75.
	for n in 9:
		var d:=wander.rotated((TAU/8.)*float(n)) if n<8 else Vector2.ZERO
		var score:=d.dot(wander)*1.5
		var next:=pos+d*step_length
		for m in threat:
			var gap:=next.distance_to(m)
			score-=maxf(0.,(96.-gap)/18.)
		for h in s.hazards:
			if pos.distance_squared_to(h.p)>360.*360.:continue
			var gap:=next.distance_to(h.p)
			score-=maxf(0.,(float(h.r)+18.-gap)/8.)*(1.4 if policy=="expert" else .9)
		var loot:=0.
		for g in loots:
			loot=maxf(loot,(pos.distance_to(g)-next.distance_to(g))/30.)
		score+=loot*1.6
		if has_mate:
			var distance:=next.distance_to(mate)
			score-=maxf(0.,distance-180.)/42.
			if rescue:score-=maxf(0.,distance-85.)/30.
		if score>rating:rating=score;selection=d
	# Normal is intentionally imperfect: occasionally stays on a readable lane
	# instead of steering at every upcoming hazard ring.
	if policy=="normal" and fmod(s.t,18.)>16.5:return wander
	return selection
