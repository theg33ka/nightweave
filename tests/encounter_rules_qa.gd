extends SceneTree
# Targeted rules, no disk/network writes or player save mutation.
const Sim=preload("res://src/simulation.gd")
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _initialize()->void:
	var solo=Sim.new()
	solo.add_player(1,0,0)
	solo.hit_player(solo.players[1],10000.,Vector2.ZERO,1.)
	check(solo.defeated and solo.frame().get("defeated",false),"Solo defeat must latch on zero HP")
	var ended:float=solo.t
	for n in 360:solo.step(1./60.)
	check(is_equal_approx(ended,solo.t) and solo.players[1].down>0 and not solo.upgrade_waiting(),"No auto-respawn, unpause, or post-end simulation")
	var coop=Sim.new()
	coop.add_player(1,0,0);coop.add_player(2,1,1)
	var a:Dictionary=coop.players[1];var b:Dictionary=coop.players[2]
	b.p=Vector2(350.,0.)
	coop.hit_player(a,1000.,b.p,1.)
	for n in 400:coop.update_player(1,1./60.)
	check(not coop.defeated and a.hp==0. and is_equal_approx(a.down,3.),"Remote ally cannot resurrect without contact")
	b.p=Vector2(40,0)
	for n in 55:coop.update_player(1,1./60.)
	check(a.down>1.9 and a.down<2.2,"Rescue progress over time in range")
	var progress:float=a.down
	var snap:Dictionary=coop.checkpoint()
	var restored=Sim.new();restored.load_checkpoint(snap);restored.add_player(1,0,0);restored.add_player(2,1,1)
	check(restored.players[1].hp==0. and is_equal_approx(restored.players[1].down,progress),"In-progress rescue round-trips checkpoint without free HP")
	restored.remove_player(1);restored.add_player(27,0,0)
	check(restored.players[27].hp==0. and is_equal_approx(restored.players[27].down,progress),"Reconnecting same slot still requires ally")
	var legacy:Dictionary=snap.slots[0].duplicate(true);legacy.erase("down")
	restored.restore_one(27,legacy)
	check(restored.players[27].down==0. and is_equal_approx(restored.players[27].hp,12.),"Older v2 checkpoints without down field load with original floor")
	var injured:Dictionary=snap.slots[1].duplicate(true);injured.hp=.31
	restored.restore_one(2,injured)
	check(is_equal_approx(restored.players[2].hp,.31),"Saving and reloading low HP is not a free heal")
	b.hit_age=.08;coop.update_player(1,1./60.)
	check(is_equal_approx(a.down,progress),"A just-hit rescuer cannot immediately channel")
	b.hit_age=999.
	b.p=Vector2(350.,0.);coop.update_player(1,1./60.)
	check(is_equal_approx(a.down,3.),"Break in contact interrupts rescue")
	b.p=Vector2(40.,0.)
	for n in 182:coop.update_player(1,1./60.)
	check(a.down==0. and a.hp>0. and a.hp<=a.maxhp*.41 and a.inv>1.65,"Completed rescue restores bounded health and protection")
	coop.hit_player(a,1000.,b.p,1.);coop.hit_player(b,1000.,b.p,1.)
	check(coop.defeated and coop.frame().defeated,"Last standing partner going down ends duo")
	var s=Sim.new();s.add_player(1,1,0);s.t=165.;s.rng.seed=1234
	s.spawn(Vector2.ZERO,4);var mid=s.mobs.keys()[0];var m=s.mobs[mid]
	m.p=Vector2(140,0);m.phase=0;m.timer=0.
	var d:Vector2=s.players[1].p-m.p
	var stationary:Vector2=s.special_motion(m,d,s.players[1],.01)
	check(stationary==Vector2.ZERO and m.phase==1 and int(s.frame().mobs[1].y)==6,"Dash warning in public frame before movement")
	var head:Vector2=m.heading
	s.players[1].p=Vector2(0,200.)
	for i in 25:s.special_motion(m,s.players[1].p-m.p,s.players[1],.02)
	check(m.phase==1 and head==m.heading,"Windup locks direction: dodge changes outcome")
	s.spawn(Vector2.ZERO,5);var bell:Dictionary=s.mobs.values().back()
	bell.chant=.01;bell.p=s.players[1].p+Vector2(265,0);s.special_motion(bell,s.players[1].p-bell.p,s.players[1],.02)
	check(s.hazards.size()==1 and is_equal_approx(s.hazards[0].age,0.) and s.hazards[0].p==s.players[1].p,"Bell initially paints warning on ground, not instant damage")
	for i in 30:s._mark_ground(Vector2(50*i,40),40.,0.,13.)
	check(s.hazards.size()==s.artillery_hazard_limit(),"Warnings respect cap")
	print("R5 encounter rules checks=",checks," errors=",failures)
	quit(1 if failures>0 else 0)
