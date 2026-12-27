extends SceneTree
# Fixed-seed ordinary 60Hz input policies; no stat injection, spawn forcing,
# future warnings, damage changes, or selection outside live offered cards.
const Sim=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
const Sound=preload("res://src/sfx.gd")
const Wire=preload("res://src/wire.gd")
func _initialize()->void:call_deferred("test")
func test()->void:
	var args:=OS.get_cmdline_user_args()
	var policy:String=args[0] if args.size()>0 else "steady"
	var roles:String=args[1] if args.size()>1 else "01"
	var seed_i:int=int(args[2]) if args.size()>2 else 71
	var seconds:int=int(args[3]) if args.size()>3 else 1800
	var hz:int=int(args[4]) if args.size()>4 else 60
	var slots:String=args[5] if args.size()>5 else "00"
	var audio=Sound.new()
	root.add_child(audio);audio.audit_dry_run=true;audio.audit_enabled=true;audio.rng.seed=177
	var trace:Array=[]
	var frames:Array=[]
	var per_second:Array=[]
	var offered_fire:=0;var offered_cast:=0;var offered_kills:=0
	var last_frame:Dictionary={}
	var window_count:=0;var previous_play_count:=0
	var lead:=1
	var s=Sim.new()
	s.seed_value=seed_i;s.rng.seed=seed_i
	var dt:=1./float(hz)
	var autonomous:=policy in ["idle","novice"]
	var directions:={}
	var down_before:={}
	for j in roles.length():
		s.add_player(j+1,int(roles[j]),j,int(slots[j]) if j<slots.length() else 0)
		s.set_autoup(j+1,autonomous);directions[j+1]=Vector2.RIGHT;down_before[j+1]=false
	var first_down:=-1.;var first_hit:=-1.;var minhp:=1.;var peak:=0;var hazard_peak:=0;var downs:=0;var minutes:=[]
	var previous:=0;var active_links:=0;var start:=Time.get_ticks_msec()
	for n in range(seconds*hz):
		for id in s.players:
			var p:Dictionary=s.players[id]
			var cruise:=Vector2.from_angle(.36*s.t+.12*float(id-1))
			var v:=cruise
			match policy:
				"idle":v=Vector2.ZERO
				"novice":
					if fmod(s.t,10.)>=6.5:v=Vector2.ZERO
				"steady":
					# Reconsider visibly threatening rings and nearby monsters
					# only 3 times/second; occasionally stop to inspect loot.
					if n%maxi(1,int(hz*.32))==0:
						directions[id]=steer(s,p,cruise,false)
					v=directions[id]
					if fmod(s.t+float(id),12.)>=10.8 and not danger(s,p):v=Vector2.ZERO
				"expert":v=steer(s,p,cruise,true)
			s.set_input(id,v,Vector2.RIGHT,true,false)
		s.step(dt)
		if not autonomous:
			for id in s.players:
				var p:Dictionary=s.players[id]
				while not p.evolve.is_empty():
					var forms:Array=[1,0,2] if int(p.role)==0 else ([0,1,2] if int(p.role) in [1,3,6,7] else [0,2,1])
					var chosen:int=int(p.evolve[0])
					for idx in forms:
						if p.evolve.has(idx):chosen=idx;break
					s.choose_form(id,chosen)
				while p.pending>0 and not p.cards.is_empty():
					var choice:int=int(p.cards[0]);var score:=-INF
					for i in p.cards.size():
						var card:int=int(p.cards[i])
						var points:=pick_score(p,card,int(p.card_rarity[i]),policy=="expert")
						if points>score:score=points;choice=card
					s.choose(id,choice)
		if n%3==0:
			var f:Dictionary=Wire.unpack(Wire.pack(s.frame(),lead))
			if not last_frame.is_empty():
				for pid in f.players:
					if last_frame.players.has(pid):
						offered_fire+=maxi(0,int(f.players[pid].fired)-int(last_frame.players[pid].fired))
						offered_cast+=maxi(0,int(f.players[pid].cast_serial)-int(last_frame.players[pid].cast_serial))
				offered_kills+=maxi(0,int(f.kills)-int(last_frame.kills))
			audio.observe(f,lead)
			last_frame=f
			if s.t>=595. and s.t<625.:frames.append(f)
			if s.t>=window_count+1.:
				per_second.append([s.t,offered_fire,offered_cast,offered_kills,audio.play_count-previous_play_count,audio.density,s.mobs.size()])
				window_count+=1;offered_fire=0;offered_cast=0;offered_kills=0;previous_play_count=audio.play_count
		var total_hits:int=int(s.sound_cues[2])
		if total_hits>previous and first_hit<0.:first_hit=s.t
		previous=total_hits
		active_links=0
		for id in s.players:
			var p:Dictionary=s.players[id]
			var down:bool=p.down>0
			if down and not down_before[id]:
				downs+=1
				if first_down<0.:first_down=s.t
			down_before[id]=down
			minhp=minf(minhp,float(p.hp)/float(p.maxhp))
			for j in U.SYNERGIES.size():
				if U.linked(p.ranks,j):active_links+=1
		peak=maxi(peak,s.mobs.size());hazard_peak=maxi(hazard_peak,s.hazards.size())
		if (n+1)%(60*hz)==0:minutes.append([int(round(s.t)),s.lv,s.kills,total_hits,downs,s.mobs.size(),active_links])
		if s.defeated:break
	var result=FileAccess.open("res://tests/r7_audio_trace.bin",FileAccess.WRITE)
	result.store_var(frames);result.close()
	var summary=FileAccess.open("res://tests/r7_audio_trace.json",FileAccess.WRITE)
	summary.store_string(JSON.stringify({"frames":frames.size(),"duration":s.t,"max_active":audio.max_active,"max_regular_rolling":audio.max_regular_rolling,"play_count":audio.play_count,"heard":audio.heard,"requests":audio.requested,"dropped":audio.dropped,"per_second":per_second,"accepted":audio.audit_events}))
	summary.close()
	print(JSON.stringify({"sfx_trace_frames":frames.size(),"duration":s.t,"max_active":audio.max_active,"heard":audio.heard,"drops":audio.dropped}))
	print(JSON.stringify({"style":policy,"roles":roles,"slots":slots,"seed":seed_i,"duration":snappedf(s.t,.1),"defeat":s.defeated,"hz":hz,"first_hit":snappedf(first_hit,.1),"first_down":snappedf(first_down,.1),"downs":downs,"minhp_pct":roundi(minhp*100.),"lv":s.lv,"kills":s.kills,"peak":peak,"hazards_peak":hazard_peak,"active_links":active_links,"minutes":minutes,"ms":Time.get_ticks_msec()-start}))
	quit(0 if peak<=116 and hazard_peak<=10 and frames.size()>570 and s.t>=625. else 1)
func danger(s,p:Dictionary)->bool:
	for h in s.hazards:
		if Vector2(h.p).distance_squared_to(p.p)<pow(float(h.r)+30.,2.):return true
	return false
func steer(s,p:Dictionary,cruise:Vector2,expert:bool)->Vector2:
	if p.down>0:return Vector2.ZERO
	var speed:=U.hero_speed(int(p.role),p.ranks)
	var top:float=-INF
	var best:=cruise
	for angle in [0.,-.45,.45,-.9,.9,-1.45,1.45,PI]:
		var d:=cruise.rotated(float(angle))
		var score:float=-absf(float(angle))*(3.2 if expert else 8.)
		for h in s.hazards:
			var remain:=maxf(.04,1.55-float(h.age))
			var next:=Vector2(p.p)+d*speed*remain
			var miss:=next.distance_to(Vector2(h.p))-float(h.r)-(18. if expert else 6.)
			if miss<0:score+=miss*(1.9 if expert else .8)
		if expert:
			# Visible adjacent bodies only; do not query future spawning/aim.
			for m in s.mobs.values():
				var at:Vector2=m.p
				var distance:=Vector2(p.p).distance_squared_to(at)
				if distance>160.*160.:continue
				var offset:=Vector2(p.p)+d*speed*.22
				score+=minf(0.,offset.distance_to(at)-34.)*.7
		if score>top:top=score;best=d
	return best
func pick_score(p:Dictionary,card:int,rarity:int,expert:bool)->float:
	var ranks:Array=p.ranks
	var now:int=int(ranks[card])
	var score:float=1.+(.5*rarity)
	if card==26:return 22.
	if card==7:score+=6. if p.hp<p.maxhp*.64 else 2.
	if card in [0,5,12,13]:score+=4.5 if expert else 3.2
	if card in [18,20,17,6]:score+=3.
	if card in [1,2,3,4,8,21,23,25]:score+=2.2
	if card>=14 and card<=15:score+=2.0
	if now==0:score+=.45
	if now>=5:score-=minf(2.,float(now-4)*.20)
	for j in U.SYNERGIES.size():
		var pair:Dictionary=U.SYNERGIES[j]
		if card not in [int(pair.a),int(pair.b)] or U.linked(ranks,j):continue
		var other:int=int(pair.b) if card==int(pair.a) else int(pair.a)
		if int(ranks[other])>0:score+=1.2
		if int(ranks[other])>=int(pair.need) and now+U.grant(card,int(p.role),now,rarity)>=int(pair.need):score+=4. if expert else 2.8
	return score
