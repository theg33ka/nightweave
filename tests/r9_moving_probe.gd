extends SceneTree
const S=preload("res://src/simulation.gd")
func _initialize()->void:
	for move in [true]:
		for seed_id in [710,711,712]:
			var s=S.new();s.seed_value=seed_id;s.rng.seed=seed_id;s.add_player(1,0,0,1);s.add_player(2,1,1,0);s.set_autoup(1,true);s.set_autoup(2,true)
			for tick in 43200:
				var a:=Vector2.from_angle(float(tick)/60.*.11)
				var p:Dictionary=s.players[1];var q:Dictionary=s.players[2]
				s.set_input(1,a,Vector2.RIGHT,true,false)
				var follow:Vector2=(Vector2(p.p)+Vector2(45,28)-Vector2(q.p)).limit_length(100.)/100.
				s.set_input(2,(a+follow).limit_length(1.),Vector2.RIGHT,true,false)
				s.step(1./60.)
				if s.defeated:break
			print("MOVING DUO ",seed_id," time ",s.t," lv ",s.lv," hp ",s.players[1].hp,"/",s.players[2].hp)
	quit()
