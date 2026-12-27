extends SceneTree
const S=preload("res://src/simulation.gd")
const W=preload("res://src/wire.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		push_error(label)

func setup(stamp:float):
	var s=S.new();s.rng.seed=121;s.add_player(1,1,0);s.add_player(2,0,1)
	s.t=stamp;s.first_wave=false;s.spawn_cd=999.;s.pack_cd=999.;s.elite_cd=999.
	s.players[1].inv=999.;s.players[2].inv=999.
	s.players[1].p=Vector2.ZERO;s.players[2].p=Vector2(350.,0.)
	return s

func distinct(s)->int:
	var seen:Dictionary={}
	for h in s.hazards:
		check(int(h.caster)>=0,"all game warnings identify their caster")
		seen[int(h.caster)]=true
	return seen.size()

func _initialize()->void:
	var previous:=0
	for stamp in [60.,120.,300.,600.,900.,1200.,1500.,1800.,3600.]:
		var s=setup(stamp)
		var limit:int=s.artillery_shooter_limit()
		check(limit>=previous,"monotonic difficulty")
		previous=limit
		if stamp<=300.:check(limit in [2,3],"early concurrency 2–3")
		if stamp>=1800.:check(limit>=15 and limit<=20,"late concurrency 15–20")
		for i in 35:s.spawn(Vector2.ZERO,S.TOLLKEEPER)
		check(s.artillery_count()==s.artillery_spawn_limit(),"explicit spawn cap")
		for i in 12:s.reinforce()
		for i in 116:s.spawn(Vector2.ZERO)
		check(s.artillery_count()==s.artillery_spawn_limit(),"shared population cap across all spawn paths")
		s.mobs.clear()
		# Isolate firing from movement, with dispersed markers to saturate the budget.
		for i in range(limit+3):
			var origin:=Vector2(i*35.,0.)
			if s.artillery_can_cast(i):s.artillery_mark(origin,origin+Vector2(0.,100.),40.,0.,12.,i)
		check(distinct(s)==limit,"distinct casters reach but cannot exceed budget")
		check(not s.artillery_can_cast(0),"same caster cannot launch before pending volley ends")
		check(not s.artillery_can_cast(999),"additional caster is blocked")
		s.hazards.clear()
		check(s.artillery_can_cast(999),"budget is released when hazards expire")
		var reach:float=s.artillery_range()
		s.spawn(Vector2.ZERO,S.TOLLKEEPER)
		var m:Dictionary=s.mobs.values()[0];m.chant=0.;m.p=Vector2(reach+1.,0.)
		var p:Dictionary=s.players[1]
		s.special_motion(m,Vector2(p.p)-Vector2(m.p),p,.02)
		check(s.hazards.is_empty(),"no shot beyond current range")
		m.p=Vector2(reach-1.,0.)
		s.special_motion(m,Vector2(p.p)-Vector2(m.p),p,.02)
		check(s.hazards.size()>=1,"in-range cast succeeds")
		for h in s.hazards:check(Vector2(h.origin).distance_to(h.p)<=reach+.01,"lead and echo obey range")
		# Saturate all shared slots, then exercise the normal step path for elites.
		s.hazards.clear()
		for i in range(limit):s.artillery_mark(Vector2(i*35.,0.),Vector2(i*35.,100.),40.,0.,12.,i+1000)
		s.spawn(Vector2.ZERO,3)
		var elite:Dictionary=s.mobs.values().back();elite.p=Vector2(100.,150.);elite.chant=0.
		s.step(.02)
		check(distinct(s)==limit,"elite and tollkeeper share concurrent budget")
		var packet:=W.unpack(W.pack(s.frame(),1))
		check(not packet.is_empty(),"wire frame decodes at scaled capacity")
		for h in s.hazards:h.age=1.54
		s.step(.02)
		check(s.hazards.is_empty(),"real step expires the active volley")
		print("ARTILLERY minute=",stamp/60.," shooters=",limit," population=",s.artillery_spawn_limit()," range=",snappedf(reach,1.))
	# Exercise real concurrent volleys against invulnerable solo/duo runners.
	for stamp in [120.,300.,1800.]:
		var s=setup(stamp);s.players[1].p=Vector2.ZERO;s.players[2].p=Vector2(350.,0.)
		for i in range(s.artillery_spawn_limit()):
			s.spawn(Vector2.ZERO,S.TOLLKEEPER)
			var m:Dictionary=s.mobs.values().back();m.p=Vector2.from_angle(float(i)*TAU/s.artillery_spawn_limit())*240.;m.chant=.02
		var peak:=0
		for tick in 240:
			s.step(1./60.)
			var count:=distinct(s)
			peak=maxi(peak,count)
			check(count<=s.artillery_shooter_limit(),"actual tick obeys concurrent budget")
		check(peak<=3 if stamp<1800. else peak>=15,"actual late volley reaches requested intensity")
		print("LIVE VOLLEY minute=",stamp/60.," peak=",peak)
	print("ARTILLERY errors=",failures)
	quit(1 if failures>0 else 0)
