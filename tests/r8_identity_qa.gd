extends SceneTree
const S=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
const K=preload("res://src/loadouts.gd")
const Wire=preload("res://src/wire.gd")
const Lobby=preload("res://src/coop_lobby.gd")
var passed:=0
var failed:=0
func check(ok:bool,what:String)->void:
	if ok:passed+=1
	else:failed+=1;printerr("FAIL "+what)
func fixture(role:int,variant:int)->Variant:
	var s:=S.new()
	s.seed_value=41;s.rng.seed=41;s.add_player(1,role,0,variant)
	for j in 8:
		s.spawn(Vector2.ZERO,2)
		var m:Dictionary=s.mobs.values().back()
		m.p=Vector2(45.+j*23.,float(j%3-1)*12.)
		m.hp=1000.;m.max=1000.
	return s
func health(s)->float:
	var total:=0.
	for m in s.mobs.values():total+=float(m.hp)
	return total
func advance(s,seconds:float,auto:bool,fire:bool)->void:
	s.set_input(1,Vector2.ZERO,Vector2.RIGHT,auto,fire)
	for i in roundi(seconds*60.):
		s.t+=1./60.
		s.update_player(1,1./60.)
		s.hero_fx.clear()
func _initialize()->void:
	for role in 8:
		var variant_hits:Array=[]
		for variant in 3:
			var s=fixture(role,variant)
			var p:Dictionary=s.players[1]
			var tag:="%d/%d"%[role,variant]
			var initial:=health(s)
			advance(s,3.,false,false)
			check(is_equal_approx(health(s),initial) and int(p.get("fired",0))==0,"manual idle "+tag)
			advance(s,6.,false,true)
			var dealt:=initial-health(s)
			variant_hits.append(snappedf(dealt,.01))
			check(dealt>5. and int(p.get("fired",0))>0,"signature is primary "+tag)
			check(s.shots.is_empty(),"no independent basic projectile "+tag)
			var stats:=U.build_stats(p,1)
			check(stats.attack_interval>=.4 and stats.attack_damage>0 and K.clip(role,variant)==1,"actual signature stats "+tag)
			s=fixture(role,variant);p=s.players[1]
			while s.lv<3:s.gain(s.threshold())
			var first:int=U.TRAIT_START+role*2
			check(p.ranks[first]==1 and p.ranks[first+1]==0,"level 3 support "+tag)
			while s.lv<5:s.gain(s.threshold())
			check(p.evolve==[0,1,2],"three exclusive choices "+tag)
			s.choose_form(1,variant)
			s.choose_form(1,(variant+1)%3)
			while s.lv<22:s.gain(s.threshold())
			check(p.form==1 and p.form_mask==1<<variant and p.evolve.is_empty(),"one form never stacks "+tag)
			check(p.ranks[first]>=2 and p.ranks[first+1]>=2,"level 9 support and later ranks "+tag)
			check(not p.cards.has(U.TRANSFORM),"no separate legendary transformation "+tag)
			advance(s,5.,true,false)
			var frame:Dictionary=Wire.unpack(Wire.pack(s.frame(),1))
			check(not frame.is_empty() and int(frame.players[1].form_mask)==1<<variant,"wire form "+tag)
			var r:=S.new();r.load_checkpoint(s.checkpoint());r.add_player(1,0,0)
			check(r.players[1].role==role and r.players[1].weapon==variant and r.players[1].form_mask==1<<variant,"checkpoint "+tag)
		check(variant_hits[0]!=variant_hits[1] and variant_hits[1]!=variant_hits[2],"styles produce different signature output "+str(role))
		print("ROLE ",role," signature damage over 6s ",variant_hits)
	# Actual persistent twin-well state and line damage survive serialization.
	var s=fixture(2,0)
	var p:Dictionary=s.players[1];s.lv=5;s.unlock_forms(p);s.choose_form(1,2)
	s.add_player(2,0,1);s.players[2].p=Vector2(170.,70.)
	s.set_input(1,Vector2.ZERO,Vector2.RIGHT,true,false)
	for i in 45:s.t+=1./60.;s.update_player(1,1./60.)
	var f:=Wire.unpack(Wire.pack(s.frame(),2))
	var g:Dictionary=f.players[1].attached_fx.gravity
	check(g.centers.size()==2 and float(g.left)>0. and float(g.duration)>0.,"two well centers and lifetime on remote wire")
	var lobby:=Lobby.new()
	lobby.add(1,2,1);lobby.add(44,2,0)
	check(lobby.entries[44].role==-1 and not lobby.ready(44,true),"duplicate at join rejected")
	check(not lobby.select(44,2,2),"occupied role rejected")
	check(lobby.select(44,7,2) and lobby.ready(44,true),"guest can select free role")
	check(not lobby.can_start(),"no start until both ready")
	check(not lobby.select(1,7,0),"host cannot steal ready guest's role")
	check(lobby.ready(1,true) and lobby.can_start(),"both distinct and ready")
	check(lobby.select(1,0,1) and not lobby.can_start(),"changing kit resets readiness")
	lobby.entries.erase(44);check(not lobby.can_start(),"disconnect resets start condition")
	print("R8 IDENTITY ",passed," PASS / ",failed," FAIL")
	quit(1 if failed>0 else 0)
