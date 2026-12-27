extends SceneTree
const S=preload("res://src/simulation.gd")
const W=preload("res://src/wire.gd")
const Motion=preload("res://assets/heroes/hero_motion.gd")
func _initialize()->void:
	var fail:=0
	var s=S.new();s.add_player(1,1,0);s.add_player(2,0,1);s.t=240.;s.first_wave=false;s.spawn_cd=999.;s.pack_cd=999.;s.elite_cd=999.
	s.players[1].inv=0.;s.players[2].p=Vector2(-350.,0.);s.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,false);s.set_input(2,Vector2.ZERO,Vector2.RIGHT,false,false)
	s.spawn(Vector2.ZERO,5);var m:Dictionary=s.mobs.values()[0];m.p=Vector2(300,0);m.chant=.01
	s.step(.02);var frame:=W.unpack(W.pack(s.frame(),1))
	if s.hazards.size()!=1 or frame.get("lobbers",PackedVector2Array()).size()!=3:fail+=1
	var before:float=s.players[1].hp
	for i in 100:s.step(1./60.)
	if s.players[1].hp>=before or s.players[1].hit_age>.35:fail+=1
	for i in 8:
		if Motion.attack_row(Vector2.from_angle(-PI*.5+PI*.25*i))!=i:fail+=1
	s.gain(s.threshold())
	if s.players[1].cards.size()!=4:fail+=1
	print("R9 TARGETED FAIL=",fail)
	for seed_id in [710,711,712]:
		s=S.new();s.seed_value=seed_id;s.rng.seed=seed_id;s.add_player(1,0,0,1);s.add_player(2,1,1,0)
		s.set_autoup(1,true);s.set_autoup(2,true)
		var hp_min:float=1.
		for tick in 43200:
			s.step(1./60.)
			hp_min=minf(hp_min,minf(s.players[1].hp/s.players[1].maxhp,s.players[2].hp/s.players[2].maxhp))
			if s.defeated:break
		print("STATIC DUO seed=",seed_id," survival=",s.t," lowest HP=",hp_min," level=",s.lv," kills=",s.kills)
		if hp_min>.80:fail+=1
	quit(1 if fail else 0)
