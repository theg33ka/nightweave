extends SceneTree
# Unit-level proof of real effects, separate from ordinary pacing policies.
const Sim=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
const H=preload("res://src/heroes.gd")
const P=preload("res://src/hero_power.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1;printerr("FAIL "+label)
func _initialize()->void:
	if catalog()!=true:failed+=1
	if actual_links()!=true:failed+=1
	if offers()!=true:failed+=1
	print("R6_PROGRESSION %d PASS / %d FAIL"%[passed,failed])
	quit(1 if failed>0 else 0)
func empty_arena(role:int=0,weapon:int=0)->Variant:
	var s=Sim.new()
	s.seed_value=1801;s.rng.seed=1801;s.first_wave=false;s.spawn_cd=999.;s.pack_cd=999.;s.elite_cd=999.
	s.add_player(1,role,0,weapon)
	s.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,false)
	return s
func catalog()->bool:
	for role in range(8):
		var s=empty_arena(role,role%3)
		var p:Dictionary=s.players[1]
		check(not H.ability_name(role).is_empty() and not H.ability_description(role).is_empty(),"named independent signature")
		for card in range(U.COUNT):
			for rarity in 4:
				var rank:=mini(U.cap(card,role)-1,2)
				var row:=U.presentation(card,role,rank,rarity,p,11)
				check(row.flavor==U.title(card,role) and row.name==U.readable_name(card,role) and row.grant==U.grant(card,role,rank,rarity) and row.after_rank==rank+row.grant and not row.delta.is_empty() and not row.category.is_empty(),"exact visible card grant and quantitative content %d/%d/%d"%[role,card,rarity])
		for rank in [0,2,6]:
			p.ranks[0]=rank;p.ranks[5]=rank;p.ranks[6]=rank;p.ranks[7]=rank
			var stats:=U.build_stats(p,12)
			check(is_equal_approx(stats.base_damage,U.primary_power(12,p.ranks)) and is_equal_approx(stats.speed,U.hero_speed(role,p.ranks)) and is_equal_approx(stats.magnet,U.pickup_radius(role,p.ranks)) and is_equal_approx(stats.regen,U.regen(p.ranks)),"current stat sheet derived from actual runtime formula")
	return true
func has_spark(s,k:int)->bool:
	for e in s.sparks:
		if int(e.k)==k:return true
	return false
func has_ring(s,radius:float)->bool:
	for e in s.hero_fx:
		if e.kind=="burst" and is_equal_approx(float(e.b.x),radius):return true
	return false
func actual_links()->bool:
	# Two equivalent arenas differ only in the actual linked thresholds.
	var s=empty_arena(2);var p:Dictionary=s.players[1]
	p.ranks[1]=3;p.ranks[10]=3;p.hp=30.
	s.spawn(Vector2(150,0),2,0.)
	var mid:int=int(s.mobs.keys()[0]);s.mobs[mid].p=Vector2(150,0);s.mobs[mid].hp=100.;s.mobs[mid].max=100.
	var start:=float(p.hp)
	s.shot(Vector2(139,0),Vector2.RIGHT,1,1.,1)
	s.step(1./60.)
	check(p.hp-start>2.4 and p.hp-start<2.5 and is_equal_approx(p.healcd,.95) and has_spark(s,3),"actual Heart of Swarm collision adds +1 healing and .95 cooldown")
	s=empty_arena();p=s.players[1];p.ranks[7]=3;p.ranks[18]=3;p.hp=30.
	s.spawn(Vector2.ZERO,2,0.);mid=int(s.mobs.keys()[0]);s.mobs[mid].p=Vector2(54,0);s.mobs[mid].hp=100.
	s.run_perks(p,.01,0.)
	check(is_equal_approx(p.hp,30.65) and is_equal_approx(p.orbit_heal_cd,.85) and has_spark(s,3),"actual moon blade contact heals once")
	s.run_perks(p,.25,0.)
	check(is_equal_approx(p.hp,30.65),"moon cooldown prevents duplicate heal")
	s=empty_arena(3);p=s.players[1];p.ranks[2]=3;p.ranks[23]=3;p.step_charge=239.
	s.loot(Vector2(170,0),1)
	s.run_perks(p,.01,3.)
	check(bool(s.gems.values()[0].get("rush",false)) and has_ring(s,180.),"actual running pulse mobilizes distant loot")
	p.ranks[0]=3;p.ranks[13]=2
	var old:=P.strength(s,p);p.ranks[13]=3
	check(is_equal_approx(P.strength(s,p),old*1.2) and is_equal_approx(P.cooldown(p,3.0),1.68/1.21),"actual signature link and existing cadence")
	s=empty_arena(4);p=s.players[1];p.ranks[20]=3;p.ranks[21]=3
	s.spawn(Vector2.ZERO,2,0.);mid=int(s.mobs.keys()[0]);s.mobs[mid].p=Vector2(65,0);s.mobs[mid].hp=100.
	s.shot_kill_perks(p,Vector2.ZERO,10.)
	check(is_equal_approx(float(s.mobs[mid].hp),93.) and has_ring(s,76.),"actual death bloom widened by link")
	s=empty_arena();p=s.players[1];p.ranks[17]=3;p.ranks[24]=3;p.hp=20.;p.inv=0.
	s.hit_player(p,2.,Vector2(50,0),.63)
	check(is_equal_approx(p.inv,1.15) and p.blink_id==1 and has_spark(s,3),"actual low-health linked phase protection")
	s=empty_arena(1);p=s.players[1]
	p.ranks[0]=3;p.ranks[13]=3;s.spawn(Vector2.ZERO,2,0.)
	mid=int(s.mobs.keys()[0]);s.mobs[mid].p=Vector2(150,0)
	P.advance(s,p,1,.5,Vector2.RIGHT,{"auto":true})
	check(int(p.get("cast_serial",0))>0 and has_spark(s,2),"actual linked signature cast has bounded gold cue")
	for l in U.SYNERGIES.size():
		var item:Dictionary=U.SYNERGIES[l]
		var owner:=0
		for role in 8:
			if U.allowed_for(int(item.a),role) and U.allowed_for(int(item.b),role):owner=role;break
		s=empty_arena(owner);p=s.players[1]
		p.ranks[int(item.a)]=int(item.need)
		p.ranks[int(item.b)]=int(item.need)-1
		var row:=U.presentation(int(item.b),owner,int(p.ranks[int(item.b)]),0,p,1)
		check(not U.linked(p.ranks,l) and row.evolution.contains(item.name),"visible link unlocked by actual offered rank")
		p.ranks[int(item.b)]+=1
		check(U.linked(p.ranks,l),"both threshold ranks required")
	return true
func offers()->bool:
	var s=empty_arena(2);var p:Dictionary=s.players[1]
	check(not U.eligible(10,p),"no dead heal-only offer without homing source")
	p.ranks[1]=1;check(U.eligible(10,p) and U.linked_offers(p).has(10),"homing source enables corresponding branch")
	p.ranks[10]=1
	var seen:=false
	for i in 100:
		s.offers(p)
		check(p.cards.size()==3 and p.card_rarity.size()==3 and p.cards[0]!=p.cards[1] and p.cards[0]!=p.cards[2] and p.cards[1]!=p.cards[2],"distinct legal choices")
		if p.cards.has(10) or p.cards.has(1):seen=true
	check(seen,"branch naturally appears in ordinary offers")
	var keep:Array=p.cards.duplicate();var old_ranks:Array=p.ranks.duplicate()
	p.pending=1;var serial:int=p.offer_seq;var card:int=int(keep[0]);var expected:=U.grant(card,int(p.role),int(p.ranks[card]),int(p.card_rarity[0]))
	s.choose(1,card,serial)
	check(int(p.ranks[card])==int(old_ranks[card])+expected and p.pending==0,"actual authoritative granted rank agrees with preview")
	s.choose(1,card,serial)
	check(int(p.ranks[card])==int(old_ranks[card])+expected,"stale/repeated offer cannot add rank")
	# Old R5 saves can already exceed a revised cap; preserve earned health
	# and valid offers without leaving an unchoosable pause.
	s.lv=2 # A restored pending credit must have been earned at level 2 or later.
	p.ranks[7]=19;p.maxhp=236.;p.hp=190.;p.pending=1;p.cards=[7,0];p.card_rarity=[1,2]
	var old:Dictionary=s.export_one(p)
	s.restore_one(1,old)
	check(p.ranks[7]==19 and p.maxhp==236. and p.cards==[0] and p.card_rarity==[2] and p.pending==1,"overcap legacy rank and valid offer survive migration")
	s.choose(1,0,p.offer_seq)
	check(p.pending==0 and not s.upgrade_waiting(),"remaining valid legacy choice releases pause")
	p.ranks.fill(1000001);p.pending=4;s.offers(p)
	check(p.cards.is_empty() and p.pending==0 and not s.upgrade_waiting(),"fully exhausted endless pool cannot deadlock")
	return true
