extends SceneTree
# One hour of simulated time at the original 10 Hz stress-test step. R5 has a
# real end state: start a fresh legal run after a wipe rather than advancing
# the dead party. A separate late-checkpoint stress point covers endless pace.
const Sim=preload("res://src/simulation.gd")
func fresh_run(n:int=0):
	var s=Sim.new()
	s.seed_value=177424+n;s.rng.seed=s.seed_value
	s.add_player(1,0,0);s.add_player(2,1,1)
	s.set_autoup(1,true);s.set_autoup(2,true)
	return s
func _initialize()->void:
	var s=fresh_run()
	var peak:=Vector3i()
	var start:=Time.get_ticks_msec()
	var losses:=0;var kills:=0;var max_level:=1;var elapsed:=0.
	var latest:Dictionary={}
	for n in range(60*60*10+1):
		for id:int in [1,2]:
			var a:=float(n)*.014+float(id-1)*.43
			s.set_input(id,Vector2.from_angle(a)*.58,Vector2.RIGHT,true,false)
		s.step(.1)
		elapsed+=.1
		peak=Vector3i(maxi(peak.x,s.mobs.size()),maxi(peak.y,s.shots.size()),maxi(peak.z,s.gems.size()))
		max_level=maxi(max_level,s.lv)
		if not s.defeated and n%100==0:latest=s.checkpoint().duplicate(true)
		if n%6000==0:print("SOAK elapsed=",roundi(elapsed)," run=",losses+1," kills=",kills+s.kills," pop=",s.mobs.size()," ms=",Time.get_ticks_msec()-start)
		for p in s.players.values():
			if not Vector2(p.p).is_finite() or not is_finite(p.hp):quit(5);return
		if s.defeated:
			var end:float=s.t
			s.step(.1)
			if not is_equal_approx(end,s.t):quit(7);return
			kills+=s.kills;losses+=1;s=fresh_run(losses)
	kills+=s.kills
	if latest.is_empty():quit(8);return
	var restored=Sim.new();restored.load_checkpoint(latest);restored.add_player(1,0,0);restored.add_player(3,0,1)
	if abs(restored.t-latest.t)>.001 or restored.lv!=latest.lv or restored.kills!=latest.kills or restored.players[3].ranks!=latest.slots[1].ranks:quit(8);return
	# Stress late timing, not a claim that a test bot survived an hour.
	var late=latest.duplicate(true);late.t=3600.;late.pack_cd=.1;late.elite_cd=.1
	var tail=Sim.new();tail.load_checkpoint(late);tail.add_player(1,0,0);tail.add_player(3,0,1)
	for n in 180:
		tail.set_input(1,Vector2.RIGHT,Vector2.RIGHT,true,false);tail.set_input(3,Vector2.RIGHT,Vector2.RIGHT,true,false);tail.step(.1)
		peak=Vector3i(maxi(peak.x,tail.mobs.size()),maxi(peak.y,tail.shots.size()),maxi(peak.z,tail.gems.size()))
		if tail.hazards.size()>tail.artillery_hazard_limit():quit(6);return
	if elapsed<3600 or max_level<3 or kills<500 or peak.x>116 or peak.y>142 or peak.z>90 or tail.t<=3600.:quit(6);return
	print("SOAK PASS simulated=",roundi(elapsed)," defeated_runs=",losses," kills=",kills," max_lv=",max_level," peaks=",peak," runtime_ms=",Time.get_ticks_msec()-start," save_load=ok late_spawn=ok")
	quit()

