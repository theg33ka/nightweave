extends SceneTree
const Sim=preload("res://src/simulation.gd")
const Wire=preload("res://src/wire.gd")
const Power=preload("res://src/hero_power.gd")
func _initialize():
	for mask in 8:
		var s=Sim.new()
		s.add_player(1,0,0)
		s.add_player(23,7,1)
		var p=s.players[23]
		p.form_mask=mask
		for x in [100,180]:
			s.spawn(p.p,3)
			s.mobs.values().back().p=p.p+Vector2(x,0)
		Power.starlight(s,p,.6,{"auto":true})
		for enemy in s.mobs.values():
			if enemy.hp>=170:quit(1);return
		if s.hero_fx.size()!=1+(mask&1)+((mask>>1)&1):quit(2);return
		if p.hero.star_cd!=(2.5 if mask&4 else 3.4):quit(3);return
		var data=Wire.unpack(Wire.pack(s.frame(),23))
		if data.players[23].role!=7 or data.hero_fx[0].k!=7:quit(4);return
		var restored=Sim.new()
		restored.load_checkpoint(s.checkpoint())
		restored.add_player(33,0,1)
		if restored.players[33].role!=7 or restored.players[33].form_mask!=mask:quit(5);return
	print("VEGA PASS 8 masks, piercing, cooldown, guest snapshot and slot restore")
	quit()
