extends SceneTree
const Sim=preload("res://src/simulation.gd")
const Wire=preload("res://src/wire.gd")
func _initialize()->void:
	var s:=Sim.new();s.rng.seed=123;s.add_player(1,0,0);s.add_player(2,1,1,2)
	for i in range(116):s.spawn(Vector2.ZERO,i%4)
	for i in range(142):s.shot(Vector2(s.rng.randf_range(-500,500),s.rng.randf_range(-350,350)),Vector2.from_angle(s.rng.randf()*TAU),i%4,8)
	for i in range(90):s.loot(Vector2(s.rng.randf_range(-500,500),s.rng.randf_range(-350,350)),i%9+1)
	for i in range(36):
		var a:=Vector2(i*7-20,50)
		var k:String=Wire.HERO_FX[i%Wire.HERO_FX.size()]
		var b:=Vector2(70,i) if i%Wire.HERO_FX.size()>=7 else a+Vector2(120,-55)
		s.hero_fx.append({"k":i%7,"kind":k,"a":a,"b":b,"life":.33,"max":.75})
	var f=s.frame();var begin=Time.get_ticks_usec()
	var packet=Wire.pack(f,2);var f2=Wire.unpack(packet)
	if f2.hero_fx.size()!=36 or f2.hero_fx[35].kind!=s.hero_fx[35].kind or Vector2(f2.hero_fx[35].b).distance_to(s.hero_fx[35].b)>.1 or f2.mobs.size()!=348 or f2.shots.size()!=426 or f2.gems.size()!=180 or f2.mobs[0].distance_to(f.mobs[0])>.1 or f2.shots[1]!=f.shots[1] or f2.players[2].weapon!=2:quit(3);return
	for i in range(100):
		var q=Wire.pack(f,2);Wire.unpack(q)
	print("WIRE PASS full-load actors=116/142/90 raw=",var_to_bytes(f).size()," packet=",packet.size()," payload_kB_per_s=",packet.size()*15*.001," pack+unpack_ms=",float(Time.get_ticks_usec()-begin)/101000.)
	quit()
