extends SceneTree
const S=preload("res://src/simulation.gd")
const P=preload("res://src/hero_power.gd")
const U=preload("res://src/upgrades.gd")
func _initialize():
	call_deferred("test")
func enemy(s,at:Vector2)->Dictionary:
	s.spawn(Vector2.ZERO,0)
	var m:Dictionary=s.mobs.values().back()
	m.p=at;m.hp=1000.;m.max=1000.
	return m
func test():
	var s=S.new()
	s.add_player(1,7,0,2)
	var p:Dictionary=s.players[1]
	p.ranks[16]=3;p.ranks[22]=3;p.fired=5;p.cd=0.
	s.set_input(1,Vector2.RIGHT,Vector2.RIGHT,false,true)
	s.update_player(1,1./60)
	if s.shots.size()!=5:push_error("cone/echo count "+str(s.shots.size()));quit(1);return
	s=S.new();s.add_player(1,1,0,0);p=s.players[1]
	p.ranks[17]=3
	var old:Vector2=p.p
	s.hit_player(p,4.,old-Vector2(12,0),.63)
	if absf(Vector2(p.p).distance_to(old)-125.)>.01 or p.blink_id!=1 or p.blink_cd<=0.:
		quit(2);return
	s=S.new();s.add_player(1,2,0,0);p=s.players[1]
	p.ranks[18]=3;p.orbit_cd=0.
	var orb:Array=s.orbit_centers(p,s.t)
	var target=enemy(s,orb[0])
	s.run_perks(p,.05,0.)
	if orb.size()!=3 or target.hp>=1000.:quit(3);return
	s=S.new();s.add_player(1,4,0,0);p=s.players[1]
	p.ranks[20]=2;p.ranks[21]=2;p.hp=30.
	var target2=enemy(s,p.p+Vector2(20,0))
	s.shot_kill_perks(p,p.p,20.)
	if p.hp<=30. or target2.hp>=1000.:quit(4);return
	s=S.new();s.add_player(1,3,0,0);p=s.players[1]
	p.ranks[23]=2;p.step_charge=239.
	var target3=enemy(s,p.p+Vector2(20,0))
	s.run_perks(p,.05,2.)
	if p.step_charge>2. or target3.hp>=1000.:quit(5);return
	p.ranks[25]=2;p.mine_cd=0.
	var target4=enemy(s,p.p+Vector2(15,0))
	s.run_perks(p,.05,2.)
	if p.mines.size()!=1:quit(6);return
	s.run_perks(p,.8,0.)
	if p.mines.size()!=0 or target4.hp>=1000.:quit(7);return
	# All heroes have mechanical personal cards, and each card changes its correct scalar.
	for role in 8:
		var model=S.new()
		model.add_player(1,role)
		var q:Dictionary=model.players[1]
		q.ranks[14]=3;q.ranks[15]=3;q.ranks[12]=2;q.ranks[13]=2
		if P.strength(model,q)<11. or P.cooldown(q,4.)>=4.:
			quit(8);return
		model.offers(q)
		var personal:=false
		for c in q.cards:personal=personal or U.is_personal(int(c))
		if q.cards.size()!=3 or not personal:
			quit(9);return
	print("PERKS PASS triple cone, echo, blink, orbitals, life steal, corpse explosion, moving pulse, mines; personal offers all 8")
	quit()
