extends SceneTree
const S=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
const K=preload("res://src/loadouts.gd")
const H=preload("res://src/heroes.gd")
const KC=preload("res://src/kit_combat.gd")
var passes:=0
var fails:=0
func check(ok:bool,label:String)->void:
	if ok:passes+=1
	else:fails+=1;printerr("FAIL "+label)
func _initialize()->void:
	if enemies()!=true:fails+=1
	if offers_live()!=true:fails+=1
	if sheets()!=true:fails+=1
	print("R7_GAMEPLAY %d PASS / %d FAIL"%[passes,fails])
	quit(1 if fails>0 else 0)
func empty_arena(role:int=0,kit:int=0)->Variant:
	var s=S.new();s.seed_value=774;s.rng.seed=774;s.first_wave=false;s.spawn_cd=999.;s.pack_cd=999.;s.elite_cd=999.;s.add_player(1,role,0,kit);s.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,false)
	return s
func enemies()->bool:
	var s=empty_arena(2)
	s.spawn(Vector2.ZERO,6,0.);s.spawn(Vector2.ZERO,7,0.)
	var keys:Array=s.mobs.keys();var guard:Dictionary=s.mobs[keys[0]];var wisp:Dictionary=s.mobs[keys[1]]
	check(guard.max>wisp.max*9. and guard.speed<wisp.speed*.25,"distinct actual heavy and fast fragile stats")
	check(S.MOB_CONTACT[6]>S.MOB_CONTACT[7]*2. and S.MOB_SHOT_RADIUS[6]>S.MOB_SHOT_RADIUS[7]*2.,"physical hit radius corresponds to distinct silhouettes")
	guard.p=Vector2(280,0);wisp.p=Vector2(280,0)
	var f:Dictionary=s.frame();check(int(f.mobs[1].y)==7 and int(f.mobs[4].y)==8,"frame new IDs 7/8 preserve original tell ID 6")
	var gs:=Vector2(guard.p);var ws:=Vector2(wisp.p)
	s.step(.12)
	check(ws.distance_to(wisp.p)>gs.distance_to(guard.p)*3. and absf(float(wisp.p.y))>.001,"actual flutter is faster and curves")
	var gh:=float(guard.hp);var wh:=float(wisp.hp)
	s.damage(keys[0],3.,Vector2(80,0));s.damage(keys[1],3.,Vector2(80,0))
	check(is_equal_approx(guard.hp,gh-3.) and is_equal_approx(wisp.hp,wh-3.),"both take full actual damage; no invulnerability")
	check(Vector2(guard.vel).length()<Vector2(wisp.vel).length(),"guardian knockback resistance distinctive")
	s.damage(keys[1],50.,Vector2.ZERO);check(not s.mobs.has(keys[1]) and s.kills==1 and s.gems.size()==1,"fragile wisp earns ordinary loot")
	s.damage(keys[0],500.,Vector2.ZERO);check(not s.mobs.has(keys[0]) and s.kills==2 and s.gems.size()==2,"guardian earns actual larger loot")
	var values:=0;for g in s.gems.values():values+=int(g.v)
	check(values==S.MOB_XP[6]+S.MOB_XP[7],"exact monster XP drop values")
	s.spawn(Vector2.ZERO,4,0.);var old:Dictionary=s.mobs.values()[0];old.phase=1
	check(int(s.frame().mobs[1].y)==6,"legacy braced sicklewing still frame ID6")
	return true
func offers_live()->bool:
	var s=empty_arena(4)
	s.add_player(11,7,1,1);s.set_input(11,Vector2.RIGHT,Vector2.RIGHT,false,false)
	s.gain(s.threshold());var p:Dictionary=s.players[1];var q:Dictionary=s.players[11]
	var serial:=int(p.offer_seq);var old_cards:Array=p.cards.duplicate();var old_rarity:Array=p.card_rarity.duplicate();var guest_cards:Array=q.cards.duplicate();var guest_serial:=int(q.offer_seq)
	var at:=Vector2(q.p);var before:=float(s.t)
	s.spawn(Vector2.ZERO,0,0.)
	for i in 60:s.step(1./60.)
	check(s.t>before+.95 and Vector2(q.p).distance_to(at)>80.,"clock and movement continue with two pending manual choices")
	check(s.selection_pending() and not s.upgrade_waiting() and bool(s.frame().selection_pending) and not bool(s.frame().upgrade_waiting),"explicit pending versus pause state")
	for i in 8:s.gain(s.threshold())
	check(p.pending==9 and q.pending==9 and p.offer_seq==serial and p.cards==old_cards and p.card_rarity==old_rarity and q.cards==guest_cards and q.offer_seq==guest_serial,"nine earned credits preserve one held offer per owner and all rewards")
	var chosen:int=p.cards[0];var rank:int=p.ranks[chosen];var rarity:int=p.card_rarity[0]
	s.choose(1,chosen,serial);check(p.pending==8 and p.offer_seq>serial and p.ranks[chosen]==rank+U.grant(chosen,int(p.role),rank,rarity) and q.pending==9 and q.cards==guest_cards and q.offer_seq==guest_serial,"independent authoritative selection and subsequent fresh offer")
	var newrank:int=p.ranks[chosen];s.choose(1,chosen,serial);check(p.ranks[chosen]==newrank and p.pending==8,"stale serial does not consume second reward")
	var save:Dictionary=s.checkpoint();var restored=S.new();restored.load_checkpoint(save);restored.add_player(21,4,0,0);restored.add_player(22,7,1,1)
	var rp:Dictionary=restored.players[21];var rq:Dictionary=restored.players[22]
	check(rp.pending==8 and rq.pending==9 and rp.ranks==p.ranks and rp.cards==p.cards and rp.card_rarity==p.card_rarity and rp.offer_seq==p.offer_seq,"real checkpoint preserves accumulated choices and exact current offer")
	check(restored.selection_pending() and not restored.upgrade_waiting(),"resume never freezes on outstanding selection")
	restored.set_autoup(21,true);check(rp.pending==0 and rq.pending==9,"explicit auto drains only owner's credit balance")
	return true
func sheets()->bool:
	for role in 8:
		for kit in 3:
			var s=empty_arena(role,kit);var p:Dictionary=s.players[1]
			var stats:=U.build_stats(p,1)
			check(is_equal_approx(stats.damage_bonus_pct,0.) and is_equal_approx(stats.speed_bonus_pct,0.) and is_equal_approx(stats.attack_damage,stats.base_kit_damage) and stats.hp==p.hp,"same-kit level-one denominator %d/%d"%[role,kit])
			p.ranks[0]=4;p.ranks[5]=3;p.ranks[6]=2;p.ranks[12]=3;p.ranks[13]=3;p.ranks[24]=2;p.hp=10.
			stats=U.build_stats(p,11)
			check(stats.hp==p.hp and stats.radii.pickup==U.pickup_radius(role,p.ranks) and stats.speed==U.hero_speed(role,p.ranks) and stats.damage_bonus_pct>0. and stats.conditional_damage_bonus_pct==24. and is_equal_approx(stats.damage_with_condition,stats.attack_damage*1.24),"current actual aggregate + low-HP separate %d/%d"%[role,kit])
			check(is_equal_approx(stats.signature_cd,U.signature_base(role,kit,0)/U.signature_frequency(p.ranks)) and stats.ability_name==H.ability_name(role) and stats.weapon_name==K.name_for(role,kit) and stats.attack_count>0 and stats.attack_damage>0. and not stats.attack_damage_label.is_empty(),"real kit/signature timing and event label %d/%d"%[role,kit])
			for card in U.COUNT:
				var rank:=mini(3,U.cap(card,role))
				var row:=U.current_effect(card,role,rank,p,11)
				check(row.rank==rank and row.name==U.readable_name(card,role) and row.total==row.summary and not row.summary.is_empty() and not row.summary.contains("→"),"current only—not next preview %d/%d/%d"%[role,kit,card])
			# Every kit's actual event damage from the production attack path.
			var mode:=K.mode_for(role,kit)
			if mode in ["pierce","orb","mirror","satellites","twin","supernova"]:
				KC.attack(s,p,1,Vector2.RIGHT,U.primary_power(11,p.ranks),4)
				check(s.shots.size()==stats.attack_count and is_equal_approx(s.shots.values()[0].power,stats.attack_damage),"production projectile count and actual damage %d/%d"%[role,kit])
				var all_damage:=0.
				for sh in s.shots.values():all_damage+=float(sh.power)
				check(is_equal_approx(all_damage,stats.attack_nominal_total),"nominal total matches actual emitted projectile values %d/%d"%[role,kit])
	return true
