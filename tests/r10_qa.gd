extends SceneTree
const S=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
const P=preload("res://src/hero_power.gd")
const T=preload("res://src/class_traits.gd")
const Gate=preload("res://net/pause_gate.gd")
const UI=preload("res://src/interface.gd")
var fail:=0
func check(ok:bool,what:String)->void:
	if not ok:fail+=1;printerr("FAIL "+what)
func _initialize()->void:call_deferred("test")
func mob(s,at:Vector2)->int:
	s.spawn(Vector2.ZERO,2);var k:int=s.mobs.keys().back();s.mobs[k].p=at;s.mobs[k].hp=1000.;s.mobs[k].max=1000.;return k
func test()->void:
	var gate=Gate.new();root.add_child(gate);gate.begin_session();gate.set_manual(true);check(gate.blocks_simulation(),"pause blocks");gate.set_manual(false);check(gate.get_status().phase=="live" and not gate.blocks_simulation(),"solo instant resume")
	gate.end_session()
	var s=S.new();s.add_player(1,4,0);var p:Dictionary=s.players[1]
	var hp0:float=p.maxhp;p.hp-=10.;s.gain(s.threshold())
	check(p.maxhp==hp0+2. and p.hp==hp0-8.,"level hp gain")
	var saved:Dictionary=s.export_one(p);var loaded=S.new();loaded.lv=s.lv;loaded.add_player(1,4);loaded.restore_one(1,saved)
	check(loaded.players[1].maxhp==p.maxhp and loaded.players[1].hp==p.hp,"HP growth not duplicated on restore")
	for role in range(7):
		for card in [1,3,4,9,10,16,22]:check(not U.allowed_for(card,role),"mage has no projectile upgrade")
	check(U.allowed_for(16,7),"sniper still has projectile fan")
	for role in 8:check(U.allowed_for(U.RADIUS_CARD,role),"all heroes can expand radii")
	s=S.new();s.add_player(1,4,0,0);p=s.players[1];p.hero={"fire":true,"auto":false,"cd":0.}
	var near:=mob(s,Vector2(-80,0));var edge:=mob(s,Vector2(130,0))
	P.thorn(s,p,.1);check(s.mobs[near].hp<1000. and s.mobs[edge].hp==1000.,"aura hits behind, not outside")
	p.ranks[U.RADIUS_CARD]=5;p.hero.cd=0.;P.thorn(s,p,.1)
	check(s.mobs[edge].hp<1000.,"radius expands aura")
	check(s.frame().players[1].attached_fx.aura.radius>140.,"actual attached aura radius")
	s=S.new();s.add_player(1,5,0);p=s.players[1];p.ranks[25]=1
	edge=mob(s,Vector2(65,0));s.area(Vector2.ZERO,52.,10.,5);check(s.mobs[edge].hp==1000.,"mine base radius")
	p.ranks[43]=5;s.area(Vector2.ZERO,52.,10.,5);check(s.mobs[edge].hp<1000.,"mine expanded by same stat")
	s=S.new();s.add_player(1,0,0);p=s.players[1];p.ranks[27]=1;p.ranks[43]=5
	edge=mob(s,Vector2(95,0));T.ward_pop(s,p,Vector2.ZERO);T.tick(s,p,1,.05,Vector2.ZERO);check(s.mobs[edge].hp<1000.,"bastion expanded by same stat")
	var ui=UI.new();root.add_child(ui);await process_frame;ui.enter();ui.pause_view({"phase":"paused","local_manual":true});await process_frame
	var shade:Control=ui.veil.get_child(0)
	check(shade.get_global_rect().encloses(root.get_visible_rect()),"pause shade covers viewport")
	if not OS.get_cmdline_user_args().is_empty():
		var out:=OS.get_cmdline_user_args()[0]
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(out.path_join("wide-pause.png"))
	print("R10 GAMEPLAY FAIL=",fail)
	quit(1 if fail else 0)
