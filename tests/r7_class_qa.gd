extends SceneTree
const S=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
const T=preload("res://src/class_traits.gd")
const P=preload("res://src/hero_power.gd")
var passes:=0
var fails:=0
func check(ok:bool,label:String)->void:
	if ok:passes+=1
	else:fails+=1;printerr("FAIL "+label)
func _initialize()->void:
	if availability()!=true:fails+=1
	if migration()!=true:fails+=1
	if traits()!=true:fails+=1
	print("R7_CLASS %d PASS / %d FAIL"%[passes,fails]);quit(1 if fails>0 else 0)
func arena(role:int)->Variant:
	var s=S.new();s.seed_value=781;s.rng.seed=781;s.first_wave=false;s.spawn_cd=999.;s.pack_cd=999.;s.elite_cd=999.;s.add_player(1,role,0,0);s.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,false);return s
func mob(s,at:Vector2)->int:
	s.spawn(Vector2.ZERO,2,0.);var mid:int=int(s.mobs.keys()[-1]);s.mobs[mid].p=at;s.mobs[mid].hp=1000.;s.mobs[mid].max=1000.;return mid
func fx(s,kind:String)->bool:
	for e in s.hero_fx:
		if e.kind==kind:return true
	return false
func availability()->bool:
	var unique:Array=[]
	for role in 8:
		var s=arena(role);var p:Dictionary=s.players[1];var active:Array=[]
		for card in U.COUNT:
			if U.class_tag(card,role)=="class":active.append(card)
			if not U.allowed_for(card,role):check(U.grant(card,role,0,3)==0 and not U.eligible(card,p),"disallowed rank cannot be granted")
		check(U.available_cards(role).size()>=15 and active.has(27+2*role) and active.has(28+2*role) and not unique.has(active),"actual role-exclusive pool and two new unique cards")
		unique.append(active)
		check(not U.eligible(28+2*role,p),"new branch requires own first trait")
		while s.lv<3:s.gain(s.threshold())
		check(p.ranks[27+2*role]==1 and not p.cards.has(27+2*role),"own support automatically unlocked at level three")
		for i in 25:
			for card in p.cards:check(U.allowed_for(int(card),role),"actual seeded offer never includes foreign active")
			if p.cards.is_empty():break
			var selected:int=p.cards[0];s.choose(1,selected,p.offer_seq);s.gain(s.threshold())
		for card in U.COUNT:
			if p.ranks[card]>0:check(U.allowed_for(card,role),"actual acquired rank belongs to its class")
		for syn in U.synergies(p):check(U.allowed_for(int(syn.a),role) and U.allowed_for(int(syn.b),role),"visible link can actually be built by this class")
	return true
func migration()->bool:
	var s=arena(0);s.lv=10;var p:Dictionary=s.players[1];var old:Dictionary=s.export_one(p)
	old.upgrade_version=1;old.ranks.resize(27);old.ranks[1]=3;old.ranks[2]=2;old.ranks[17]=2;old.ranks[7]=3;old.maxhp=108.;old.pending=1;old.cards=[1,0,14];old.card_rarity=[2,2,1];old.offer_seq=9;old.erase("migration_credits");old.erase("retired_ranks")
	s.restore_one(1,old)
	check(p.ranks.size()==U.COUNT and p.ranks[1]==0 and p.ranks[2]==0 and p.ranks[17]==2 and p.ranks[7]==3 and p.maxhp==108.+U.level_hp(10),"R6 incompatible actives retired while compatible earned ranks/HP preserved")
	check(p.migration_credits==5 and p.pending==6 and p.retired_ranks.get(1)==3 and p.retired_ranks.get(2)==2,"all retired exact rank points become explicit reallocation credits")
	var serial:=int(p.offer_seq);var card:=int(p.cards[0]);var before:=int(p.ranks[card]);s.choose(1,card,serial)
	check(p.ranks[card]==before+1 and p.migration_credits==4 and p.pending==5,"one refunded point gives exactly one rank, no rarity exploit or loss")
	var save:Dictionary=s.checkpoint();var loaded=S.new();loaded.load_checkpoint(save);loaded.add_player(7,0,0)
	var q:Dictionary=loaded.players[7]
	check(q.migration_credits==4 and q.pending==5 and q.retired_ranks==p.retired_ranks and q.ranks==p.ranks and q.cards==p.cards and q.offer_seq==p.offer_seq,"R7 checkpoint roundtrip cannot duplicate retired point refunds")
	old.autoup=true
	var restored=S.new();restored.load_checkpoint({"version":2,"lv":10,"slots":[old,null]});restored.add_player(1,0,0)
	var automatic:Dictionary=restored.players[1]
	check(automatic.autoup and automatic.pending==0 and automatic.migration_credits==0 and automatic.retired_ranks.get(1)==3 and automatic.retired_ranks.get(2)==2,"persisted explicit auto reassigns migration credit on resume without a stuck backlog")
	return true
func traits()->bool:
	var s=arena(0);var p:Dictionary=s.players[1];p.ranks[27]=2;p.ranks[28]=2;p.hp=40.
	var m:=mob(s,Vector2(45,0));P.ward_pop(s,p,Vector2.ZERO,false);var old:=float(s.mobs[m].hp);T.tick(s,p,1,.05,Vector2.ZERO)
	check(s.mobs[m].hp<old and p.hp>40. and fx(s,"bastion") and p.class_casts==1,"Nema real shield pop plants anchor; damage/repel and healing branch activate")
	s=arena(1);p=s.players[1];p.ranks[29]=2;p.ranks[30]=2;m=mob(s,Vector2(150,0));var mid:=mob(s,Vector2(75,0));s.primary_hit(1,m,1.,Vector2.ZERO);T.tick(s,p,1,.66,Vector2.ZERO)
	check(s.mobs[mid].hp<1000. and float(s.mobs[mid].get("nw_root_t",0.))>s.t and fx(s,"mirror") and fx(s,"frost"),"Rinn delayed imprint damages and roots crossed foe")
	s=arena(2);p=s.players[1];p.ranks[31]=2;p.ranks[32]=2;m=mob(s,Vector2(150,0));mid=mob(s,Vector2(200,0));s.loot(Vector2(185,0),1);s.primary_hit(1,m,1.,Vector2.ZERO);T.tick(s,p,1,.15,Vector2.ZERO)
	check(Vector2(s.mobs[mid].vel).x<0. and fx(s,"anchor_well"),"Mara actual anchor pulls other foe")
	T.tick(s,p,1,3.,Vector2.ZERO);check(s.mobs[mid].hp<1000. and bool(s.gems.values()[0].get("rush",false)) and fx(s,"burst"),"Mara collapse branch damages and mobilizes existing loot")
	s=arena(3);p=s.players[1];p.ranks[33]=2;p.ranks[34]=2;m=mob(s,Vector2(110,0));p.p=Vector2(212,0);T.tick(s,p,1,.01,Vector2(212,0))
	check(s.mobs[m].hp<1000. and float(s.mobs[m].get("nw_root_t",0.))>s.t and fx(s,"trapline"),"Teira travel leaves actual wake strip and root branch")
	old=float(s.mobs[m].hp);T.tick(s,p,1,.05,Vector2.ZERO);check(s.mobs[m].hp==old,"wake strikes crossing foe once, not every frame")
	s=arena(4);p=s.players[1];p.ranks[35]=2;p.ranks[36]=2;m=mob(s,Vector2(90,0));mid=mob(s,Vector2(145,60));s.shot_kill_perks(p,Vector2.ZERO,10.);T.tick(s,p,1,.70,Vector2.ZERO)
	check(s.mobs[m].hp<1000. and s.mobs[mid].hp<1000. and float(s.mobs[mid].get("nw_root_t",0.))>s.t and fx(s,"seed") and fx(s,"vine"),"Essa kill seed branches to distinct second enemy and roots it")
	s=arena(5);p=s.players[1];p.ranks[37]=2;p.ranks[38]=2;p.p=Vector2(242,0);T.tick(s,p,1,.01,Vector2(242,0));var decoy:Variant=T.lure_pos(p)
	check(decoy is Vector2 and fx(s,"lure"),"Kitsu path spawns real fixed lure")
	# Decoy consumes one otherwise valid hit, then is no longer available.
	p.p=Vector2(decoy)+Vector2(40,0);old=float(p.hp);s.hit_player(p,12.,p.p-Vector2(10,0),.63)
	check(p.hp==old and p.p==decoy and T.lure_pos(p)==null and p.blink_id==1,"Kitsu branch actual hit interception and teleport")
	s=arena(5);p=s.players[1];p.ranks[37]=2;p.p=Vector2(242,0);T.tick(s,p,1,.01,Vector2(242,0));m=mob(s,Vector2(95,0));T.tick(s,p,1,2.1,Vector2.ZERO);check(s.mobs[m].hp<1000. and fx(s,"fox"),"Kitsu ordinary decoy expires into aimed fox line")
	s=arena(6);p=s.players[1];p.ranks[39]=2;p.ranks[40]=2;s.add_player(2,0,1,0);s.players[2].hp=30.;m=mob(s,Vector2(70,0));mid=mob(s,Vector2(170,0));var between:=mob(s,Vector2(120,0));s.primary_hit(1,m,1.,Vector2.ZERO);s.primary_hit(1,mid,1.,Vector2.ZERO)
	check(s.mobs[between].hp<1000. and s.players[2].hp>30. and fx(s,"spark") and fx(s,"line"),"Luma two real hits create line and nearby partner heal")
	s=arena(7);p=s.players[1];p.ranks[41]=2;p.ranks[42]=2;m=mob(s,Vector2(300,0));mid=mob(s,Vector2(150,0));between=mob(s,Vector2(300,50));s.primary_hit(1,m,1.,Vector2.ZERO);old=float(s.mobs[mid].hp)
	check(fx(s,"scan") and s.mobs[mid].hp==old,"Vega real locked tell before damage")
	T.tick(s,p,1,.8,Vector2.ZERO);check(s.mobs[mid].hp<old and s.mobs[between].hp<1000. and fx(s,"line"),"Vega delayed locked beam + actual perpendicular branch")
	p.ranks[4]=3;p.ranks[9]=3;p.fired=3;p.hero.star_cd=0.;s.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,true)
	for j in 35:s.t+=1./60.;s.update_player(1,1./60.)
	var extra:=false;for sh in s.shots.values():if int(sh.pierce)==3:extra=true
	check(extra,"Vega exclusive link adds real extra pierce to every fourth lance")
	return true
