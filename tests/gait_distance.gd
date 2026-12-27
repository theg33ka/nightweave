extends SceneTree
const Motion=preload("res://assets/heroes/hero_motion.gd")
const Sim=preload("res://src/simulation.gd")
const Art=preload("res://art/arena_art.gd")
const Heroes=preload("res://src/heroes.gd")

func _initialize():
	call_deferred("test")

func test():
	var art=Art.new()
	root.add_child(art)
	art.hide()
	for role in range(8):
		var sim=Sim.new()
		sim.add_player(1,role,0)
		# Reset timestamp and renderer in each role.
		art.set_frame(sim.frame(),1)
		for j in 60:
			sim.set_input(1,Vector2.RIGHT,Vector2.RIGHT,false,false)
			sim.step(1.0/60)
			art.set_frame(sim.frame(),1)
		var d:=float(art._run_distance.get(1,-1.0))
		var expected:=float(Heroes.HEROES[role].speed)
		if absf(d-expected)>1.0:
			push_error("Bad gait distance %s vs %s"%[d,expected])
			quit(2)
			return
		var col:=Motion.run_column({"run_distance":d},100.)
		if Motion.run_column({"run_distance":d},500.)!=col:
			quit(3)
			return
		sim.set_input(1,Vector2.ZERO,Vector2.RIGHT,false,false)
		for j in 20:
			sim.step(1.0/60)
			art.set_frame(sim.frame(),1)
		if absf(float(art._run_distance[1])-d)>0.01:
			push_error("Idle advanced running cycle")
			quit(4)
			return
		print("GAIT role=",role," speed=",expected," cadence=",expected*4.0/Motion.RUN_STRIDE," frames/sec")
	art.queue_free()
	print("PASS distance-driven gait, all 8 roles, stationary freeze and wall-clock independence")
	quit()
