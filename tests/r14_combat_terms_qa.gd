extends SceneTree
const S=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
const P=preload("res://src/hero_power.gd")
const K=preload("res://src/loadouts.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1;printerr("FAIL "+label)
func _initialize()->void:
	for role in 8:
		for arm in 3:
			var s=S.new();s.add_player(1,role,0,arm)
			var p:Dictionary=s.players[1]
			var r:Array=p.ranks
			var main:=U.signature_strength(9,r);var extra:=U.primary_power(9,r);var interval:=U.signature_cycle(role,arm,0,r)
			check(not U.eligible(5,p),"No cadence without a timed mod")
			r[5]=3
			check(is_equal_approx(U.signature_strength(9,r),main) and is_equal_approx(U.primary_power(9,r),extra) and is_equal_approx(U.signature_cycle(role,arm,0,r),interval) and U.cadence(r)>1.,"ID5 only changes mod cadence")
			r[12]=4
			check(is_equal_approx(U.signature_strength(9,r),main) and is_equal_approx(U.signature_cycle(role,arm,0,r),interval) and U.damage_reduction(r)>0.,"ID12 only mitigates")
			r[13]=2
			check(is_equal_approx(U.signature_strength(9,r),main) and U.signature_cycle(role,arm,0,r)<=interval,"ID13 only main interval")
			r[0]=1
			check(U.signature_strength(9,r)>main and U.primary_power(9,r)>extra,"ID0 damage")
			for card in [1,2,3,4]:
				if U.allowed_for(card,role):
					r[card]=1;check(U.eligible(5,p),"Timed mod makes cadence eligible");break
			check(U.presentation(12,role,4,0,p,9).category=="Пассивное усиление","Defense card category")
	var guard_r:Array=[];guard_r.resize(U.COUNT);guard_r.fill(0)
	var guard_base:=U.guard_cycle(guard_r);var main_base:=U.signature_cycle(0,0,0,guard_r)
	guard_r[13]=5
	check(is_equal_approx(U.guard_cycle(guard_r),guard_base),"Main frequency does not speed shield")
	var main_after:=U.signature_cycle(0,0,0,guard_r);guard_r[14]=5
	check(U.guard_cycle(guard_r)<guard_base and main_after<main_base and is_equal_approx(U.signature_cycle(0,0,0,guard_r),main_after),"Guard rank only speeds shield")
	# Actual runtime hit, not just displayed stat math.
	var s=S.new();s.add_player(1,1,0,0)
	var p:Dictionary=s.players[1];p.hp=60.;p.ranks[12]=8;p.inv=0.
	s.hit_player(p,20.,Vector2(70,0),.5)
	check(is_equal_approx(float(p.hp),60.-20.*(1.-U.damage_reduction(p.ranks))),"damage mitigation applied to real hit")
	# Real old snapshots, pending cards, and idempotent roundtrip at v4.
	for role in 8:
		var old_sim=S.new();old_sim.lv=27;old_sim.add_player(1,role,0,1)
		var prev:Dictionary=old_sim.export_one(old_sim.players[1]);prev.upgrade_version=3
		prev.ranks[0]=4;prev.ranks[5]=5;prev.ranks[12]=7;prev.ranks[13]=3
		if role==4:prev.ranks[14]=5;prev.ranks[15]=8
		prev.pending=1;prev.cards=[12,0,13];prev.card_rarity=[1,0,0]
		var old_main:float=(14.+27.*.3+4.*1.8+5.*.65)*(1.+7.*.06)*1.2*(1.+5.*.045 if role==4 else 1.)
		var old_extra:=12.+27.*.23+4.*2.2+5.*.90
		var loaded=S.new();loaded.lv=27;loaded.add_player(1,role,0,1);loaded.restore_one(1,prev)
		var q:Dictionary=loaded.players[1];var rr:Array=q.ranks
		check(rr[12]==0 and q.retired_ranks.get(12)==7 and rr[5]==5 and U.signature_strength(27,rr)>=old_main-.0001 and U.primary_power(27,rr)>=old_extra-.0001,"Legacy offense preserved role "+str(role))
		if role==0:check(rr[14]==3 and is_equal_approx(U.guard_cycle(rr),5.8/(1.+.07*3)),"Nema guard cooldown preserved")
		if role==4:
			check(rr[14]==0 and rr[15]==0 and (1.+.07*rr[13])>=(1.+.07*3)*(1.+.025*8),"Essa retired duplicates and retained frequency")
		check(q.pending==1 and not q.cards.is_empty(),"Pending upgrade rerolled")
		var again:Dictionary=loaded.export_one(q)
		loaded.restore_one(1,again)
		check(again.upgrade_version==4 and loaded.players[1].ranks==rr and loaded.players[1].retired_ranks==again.retired_ranks,"Migration idempotent")
	# A v2 pre-radius-refund checkpoint: stale radius is credits, never guard rank.
	s=S.new();s.lv=15;s.add_player(1,0,0,0);p=s.players[1]
	var legacy:Dictionary=s.export_one(p);legacy.upgrade_version=2;legacy.ranks[14]=4;legacy.ranks[13]=7
	s.restore_one(1,legacy);p=s.players[1]
	check(p.ranks[14]==7 and p.migration_credits==4 and p.retired_ranks[14]==4,"Old radius refunded independently of new guard rank")
	P.advance(s,p,1,.5,Vector2.RIGHT,{"auto":false})
	check(is_equal_approx(float(p.hero.guard_cd),U.guard_cycle(p.ranks)),"Real shield runtime uses own upgraded cooldown")
	p.ranks[12]=2;var revised:Dictionary=s.export_one(p);s.restore_one(1,revised)
	check(s.players[1].ranks[12]==2 and s.players[1].ranks[14]==7 and s.players[1].migration_credits==4,"Earned new rank and refund survive v4 reload")
	# Actual Essa pulse now knocks back and roots normal foes but does not root guardian.
	s=S.new();s.add_player(1,4,0,0);p=s.players[1]
	p.ranks[14]=8;p.ranks[15]=10
	s.spawn(Vector2(50,0),0,0.);s.spawn(Vector2(60,0),7,0.)
	var ids:Array=s.mobs.keys();s.mobs[ids[0]].p=Vector2(50,0);s.mobs[ids[1]].p=Vector2(60,0)
	for id in ids:s.mobs[id].hp=1000.
	P.advance(s,p,1,.5,Vector2.RIGHT,{"auto":true})
	check(float(s.mobs[ids[0]].get("nw_root_t",0.))>s.t and Vector2(s.mobs[ids[0]].vel).x>0.,"Essa applies real control")
	check(float(s.mobs[ids[1]].get("nw_root_t",0.))<=s.t,"Guardian not rooted")
	check(U.combat_category(-1)=="Основная атака" and U.combat_category(-2)=="Доп. способность" and U.combat_category(27)=="Доп. способность" and U.combat_category(2)=="Боевая модификация" and U.combat_category(26)=="Форма","Taxonomy")
	print("R14 COMBAT TERMS ",passed," PASS / ",failed," FAIL")
	quit(1 if failed>0 else 0)
