extends SceneTree
const Sim=preload("res://src/simulation.gd")
const HERO=preload("res://src/heroes.gd")
func _initialize()->void:
	for h in range(8):
		var s:=Sim.new()
		s.add_player(1,h)
		s.set_autoup(1,false)
		var p = s.players[1]
		assert(p.role==h and p.weapon==HERO.HEROES[h].weapon and p.hp==HERO.HEROES[h].hp and p.form_mask==0)
		while s.lv<5:s.gain(s.threshold())
		assert(p.evolve==[0,1,2],"first offer")
		s.choose_form(1,2)
		assert(p.form_mask==4 and p.form==1 and p.evolve.is_empty(),"third form first")
		while s.lv<22:s.gain(s.threshold())
		assert(p.evolve.is_empty() and p.form_mask==4 and p.form==1,"one exclusive form")
		s.choose_form(1,0)
		assert(p.form_mask==4)

		for n in range(1200):
			s.set_input(1,Vector2.from_angle(n*.015)*.6,Vector2.RIGHT,true,false)
			s.step(.1)
		var restore:=Sim.new()
		restore.load_checkpoint(s.checkpoint());restore.add_player(1,0)
		assert(restore.players[1].role==h and restore.players[1].form_mask==4 and restore.players[1].form==1)
		print("HERO ",HERO.HEROES[h].id," PASS (one of three exclusive forms, simulation, checkpoint) kills=",s.kills)
	print("ALL 8 HEROES PASS")
	quit()
