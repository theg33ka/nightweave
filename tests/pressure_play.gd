extends SceneTree
# Black-box playthrough of the shipping simulation, using ordinary auto attacks
# and random legal upgrades. No stat injections, forced spawns or removed HP.
const Sim=preload("res://src/simulation.gd")
func _initialize()->void:
	var args=OS.get_cmdline_user_args()
	var name:String=args[0] if args.size()>0 else "idle"
	var roles:String=args[1] if args.size()>1 else "01"
	var seed_i:int=int(args[2]) if args.size()>2 else 71
	var sec:int=int(args[3]) if args.size()>3 else 310
	var hz:int=int(args[4]) if args.size()>4 else 60
	var slots:String=args[5] if args.size()>5 else "00"
	var s=Sim.new()
	s.seed_value=seed_i
	s.rng.seed=seed_i
	var dt:=1.0/float(hz)
	var active:=name in ["kite","build","walk","dodge"]
	var prev_down:={}
	for j in range(roles.length()):
		var id:int=1+j
		s.add_player(id,int(roles[j]),j,int(slots[j]) if j<slots.length() else 0)
		s.set_autoup(id,name not in ["build","dodge"])
		prev_down[id]=false
	var first_dmg:=-1.
	var first_down:=-1.
	var downs:=0
	var peak:=0
	var early_hit:=0
	var late_hit:=0
	var late_down:=0
	var hazard_peak:=0
	var seen:=0
	var hp_min:=1.
	var previous_hits:=0
	var both_down:=false
	var spans:=[]
	var start:=Time.get_ticks_msec()
	for n in range(sec*hz):
		for id in s.players:
			var movement:=Vector2.from_angle(0.42*s.t+0.07*float(id-1)) if active else Vector2.ZERO
			if name=="dodge":movement=dodge(s,s.players[id],movement)
			if name=="walk" and fmod(s.t,10.)>=6.5:movement=Vector2.ZERO
			s.set_input(id,movement,Vector2.RIGHT,true,false)
		s.step(dt)
		# Deliberate build: use only offered cards and valid form choices. Front
		# player prioritises guard/orbits/sustain; partner chains and area damage.
		if name in ["build","dodge"]:
			for id in s.players:
				var p:Dictionary=s.players[id]
				while not p.evolve.is_empty():s.choose_form(id,p.evolve[0])
				var preference:Array=[26,18,0,5,20,7,17,2,12,14,24] if id==1 else [26,5,0,8,2,19,21,4,12,13,14]
				while p.pending>0 and not p.cards.is_empty():
					var pick:int=p.cards[0]
					for chosen in preference:
						if p.cards.has(chosen):
							pick=chosen
							break
					s.choose(id,pick)
		var total_hits:int=int(s.sound_cues[2])
		var delta_hits:=total_hits-previous_hits
		previous_hits=total_hits
		if delta_hits>0 and first_dmg<0:first_dmg=s.t
		if s.t<45:early_hit+=delta_hits
		if s.t>=180 and s.t<=300:late_hit+=delta_hits
		var all_down:=true
		for id in s.players:
			var p:Dictionary=s.players[id]
			var down:bool=p.down>0
			all_down=all_down and down
			if down and not prev_down[id]:
				downs+=1
				if s.t>=180 and s.t<=300:late_down+=1
				if first_down<0:first_down=s.t
			prev_down[id]=down
			hp_min=minf(hp_min,float(p.hp)/float(p.maxhp))
		both_down=both_down or all_down
		peak=maxi(peak,s.mobs.size())
		hazard_peak=maxi(hazard_peak,s.hazards.size())
		if n%hz==0:
			for m in s.mobs.values():seen=seen|(1<<int(m.k))
		if (n+1)%(60*hz)==0:spans.append([int(round(s.t)),s.lv,s.kills,total_hits,downs,s.mobs.size()])
		if s.defeated:break
	print(JSON.stringify({"style":name,"roles":roles,"slots":slots,"seed":seed_i,"duration":snappedf(s.t,.1),"defeat":s.defeated,"hz":hz,"first_hit":snappedf(first_dmg,.1),"first_down":snappedf(first_down,.1),"downs":downs,"early_hit":early_hit,"late_hit":late_hit,"late_down":late_down,"wipe":both_down,"hp_min_pct":roundi(100.*hp_min),"peak":peak,"hazards_peak":hazard_peak,"mob_mask":seen,"minutes":spans,"ms":Time.get_ticks_msec()-start}))
	quit(0 if peak<=116 and hazard_peak<=10 else 1)


# Only react to already painted rings. No access to future spawns, rolls, targets
# or cooldowns. Evaluate plausible stick directions against the visible fuses.
func dodge(s,p:Dictionary,cruise:Vector2)->Vector2:
	if s.hazards.is_empty() or p.down>0:return cruise
	var speed:=float(Sim.Heroes.HEROES[p.role].speed)+45.*(1.-exp(-int(p.ranks[6])*.2))
	var best:=cruise
	var top:float=-INF
	for a in [0.,-.50,.50,-1.05,1.05,-1.65,1.65,PI]:
		var d:=cruise.rotated(float(a));var score:float=0.-absf(float(a))*4.
		for h in s.hazards:
			var remain:=maxf(.04,1.55-float(h.age))
			var future:=Vector2(p.p)+d*speed*remain
			var miss:=future.distance_to(Vector2(h.p))-float(h.r)-13.
			score+=minf(0.,miss)
		if score>top:top=score;best=d
	return best
