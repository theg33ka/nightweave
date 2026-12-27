extends RefCounted

# Host-authoritative arena. Every actor, projectile and drop is bounded;
# time and experience keep advancing without a final wave or level cap.
const Heroes=preload("res://src/heroes.gd")
const Powers=preload("res://src/hero_power.gd")
const Weapons=preload("res://src/weapons.gd")
const Kits=preload("res://src/loadouts.gd")
const KitCombat=preload("res://src/kit_combat.gd")
const Upgrades=preload("res://src/upgrades.gd")
const Traits=preload("res://src/class_traits.gd")
const Motion=preload("res://src/motion_model.gd")
const MILESTONES=[5]
const CARDS=Upgrades.COMMON
# Simulation kinds 0..5 retain their existing meaning. 6 = grave
# guardian, 7 = flutter wisp. Frame ID 6 remains the sicklewing tell;
# guardian and wisp use frame IDs 7/8 respectively.
const TOLLKEEPER:=5
const GRAVE_GUARDIAN:=6
const FLUTTER_WISP:=7
const MOB_HP=[11.,7.,37.,170.,47.,84.,95.,8.5]
const MOB_SPEED=[45.,70.,33.,36.,84.,46.,28.,132.]
const MOB_BITE=[7.,5.,12.,16.,12.,6.,17.,8.]
const MOB_CONTACT=[17.,14.,26.,34.,17.,23.,31.,11.]
const MOB_SHOT_RADIUS=[13.,12.,22.,30.,17.,22.,32.,11.]
const MOB_XP=[1,1,3,12,2,3,5,1]
const MOB_LIMIT:=116
const HOMING_INITIAL_DELAY:=.16
const HOMING_STRAIGHT_DISTANCE:=40.
const HOMING_TURN_SPEED:=TAU*1.35
const SHOT_LAUNCH_LIFE:=.50
const SHOT_LAUNCH_LIMIT:=24

var t := 0.0
var kills := 0
var defeated:=false
const RESCUE_TIME:=3.0
const RESCUE_RADIUS:=112.
var lv := 1
var xp := 0.0
var earned := 0
var players := {}
var mobs := {}
var shots := {}
var shot_launches:Array=[]
var gems := {}
var sparks:Array = []
var hazards:Array = []
var hero_fx:Array=[]
var damage_events:Array=[]
var damage_serial:=0
var cells:Dictionary={}
var first_wave:=true
var harvest_cd:=13.0
var elite_kills:=0
var relics:=0
var orbit_s:=0.
var last_surge:=0
var keys := {}
var next_id := 0
var spawn_cd := 0.0
var elite_cd := 0.0
var pack_cd:=66.0
var pack_number:=0
var rng := RandomNumberGenerator.new()
var pickup_cd := 0.0
var seed_value:int
var owner_stats := [null,null]
var sound_cues := [0,0,0,0]
var net_tick:int = 0

func _init() -> void:
	rng.randomize()
	seed_value = rng.randi_range(1,1000000000)
	rng.seed = seed_value
	elite_cd = 72.0

func guid() -> int:
	next_id = (next_id+1) % 5000000
	return next_id

func threshold() -> float:
	return 5.5 + lv*2.5 + sqrt(float(lv))*1.6 + 4.7*maxi(0,lv-10) + .68*pow(float(maxi(0,lv-10)),1.78)

func season() -> int:
	return int(t/25.0) % 4

func add_player(id:int,role:int,slot:int=0,weapon:int=-1) -> void:
	var position := Vector2.ZERO if players.is_empty() else Vector2(players.values()[0].p)+Vector2(45,28)
	var p = {"form":0,"form_mask":0,"form_recent":-1,"evolve":[],"hero":{},"form_age":999.,"moving":false,"move_dir":Vector2.RIGHT,"action_age":999.,"hit_age":999.,"p":position,"f":Vector2.RIGHT,"hp":70.,"maxhp":70.,"role":clampi(role,0,7),"down":0.,"inv":3.0,"cd":0.1,"batcd":0.5,"orbcd":1.1,"lancecd":0.8,"pulsecd":1.5,"ranks":[],"fired":0,"healcd":0.0,"clip":6,"reloading":0.0,"weapon":role,"cards":[],"card_rarity":[],"offer_seq":0,"blink_cd":0.,"blink_id":0,"orbit_cd":0.,"life_cd":0.,"burst_cd":0.,"step_charge":0.,"mine_cd":0.,"mines":[],"kit_curses":{},"kit_decoys":[],"pending":0,"migration_credits":0,"retired_ranks":{},"class_state":{"cd":0.,"guard_cd":0.,"travel":0.},"class_casts":0,"slot":slot,"autoup":false}
	p.ranks.resize(Upgrades.COUNT)
	p.ranks.fill(0)
	p.weapon=clampi(weapon if weapon>=0 else 0,0,2)
	p.clip=Kits.clip(int(p.role),int(p.weapon))
	p.maxhp=Upgrades.max_health(int(p.role),p.ranks,lv)
	p.hp=p.maxhp
	players[id] = p
	keys[id] = {"m":Vector2.ZERO,"a":Vector2.RIGHT,"auto":true,"fire":false}
	if owner_stats[slot] is Dictionary:
		restore_one(id,owner_stats[slot])
	else:
		p.pending = lv-1
		if p.pending>0:offers(p)
	unlock_support(p)
	unlock_forms(p)
	# Persisted explicit auto-choice also applies to the restored credit
	# balance, including exact R6 rank reallocation. Manual stays manual.
	if p.autoup:set_autoup(id,true)

func unlock_support(p:Dictionary)->void:
	var first:=Upgrades.TRAIT_START+2*int(p.role)
	if lv>=3:p.ranks[first]=maxi(int(p.ranks[first]),mini(3,1+int((lv-3)/9)))
	if lv>=9:p.ranks[first+1]=maxi(int(p.ranks[first+1]),mini(3,1+int((lv-9)/9)))

func unlock_forms(p:Dictionary)->void:
	var n:=0
	for milestone in MILESTONES:
		if lv>=milestone:n+=1
	p.evolve=[]
	if n<=int(p.form) or int(p.form_mask)!=0:return
	for i in range(3):
		if (int(p.form_mask)&(1<<i))==0:p.evolve.append(i)
	if p.autoup:
		var prefer:int=[0,0,0,0,1,0,1,0][p.role]
		var selected:int=prefer if p.evolve.has(prefer) else int(p.evolve[0])
		apply_form(p,selected)
func apply_form(p:Dictionary,index:int)->void:
	if index<0 or index>2 or int(p.form_mask)!=0 or not p.evolve.has(index):return
	p.form_mask=int(p.form_mask)|(1<<index)
	p.form+=1;p.form_age=0.;p.form_recent=index
	p.hero["just_unlocked"]=p.form
	drop_fx(p.p,3,.8)
	unlock_forms(p)
func choose_form(id:int,index:int)->void:
	if players.has(id):apply_form(players[id],index)

func remove_player(id:int) -> void:
	if players.has(id):
		owner_stats[int(players[id].slot)] = export_one(players[id])
	players.erase(id)
	keys.erase(id)
	
func set_input(id:int,move:Vector2,aim:Vector2,auto_aim:bool,fire:bool) -> void:
	if not players.has(id) or not move.is_finite() or not aim.is_finite(): return
	keys[id] = {"m":move.limit_length(1.),"a":aim.normalized(),"auto":auto_aim,"fire":fire}

# Choices remain available even while enemies and the clock advance.
# Exactly one offered set is held per owner; additional earned levels are
# scalar credits, not rerolls or allocated menu instances.
func upgrade_waiting()->bool:
	return selection_pending()

func selection_pending()->bool:
	if defeated:return false
	for p in players.values():
		if not p.autoup and (int(p.pending)>0 or not p.evolve.is_empty()):return true
	return false

func offers(p:Dictionary)->void:
	var general:Array=[]
	var personal:Array=[]
	for i in Upgrades.COUNT:
		if i==Upgrades.TRANSFORM or Upgrades.is_trait(i):continue
		if not Upgrades.SHARED_PASSIVE.has(i) and i not in [14,15] and lv<7:continue
		if not Upgrades.eligible(i,p):continue
		if Upgrades.is_personal(i):personal.append(i)
		else:general.append(i)
	var picked:Array=[]
	# Always make a personal build possible, without forcing a personal choice.
	if not personal.is_empty():
		var starter_trait:int=Upgrades.TRAIT_START+2*int(p.role)
		# Every starter sees their new class's real active branch early;
		# still never force the player to choose it.
		if lv<=4 and personal.has(starter_trait) and Upgrades.rnk(p.ranks,starter_trait)==0:picked.append(starter_trait);personal.erase(starter_trait)
		else:picked.append(personal.pop_at(rng.randi_range(0,personal.size()-1)))
	# One continuing branch can surface, while the other general choice
	# remains random and the personal option is never forced.
	var follow:=Upgrades.linked_offers(p)
	if not follow.is_empty() and rng.randf()<.65:
		var candidate:int=follow[rng.randi_range(0,follow.size()-1)]
		if general.has(candidate):picked.append(candidate);general.erase(candidate)
	for n in range(4-picked.size()):
		if general.is_empty():break
		picked.append(general.pop_at(rng.randi_range(0,general.size()-1)))
	# This pool has fourteen general upgrades, so a normal run always has 3 offers.
	# In extreme endless runs, allow any still-valid personal card to fill a vacancy.
	while picked.size()<4 and not personal.is_empty():
		picked.append(personal.pop_at(rng.randi_range(0,personal.size()-1)))
	for n in range(picked.size()-1,0,-1):
		var j:=rng.randi_range(0,n)
		var tmp=picked[n]
		picked[n]=picked[j]
		picked[j]=tmp
	p.cards=picked
	if picked.is_empty():p.pending=0;p.migration_credits=0 # exhausted legal pool cannot deadlock
	p.card_rarity=[]
	for i in picked.size():
		var rarity:=0 if int(p.get("migration_credits",0))>0 else Upgrades.roll_rarity(rng)
		p.card_rarity.append(rarity)
	p.offer_seq=int(p.get("offer_seq",0))+1

func rollable(id:int)->int:
	var p=players[id]
	if p.cards.is_empty():offers(p)
	if p.cards.is_empty():return -1
	return int(p.cards[rng.randi_range(0,p.cards.size()-1)])

func set_autoup(id:int,on:bool)->void:
	if not players.has(id):return
	var p=players[id]
	p.autoup=on
	if on:
		unlock_forms(p)
		while p.pending>0:
			var card:=rollable(id)
			if card<0:break
			choose(id,card)

func choose(id:int,card:int,serial:int=-1)->void:
	if not players.has(id):return
	var p=players[id]
	if serial>=0 and int(p.offer_seq)!=serial:return
	var index:int=p.cards.find(card)
	if p.pending<=0 or index<0 or card<0 or card>=Upgrades.COUNT:return
	if not Upgrades.eligible(card,p):offers(p);return
	var rarity:int=0 if int(p.get("migration_credits",0))>0 else (int(p.card_rarity[index]) if index<p.card_rarity.size() else 0)
	var amount:=Upgrades.grant(card,int(p.role),int(p.ranks[card]),rarity)
	if amount<=0:
		# A migrated old offer may have become capped. Keep the pending
		# choice, issue a valid new serial or clear it if the pool is exhausted.
		offers(p)
		return
	p.ranks[card]+=amount
	if card==7:
		p.maxhp+=8*amount
		p.hp=minf(p.maxhp,p.hp+17*amount)
	p.pending-=1
	if int(p.get("migration_credits",0))>0:p.migration_credits-=1
	p.cards=[]
	p.card_rarity=[]
	if p.pending>0:offers(p)

func gain(amt:float) -> void:
	xp+=amt
	while xp>=threshold():
		xp-=threshold()
		lv+=1
		earned+=1
		sound_cues[3]+=1
		for id in players:
			var p=players[id]
			p.maxhp+=2.
			if p.down<=0.:p.hp=minf(p.maxhp,p.hp+2.)
			unlock_support(p)
			unlock_forms(p)
			p.pending+=1
			if p.cards.is_empty():offers(p)
			if p.autoup:choose(id,rollable(id))

func drop_fx(p:Vector2,kind:int,life:float=0.25) -> void:
	if sparks.size()<70:sparks.append({"p":p,"k":kind,"life":life})

# Time does most of the pacing; the capped level bonus cannot negate a good
# build. Threat enters via enemy roles and formations, not global player nerfs.
func pressure()->float:
	return .24*smoothstep(45.,300.,t)+.34*smoothstep(300.,660.,t)+.42*smoothstep(660.,1260.,t)

# Artillery has its own difficulty curve. The general pressure reaches its
# ceiling before 30 minutes, so extend it smoothly through the late game.
func artillery_stage()->float:
	return smoothstep(300.,1800.,t)

func artillery_shooter_limit()->int:
	return 2+int(t>=120.)+roundi(15.*artillery_stage())

func artillery_spawn_limit()->int:
	return artillery_shooter_limit()+1+int(t>=900.)

func artillery_range()->float:
	return lerpf(320.,520.,artillery_stage())

func artillery_hazard_limit()->int:
	# Separate ring and caster budgets: late double volleys may add rings,
	# but may not displace the cap on simultaneous distinct attackers.
	return artillery_shooter_limit()+roundi(6.*artillery_stage())

func artillery_count()->int:
	var count:=0
	for m in mobs.values():
		if int(m.k)==TOLLKEEPER:count+=1
	return count

func artillery_can_cast(source:int)->bool:
	var active:Dictionary={}
	for h in hazards:
		var owner:=int(h.get("caster",-1))
		if owner==source:return false
		if owner>=0:active[owner]=true
	return active.size()<artillery_shooter_limit() and hazards.size()<artillery_hazard_limit()

func artillery_mark(origin:Vector2,at:Vector2,radius:float,age:float,amount:float,source:int)->bool:
	return _mark_ground(origin+(at-origin).limit_length(artillery_range()),radius,age,amount,false,origin,source)

func spawn(near:Vector2,kind:int=-1,bearing:float=-999.) -> void:
	if mobs.size()>=MOB_LIMIT:return
	var stage:=pressure()
	var k:=kind
	if k<0:
		var r:=rng.randf()
		var cutters:float=0.0 if t<85. else .06+.19*stage
		# Solo receives fewer simultaneous high-contrast specialist types;
		# even a short-range heroine can make space by reading them.
		var mixed:float=1. if players.size()>1 else lerpf(.40,.64,smoothstep(310.,760.,t))
		var wisps:float=0.0 if t<32. else (.067+.043*stage)*mixed
		var guardians:float=0.0 if t<80. else (.065+.03*stage)*mixed
		# Wisp is dangerous if ignored but fragile; the slow guardian
		# absorbs space, not health through an invisible modifier.
		var throwers:float=0. if t<75. else lerpf(.045,.19,artillery_stage())*mixed
		if artillery_count()>=artillery_spawn_limit():throwers=0.
		if r<throwers:k=TOLLKEEPER
		elif r<throwers+wisps:k=FLUTTER_WISP
		elif r<throwers+wisps+guardians:k=GRAVE_GUARDIAN
		elif r<throwers+wisps+guardians+cutters:k=4
		elif r<throwers+wisps+guardians+cutters+.25:k=1
		else:k=2 if t>24. and r>.89-.11*stage else 0
	# Explicit formation spawns must respect the same population limit.
	if k==TOLLKEEPER and artillery_count()>=artillery_spawn_limit():return
	var unit:=Vector2.from_angle(rng.randf()*TAU if bearing< -900. else bearing)
	var dist:=rng.randf_range(235.,380.) if t<2. else rng.randf_range(365.,495.)
	var pos:=near+unit*dist
	# A separated partner must not receive the other player's spawns in their lap.
	for player in players.values():
		if player.down<=0 and Vector2(player.p).distance_squared_to(pos)<200.*200.:
			unit=-unit
			pos=near+unit*dist
			break
	var hp_mult:=1.+.18*sqrt(t/60.)+.95*stage+1.15*smoothstep(220.,650.,t)+minf(.55,.009*maxf(0.,lv-4))+4.4*smoothstep(720.,1390.,t)+.38*maxf(0.,(t-1350.)/60.)
	var hp:=float(MOB_HP[k])*hp_mult
	var id:=guid()
	mobs[id]={"id":id,"p":pos,"k":k,"hp":hp,"max":hp,"speed":float(MOB_SPEED[k])*rng.randf_range(.91,1.10)*(1.+.18*stage+.44*smoothstep(780.,1390.,t)),"f":unit.angle(),"bite":.4,"offset":rng.randf()*TAU,"vel":Vector2.ZERO,"chant":rng.randf_range(2.,4.)}
	if k==4:
		var m:Dictionary=mobs[id]
		m.side=1. if id%2==0 else -1.;m.phase=0;m.timer=rng.randf_range(.82,1.32);m.heading=unit
	elif k==TOLLKEEPER:
		mobs[id].chant=rng.randf_range(.9,1.8)

func paced_spawn()->void:
	var group:Array=[]
	for p in players.values():
		if p.down<=0:group.append(p)
	if group.is_empty():return
	var pivot:Dictionary=group[rng.randi_range(0,group.size()-1)]
	if mobs.size()<MOB_LIMIT-9:spawn(pivot.p)
	var stage:=pressure()
	var phase_mult:float=[1.,.94,.83,1.21][season()]
	var opening_pressure:=1.+(.14 if players.size()>1 else .09)*smoothstep(48.,155.,t)*(1.-smoothstep(300.,510.,t))
	var pressure_rate:float=(1.03+.36*sqrt(t/40.)+2.75*stage+.013*mini(lv,45))*(1.+(.75+.48*stage)*(group.size()-1))*opening_pressure*(1.+.45*smoothstep(150.,570.,t))
	# Carry fractional overshoot to avoid frame-rate-dependent spawn rate.
	spawn_cd+=maxf(.068,phase_mult/pressure_rate)

func reinforce()->void:
	var group:Array=[]
	for p in players.values():
		if p.down<=0:group.append(p)
	if group.is_empty():return
	var stage:=pressure()
	var leader:Dictionary=group[pack_number%group.size()]
	var pivot:Vector2=leader.p
	var axis:=rng.randf_range(-PI,PI)
	# Late reinforcements approach from a visible arc across the current lane.
	# There is always a free side; direction is sampled only when the pack spawns.
	if t>=290. and bool(leader.moving) and pack_number%3!=0:
		axis=Vector2(leader.move_dir).angle()+rng.randf_range(-.5,.5)
	# A crescent, not a closed circle: one side is always open for a runner.
	var n:int=2+int(stage*5.)+group.size()-1
	for j in n:
		var angle:float=axis+lerpf(-.72,.72,float(j)/maxf(1.,n-1))
		var pack_kind:int=4 if j==0 or (stage>.66 and j==n-1) else (2 if j%2==0 else 1)
		if j==1 and pack_number%2==0 and (group.size()>1 or (t>=115. and pack_number%4==0)):pack_kind=FLUTTER_WISP
		elif t>=95. and j==1 and pack_number%2==1:pack_kind=GRAVE_GUARDIAN
		spawn(pivot,pack_kind,angle)
	if t>=95.:
		if artillery_count()<artillery_spawn_limit():spawn(pivot,TOLLKEEPER,axis+(.56 if t>=290. and leader.moving else PI*.76))
		if t>=550. and artillery_count()<artillery_spawn_limit():spawn(group[(pack_number+1)%group.size()].p,TOLLKEEPER,axis-PI*.54)
	pack_number+=1
	pack_cd=rng.randf_range(24.,30.)-14.*stage

func _mark_ground(at:Vector2,radius:float,age:float,amount:float,echo:bool=false,origin:Variant=null,caster:int=-1)->bool:
	if hazards.size()>=artillery_hazard_limit():return false
	# Keep overlapping near-simultaneous warning rings intelligible.
	for h in hazards:
		if absf(float(h.age)-age)<lerpf(.38,.15,artillery_stage()) and Vector2(h.p).distance_squared_to(at)<pow(lerpf(24.,12.,artillery_stage()),2.):return false
	hazards.append({"p":at,"age":age,"r":radius,"amount":amount,"echo":false,"origin":at if origin==null else Vector2(origin),"thrown":origin!=null,"caster":caster})
	return true

# k4 curves on approach, stops and commits to a single direction. k5 hovers
# behind the front line and lays a delayed circle; stepping aside beats it.
func special_motion(m:Dictionary,delta:Vector2,target:Dictionary,dt:float)->Vector2:
	var dir:=delta.normalized()
	var dist:=delta.length()
	if m.k==TOLLKEEPER:
		var reach:=artillery_range()
		var caster:=int(m.id)
		if dist<=reach:
			m.chant-=dt
			if m.chant<=0. and artillery_can_cast(caster):
				var marker:Vector2=Vector2(m.p)+delta
				# Later bells sometimes anticipate a lane rather than chasing the
				# player with a spell. The visible ring NEVER tracks after placement.
				if t>=300. and marker.distance_squared_to(target.p)<4.:
					var v:Vector2=target.get("travel_v",Vector2.ZERO)
					if v.length_squared()>64. and rng.randf()<.46+.43*pressure():
						var sweep:float=[-.28,0.,.28][rng.randi_range(0,2)]
						marker+=v.rotated(sweep)*rng.randf_range(1.34,1.58)
				# At high pressure, spread impacts around the lane rather than
				# piling indistinguishable warnings on one exact coordinate.
				marker+=Vector2.from_angle(float(m.offset))*rng.randf_range(14.,86.)*artillery_stage() if t>300. else Vector2.ZERO
				var toll:=smoothstep(250.,1230.,t)
				var launched:=artillery_mark(Vector2(m.p),marker,42.+23.*toll,0.,14.+33.*toll,caster)
				# Late chimes sometimes create a second delayed overlapping
				# arc, leaving the opposite lane open to an observant runner.
				if launched and t>=780. and hazards.size()<artillery_shooter_limit() and rng.randf()<.65*smoothstep(780.,1230.,t):
					var ray:=Vector2(target.get("travel_v",Vector2.ZERO)).normalized()
					if ray.is_zero_approx():ray=dir
					var sign_f:=1. if int(m.get("offset",0.))%2==0 else -1.
					artillery_mark(Vector2(m.p),marker+ray.orthogonal()*sign_f*86.,48.+10.*toll,-.28,10.+28.*toll,caster)
				m.chant=rng.randf_range(3.3,4.4)*(1.-.43*smoothstep(135.,680.,t)) if launched else rng.randf_range(.12,.28)
			elif m.chant<=0.:m.chant=rng.randf_range(.12,.28)
		var side:=1. if sin(float(m.offset))>=0 else -1.
		var radial:=clampf((dist-reach*.67)/70.,-.72,1.)
		return (dir*radial+dir.orthogonal()*.30*side).limit_length(1.)*float(m.speed)
	if m.k==FLUTTER_WISP:
		# Brief side-to-side flight, easy to read and fragile to interception.
		# Never teleport into the hero's hitbox or become damage-immune.
		var flutter:=sin(t*6.4+float(m.offset))*.30
		return dir.rotated(flutter)*float(m.speed)
	if m.k!=4:return dir*float(m.speed)
	m.timer-=dt
	if int(m.phase)==0:
		if m.timer<=0. and dist<238.:
			m.phase=1;m.timer=.71
			# Aim before planting and never home after the tell. Straight-line
			# autopilot is vulnerable; a turn during the tell dodges the charge.
			var lead:=Vector2.ZERO
			if bool(target.moving) and (Vector2(m.p)+delta).distance_squared_to(target.p)<4.:
				lead=Vector2(target.move_dir)*float(Heroes.HEROES[target.role].speed)*minf(.86,.43+dist/440.)
			m.heading=(delta+lead).normalized()
			return Vector2.ZERO
		return dir.rotated(float(m.side)*.47*clampf(dist/155.,0.,1.))*float(m.speed)
	if int(m.phase)==1:
		if m.timer<=0.:
			m.phase=2;m.timer=.75
		else:return Vector2.ZERO
	if int(m.phase)==2:
		if m.timer>0.:return Vector2(m.heading)*310.
		m.phase=3;m.timer=.49
	if m.timer<=0.:
		m.phase=0;m.timer=rng.randf_range(1.0,1.65)
	return dir*float(m.speed)*.27

func nearest(p:Vector2) -> Dictionary:
	var best := INF
	var ans := {}
	for m in mobs.values():
		var dist:=p.distance_squared_to(m.p)
		if dist<best:
			best=dist
			ans=m
	return ans
	
func live_near(pos:Vector2) -> Dictionary:
	var dist:=INF
	var found:Dictionary={}
	for p in players.values():
		if p.down>0:continue
		var d:=pos.distance_squared_to(p.p)
		if d<dist:
			dist=d
			found=p
	return found

func shot(pos:Vector2,dir:Vector2,k:int,power:float,source:int=0,skin:int=-1,reach:float=0.,speed_override:float=0.) -> int:
	if shots.size()>=142:return -1
	var speed:=speed_override if speed_override>0. else float(Weapons.VELOCITY[k])
	var launch:=dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
	var spawn_at:=pos+launch*11.
	var owner:Dictionary=players.get(source,{})
	# A player-owned muzzle uses the *body's* visible forward sector, not
	# auto-target aim. Remote mirror/partner emitters retain their own origin.
	if not owner.is_empty() and pos.distance_squared_to(Vector2(owner.p))<4.:
		launch=Motion.launch_direction(owner,launch)
		spawn_at=pos+Motion.visible_forward(owner)*Motion.PROJECTILE_MUZZLE_OFFSET
	var life:=reach/speed if reach>0. else float(Weapons.LIFE[k])
	var sid:=guid()
	# Retain a short, real visual muzzle record for delayed snapshots.
	var trace:Dictionary={"id":sid,"p":spawn_at,"dir":launch,"span":0.,"meta":k+4*(skin+1),"born":t}
	shot_launches.append(trace)
	if shot_launches.size()>SHOT_LAUNCH_LIMIT:shot_launches.pop_front()
	shots[sid]={"p":spawn_at,"v":launch*speed,"k":k,"skin":skin,"power":power,"life":life,"pierce":2 if k==3 else 0,"hit":[],"owner":source,"home":HOMING_INITIAL_DELAY,"home_scan":0.,"home_target":-1,"travelled":0.,"launch_trace":trace}
	sound_cues[0]+=1
	return sid

func steer_projectile(s:Dictionary,dt:float)->void:
	# Straight/explosive/piercing kinds are not converted to homing. Existing
	# homing projectiles fly a readable muzzle segment before their first turn.
	if int(s.k)!=1:return
	s.home=maxf(0.,float(s.get("home",HOMING_INITIAL_DELAY))-dt)
	if float(s.home)>0. or float(s.get("travelled",0.))<HOMING_STRAIGHT_DISTANCE:return
	s.home_scan=float(s.get("home_scan",0.))-dt
	var target:=int(s.get("home_target",-1))
	if float(s.home_scan)<=0. or (target>=0 and not mobs.has(target)):
		target=Powers.nearest_id(self,Vector2(s.p),10000.)
		s.home_target=target;s.home_scan=.10
	if target<0 or not mobs.has(target):return
	var delta:=Vector2(mobs[target].p)-Vector2(s.p)
	if delta.length_squared()<.01:return
	var v:=Vector2(s.v)
	if v.length_squared()<.01:return
	# Angular speed is bounded per frame; a rear target never flips a shot.
	s.v=Vector2.from_angle(rotate_toward(v.angle(),delta.angle(),HOMING_TURN_SPEED*maxf(0.,dt)))*v.length()
	
func loot(pos:Vector2,value:int) -> void:
	if gems.size()>=90:
		var best:Dictionary=gems.values()[0]
		for g in gems.values():
			if pos.distance_squared_to(g.p)<pos.distance_squared_to(best.p):best=g
		best.v+=value
	else:
		gems[guid()]={"p":pos,"v":value}

func damage(mid:int,amount:float,push:Vector2,critical:bool=false,source:int=-1) -> void:
	if not mobs.has(mid):return
	var m=mobs[mid]
	m.hp-=amount
	if amount>0.:
		damage_serial+=1
		# Bound traffic under dense late-game area damage; a retained event
		# lives through ordinary snapshot loss, and deaths retain their position.
		damage_events.append({"id":damage_serial,"p":Vector2(m.p),"amount":amount,"crit":critical,"born":t,"kind":int(m.k),"source":source,"dead":float(m.hp)<=0.})
		if damage_events.size()>96:damage_events.pop_front()
	# The heavy guardian yields a little less to knockback. No hidden armor
	# or immunity; every damage event still subtracts its full amount.
	m.vel=(Vector2(m.vel)+push*(.48 if int(m.k)==GRAVE_GUARDIAN else 1.)).limit_length(105)
	if m.hp<=0:
		if m.k==3:
			elite_kills+=1
			relics+=1
			gain(threshold()*.24)
			for pid in players:
				players[pid].hp=minf(players[pid].maxhp,players[pid].hp+8.)
			drop_fx(m.p,3,.65)
		kills+=1
		loot(m.p,int(MOB_XP[int(m.k)]))
		drop_fx(m.p,0,0.31)
		sound_cues[1]+=1
		mobs.erase(mid)

func area(pos:Vector2,radius:float,amt:float,role:int=-1) -> void:
	for p in players.values():
		if int(p.role)==role:
			radius=Upgrades.radius(p,radius);break
	for mid in mobs.keys():
		var d:Vector2=mobs[mid].p-pos
		if d.length_squared()<radius*radius:damage(mid,amt,d.normalized()*72.)
	if role>=0:Powers.fx(self,role,"burst",pos,Vector2(radius,0),.40)
	else:drop_fx(pos,1,0.45)

func class_ward_pop(p:Dictionary,at:Vector2)->void:Traits.ward_pop(self,p,at)
func class_lure(p:Dictionary)->Variant:return Traits.lure_pos(p)

func primary_hit(id:int,mid:int,power:float,push:Vector2,critical:bool=false)->void:
	if not mobs.has(mid) or not players.has(id):return
	var m:Dictionary=mobs[mid]
	var at:Vector2=m.p
	var p:Dictionary=players[id]
	damage(mid,power,push,critical,int(p.role))
	Powers.on_hit(self,p,{},m,mid)
	Traits.hit(self,p,at)
	if not mobs.has(mid):shot_kill_perks(p,at,power)
	if p.ranks[8]>0 and rng.randf()<.18+.28*(1.-exp(-.15*p.ranks[8])):
		for other in mobs.keys():
			if other!=mid and Vector2(mobs[other].p).distance_squared_to(at)<pow(Upgrades.radius(p,95.),2.):
				var pos:Vector2=mobs[other].p
				damage(other,power*(.52+.08*p.ranks[8]),Vector2.ZERO)
				drop_fx(pos,2,.19)
				break

func hit_player(p:Dictionary,amount:float,source:Vector2,inv_time:float)->void:
	if Traits.intercept(self,p):return
	p.hp=maxf(0.,p.hp-amount*(1.-Upgrades.damage_reduction(p.ranks)))
	p.inv=inv_time
	p.hit_age=0.
	sound_cues[2]+=1
	if p.hp<=0.:
		p.down=RESCUE_TIME;p.class_state={"cd":0.,"guard_cd":0.,"travel":0.}
		var standing:=false
		for ally in players.values():
			if ally.down<=0 and ally.hp>0:standing=true;break
		if not standing:defeated=true
		return
	var rank:=int(p.ranks[17])
	if rank>0 and float(p.blink_cd)<=0.:
		var old:Vector2=p.p
		var away:Vector2=(old-source).normalized()
		if away.is_zero_approx():away=-Vector2(p.f)
		if away.is_zero_approx():away=Vector2.LEFT
		p.p=old+away*(50.+25.*rank)
		p.blink_cd=8.-.6*rank
		p.blink_id+=1
		var fortified:bool=Upgrades.linked(p.ranks,5) and p.hp<p.maxhp*.35
		p.inv=maxf(p.inv,1.15 if fortified else .85)
		drop_fx(old,3,.48)
		drop_fx(p.p,3,.62 if fortified else .48)

func orbit_centers(p:Dictionary,stamp:float)->Array:
	var n:=mini(3,int(p.ranks[18]))
	var result:Array=[]
	for i in n:result.append(Vector2(p.p)+Vector2.from_angle(stamp*3.2+i*TAU/n)*Upgrades.radius(p,54.))
	return result

func run_perks(p:Dictionary,dt:float,moved:float)->void:
	for key in ["blink_cd","orbit_cd","life_cd","burst_cd","mine_cd","orbit_heal_cd"]:
		p[key]=maxf(0.,float(p.get(key,0.))-dt)
	var rank:Array=p.ranks
	var base_power:=Upgrades.primary_power(lv,rank)
	if rank[18]>0 and p.orbit_cd<=0.:
		p.orbit_cd=.22
		var seen:={}
		for at in orbit_centers(p,t):
			for mid in mobs.keys():
				if seen.has(mid):continue
				if Vector2(mobs[mid].p).distance_squared_to(at)<pow(Upgrades.radius(p,22.),2.):
					seen[mid]=true
					damage(mid,base_power*(.32+.08*rank[18]),Vector2.ZERO,false,8)
					if Upgrades.linked(rank,1) and p.orbit_heal_cd<=0.:
						var old_hp:=float(p.hp)
						p.hp=minf(p.maxhp,p.hp+.65);p.orbit_heal_cd=.85
						if p.hp>old_hp:drop_fx(p.p,3,.42)
					drop_fx(at,2,.14)
	if rank[23]>0 and moved>0.:
		p.step_charge+=moved
		if p.step_charge>=240.:
			p.step_charge-=240.
			area(p.p,68.+5.*rank[23],base_power*(.55+.10*rank[23]),int(p.role))
			if Upgrades.linked(rank,2):
				var drawn:=false
				for gem in gems.values():
					if Vector2(gem.p).distance_squared_to(p.p)<pow(Upgrades.radius(p,180.),2.):
						drawn=drawn or not bool(gem.get("rush",false))
						gem["rush"]=true
				if drawn:Powers.fx(self,int(p.role),"burst",p.p,Vector2(180.,0.),.55)
	if rank[25]>0 and moved>.01 and p.mine_cd<=0. and p.mines.size()<3:
		p.mine_cd=3.6
		p.mines.append({"p":Vector2(p.p),"left":.75})
	for i in range(p.mines.size()-1,-1,-1):
		var mine:Dictionary=p.mines[i]
		mine.left-=dt
		if mine.left<=0.:
			area(mine.p,48.+4.*rank[25],base_power*(.65+.13*rank[25]),int(p.role))
			p.mines.remove_at(i)

func shot_kill_perks(shooter:Dictionary,pos:Vector2,shot_power:float)->void:
	if shooter.down>0:return
	Traits.kill(self,shooter,pos)
	var ranks:Array=shooter.ranks
	if ranks[20]>0 and shooter.life_cd<=0.:
		shooter.life_cd=1.05
		shooter.hp=minf(shooter.maxhp,shooter.hp+Upgrades.kill_heal(int(ranks[20])))
	if ranks[21]>0 and shooter.burst_cd<=0.:
		shooter.burst_cd=.65
		var widened:=Upgrades.linked(ranks,4)
		var radius:=43.+5.*int(ranks[21])+(18. if widened else 0.)
		area(pos,radius,shot_power*(.40+.10*ranks[21]),int(shooter.role))
		if widened:Powers.fx(self,int(shooter.role),"burst",pos,Vector2(radius,0.),.4)

func update_player(id:int,dt:float) -> void:
	var p=players[id]
	var input=keys[id]
	p.action_age=minf(999.,p.action_age+dt);p.hit_age=minf(999.,p.hit_age+dt);p.form_age=minf(999.,p.form_age+dt)
	if p.down>0:
		p.moving=false;p.travel_v=Vector2.ZERO
		var buddy=live_near(p.p)
		if not buddy.is_empty() and Vector2(buddy.p).distance_squared_to(p.p)<=RESCUE_RADIUS*RESCUE_RADIUS:
			if float(buddy.hit_age)>.70:p.down=maxf(0.,p.down-dt)
		else:p.down=RESCUE_TIME
		if p.down<=0:
			p.hp=p.maxhp*.40
			p.inv=1.8
			drop_fx(p.p,3,.65)
			area(p.p,115,22.)
		return
	p.inv=maxf(0.,p.inv-dt)
	p.healcd=maxf(0.,p.healcd-dt)
	p.reloading=maxf(0.,p.reloading-dt)
	if p.clip<=0 and p.reloading<=0:p.clip=Kits.clip(int(p.role),int(p.weapon))
	var rank=p.ranks
	p.hp=minf(p.maxhp,p.hp+Upgrades.regen(rank)*dt)
	var old:Vector2=p.p
	var movement_state:=Motion.advance(p,Vector2(input.m),Upgrades.hero_speed(int(p.role),rank),dt)
	p.p=movement_state.p;p.travel_v=movement_state.travel_v;p.moving=movement_state.moving;p.move_dir=movement_state.move_dir
	var movement:=Vector2(p.p)-old
	Traits.tick(self,p,id,dt,movement)
	run_perks(p,dt,movement.length())
	p.batcd-=dt;p.lancecd-=dt;p.orbcd-=dt;p.pulsecd-=dt
	var firing:bool=input.auto or input.fire
	var aim:Vector2=input.a
	var near:Dictionary=nearest(p.p) if input.auto else {}
	if not near.is_empty():aim=(Vector2(near.p)-Vector2(p.p)).normalized()
	if aim.length_squared()<.01:aim=p.f
	# Target aim remains independent of body facing, particularly for
	# aura/trap placement and manual targeting while running.
	if p.moving:p.f=Vector2(p.move_dir)
	elif Motion.directional_role(int(p.role)) and (firing or (int(p.role)==7 and p.hero.has("star_pending"))):
		var face_goal:=Vector2(p.hero.star_pending.dir) if int(p.role)==7 and p.hero.has("star_pending") else aim
		p.f=Motion.direction(Vector2(p.f),face_goal,dt)
	var cast_before:=int(p.get("cast_serial",0))
	Powers.advance(self,p,id,dt,aim,input)
	p.reloading=Powers.remaining(p);p.clip=0 if p.reloading>0.01 else 1
	var power:=Upgrades.primary_power(lv,rank)
	var pace:=Upgrades.cadence(rank)
	if int(p.get("cast_serial",0))!=cast_before:
		# Directed signatures record their actual axis inside hero_power.
		# Do not overwrite that with generic nearest-target aim.
		if not Motion.directional_role(int(p.role)):p.cast_dir=Motion.visible_forward(p)
		p.fired+=1;sound_cues[0]+=1
		if int(p.role)==7 and rank[9]>0 and int(p.fired)%4==0:
			var sid:=shot(p.p,aim,3,power*(1.35+.095*rank[9]),id,int(p.role))
			if sid>=0 and Upgrades.linked(rank,6):shots[sid].pierce+=1
		if int(p.role)==7 and rank[16]>0 and int(p.fired)%maxi(2,5-int(rank[16]))==0:
			for i in 3:shot(p.p,aim.rotated((i-1)*.32),Kits.projectile(int(p.role),int(p.weapon)),power*.58,id,int(p.role))
		if int(p.role)==7 and rank[22]>0 and int(p.fired)%maxi(3,6-int(rank[22]))==0:shot(p.p,aim.rotated(.23),1,power*.78,id,int(p.role))
	if not firing:return
	if input.auto and near.is_empty():return
	if p.batcd<=0:
		if int(p.role)==7 and rank[1]>0:
			for i in range(mini(3,rank[1])):shot(p.p,aim.rotated(rng.randf_range(-.7,.7)),1,power*.85+rank[1]*2.,id,int(p.role))
		p.batcd=1.6/pace
	if p.orbcd<=0:
		if int(p.role)==7 and rank[3]>0:shot(p.p,aim,2,power+rank[3]*3.,id,int(p.role))
		p.orbcd=2.4/pace
	if p.lancecd<=0:
		if int(p.role)==7 and rank[4]>0:shot(p.p,aim,3,power+rank[4]*3.,id,int(p.role))
		p.lancecd=1.8/pace
	if p.pulsecd<=0:
		if rank[2]>0:area(p.p,115.+minf(125,rank[2]*9.),power+rank[2]*2.,int(p.role))
		p.pulsecd=3.0/pace

func step(dt:float) -> void:
	if players.is_empty() or defeated:return
	t+=dt
	while not shot_launches.is_empty() and t-float(shot_launches[0].born)>SHOT_LAUNCH_LIFE:shot_launches.pop_front()
	if first_wave:
		first_wave=false
		for i in range(7):spawn(players.values()[0].p,1 if i%4==0 else 0)
	net_tick+=1
	for id in players.keys():update_player(id,dt)
	spawn_cd-=dt;elite_cd-=dt;pack_cd-=dt
	if spawn_cd<=0.:paced_spawn()
	if pack_cd<=0.:reinforce()
	if elite_cd<=0.:
		spawn(players.values()[0].p,3)
		elite_cd=rng.randf_range(55.,78.)*(1.-.39*pressure())
	for mid in mobs.keys():
		if not mobs.has(mid):continue
		var m=mobs[mid]
		var target=live_near(m.p)
		if target.is_empty():continue
		var delta:Vector2=Powers.lure(self,m,target.p)-m.p
		if delta.length_squared()>1350.*1350.:
			m.p=Vector2(target.p)+Vector2.from_angle(rng.randf()*TAU)*650.
			continue
		var dir:=delta.normalized()
		if m.k==3:
			m.chant-=dt
			if m.chant<=0. and Vector2(m.p).distance_squared_to(target.p)<=pow(artillery_range(),2.):
				if artillery_can_cast(int(mid)) and artillery_mark(Vector2(m.p),Vector2(target.p),51.,0.,16.+20.*pressure(),int(mid)):
					m.chant=3.0
					if elite_kills>=2 and hazards.size()<artillery_shooter_limit():
						artillery_mark(Vector2(m.p),Vector2(target.p)+Vector2.from_angle(m.offset+t)*65.,47.,-.22,16.+15.*pressure(),int(mid))
				else:m.chant=rng.randf_range(.12,.28)
		if m.k==1:dir=dir.rotated(sin(t*3.2+m.offset)*.43)
		var walk:=dir*float(m.speed)
		if int(m.k)>=4:
			walk=Vector2.ZERO if delta.is_zero_approx() else special_motion(m,delta,target,dt)
			dir=Vector2(m.get("heading",dir)) if int(m.k)==4 and int(m.get("phase",0)) in [1,2] else dir
		m.f=dir.angle()
		m.p+=(walk+Vector2(m.vel))*dt
		m.vel=Vector2(m.vel).move_toward(Vector2.ZERO,210.*dt)
		m.bite-=dt
		var radius:float=MOB_CONTACT[int(m.k)]
		if Vector2(m.p).distance_squared_to(target.p)<pow(radius+6.,2) and m.bite<=0 and target.inv<=0:
			var player_id=players.find_key(target)
			if Powers.absorb(self,target,int(player_id)):
				m.bite=1.1;m.vel=-dir*98.;continue
			var early:=(.22 if players.size()>1 else .16)*smoothstep(65.,230.,t)*(1.-smoothstep(320.,510.,t))
			hit_player(target,float(MOB_BITE[int(m.k)])*(1.+early+.65*smoothstep(300.,840.,t)+1.4*smoothstep(860.,1390.,t)+.14*maxf(0.,(t-1390.)/60.)),Vector2(m.p),.63)
			m.bite=1.1
			m.vel=-dir*98.
	for n in range(hazards.size()-1,-1,-1):
		var h=hazards[n]
		h.age+=dt
		if h.age>=1.55:
			for id in players:
				var p=players[id]
				if p.down<=0 and p.inv<=0 and Vector2(h.p).distance_squared_to(p.p)<float(h.r)*float(h.r):
					if Powers.absorb(self,p,id):continue
					hit_player(p,float(h.get("amount",15.)),Vector2(h.p),.8)
			hazards.remove_at(n)
			# The late bell rings twice at the same place, not on the fleeing player.
			drop_fx(Vector2(h.p),2,.28)
	cells.clear()
	for mid in mobs:
		var cell:=Vector2i((Vector2(mobs[mid].p)/76.).floor())
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append(mid)
	for sid in shots.keys():
		var s=shots[sid]
		var kind:int=s.k
		s.life-=dt
		if s.life<=0:
			shots.erase(sid)
			continue
		steer_projectile(s,dt)
		var last:Vector2=s.p
		s.p+=Vector2(s.v)*dt
		var distance:=last.distance_to(Vector2(s.p))
		if kind==1:s.travelled=float(s.get("travelled",0.))+distance
		if s.has("launch_trace") and float(s.launch_trace.span)<HOMING_STRAIGHT_DISTANCE:
			# Actual initial travelled segment: never extrapolate a path.
			s.launch_trace.span=minf(HOMING_STRAIGHT_DISTANCE,float(s.launch_trace.span)+distance)
		var cell:=Vector2i((Vector2(s.p)/76.).floor())
		var candidates:Array=[]
		for cy in range(-1,2):
			for cx in range(-1,2):
				var bin=cell+Vector2i(cx,cy)
				if cells.has(bin):candidates.append_array(cells[bin])
		for mid in candidates:
			if not mobs.has(mid) or s.hit.has(mid):continue
			var m=mobs[mid]
			var rr:float=float(MOB_SHOT_RADIUS[int(m.k)])+3.
			var dist:=Vector2(m.p).distance_squared_to(Geometry2D.get_closest_point_to_segment(m.p,last,s.p))
			if dist>rr*rr:continue
			var shooter=players.get(s.owner,{})
			var critical:bool=not shooter.is_empty() and int(shooter.ranks[19])>0 and rng.randf()<minf(.35,.07*int(shooter.ranks[19]))
			damage(mid,float(s.power)*(1.7 if critical else 1.),Vector2(s.v).normalized()*48.,critical,7 if not shooter.is_empty() and int(shooter.role)==7 else -1)
			if not shooter.is_empty():
				Powers.on_hit(self,shooter,s,m,mid)
				Traits.hit(self,shooter,Vector2(m.p))
				if not mobs.has(mid):shot_kill_perks(shooter,Vector2(m.p),float(s.power))
				if kind==1 and shooter.ranks[10]>0 and shooter.healcd<=0. and shooter.down<=0:
					var old_hp:=float(shooter.hp)
					shooter.hp=minf(shooter.maxhp,shooter.hp+Upgrades.homing_heal(shooter.ranks))
					shooter.healcd=Upgrades.homing_heal_period(shooter.ranks)
					if shooter.hp>old_hp and Upgrades.linked(shooter.ranks,0):drop_fx(shooter.p,3,.42)
				if shooter.ranks[8]>0 and kind!=2 and rng.randf()<.18+.28*(1.-exp(-.15*shooter.ranks[8])):
					for other in candidates:
						if other!=mid and mobs.has(other) and Vector2(mobs[other].p).distance_squared_to(m.p)<pow(Upgrades.radius(shooter,95.),2.):
							damage(other,s.power*(.52+.08*shooter.ranks[8]),Vector2.ZERO)
							drop_fx(mobs[other].p,2,.19) if mobs.has(other) else drop_fx(m.p,2,.19)
							break
			drop_fx(s.p,2,.14)
			if kind==2:area(s.p,92.,s.power*.75,int(shooter.role) if not shooter.is_empty() else -1)
			if s.pierce<=0:
				shots.erase(sid)
				break
			s.pierce-=1
			s.hit.append(mid)
	harvest_cd-=dt
	if harvest_cd<=0.:
		var best_rank:=0
		for player in players.values():best_rank=maxi(best_rank,int(player.ranks[11]))
		harvest_cd=maxf(5.,14./(1.+best_rank*.17))
		for gem in gems.values():gem["rush"]=true
		if best_rank>0:
			for player in players.values():
				var own:=int(player.ranks[11])
				if player.down<=0 and own>0 and int(player.role)==6:area(player.p,96.,7.+own*3.,6)
	for gid in gems.keys():
		var g=gems[gid]
		var nearestp=live_near(g.p)
		if nearestp.is_empty():continue
		var dst:Vector2=nearestp.p-g.p
		var rad:float=Upgrades.pickup_radius(int(nearestp.role),nearestp.ranks)
		if dst.length_squared()<19.*19.:
			gain(g.v)
			gems.erase(gid)
		elif g.get("rush",false):g.p=Vector2(g.p).move_toward(nearestp.p,dt*465.)
		elif dst.length_squared()<rad*rad:g.p=Vector2(g.p).move_toward(nearestp.p,dt*(142.+180.*(1.-dst.length()/rad)))
		elif dst.length_squared()>1100.*1100.:
			# Endless sessions stay inexpensive; far-away shards drift into the party's shared bank.
			gain(g.v)
			gems.erase(gid)
	while not damage_events.is_empty() and t-float(damage_events[0].born)>1.15:damage_events.pop_front()
	for n in range(hero_fx.size()-1,-1,-1):
		hero_fx[n].life-=dt
		if hero_fx[n].life<=0.:hero_fx.remove_at(n)
	for i in range(sparks.size()-1,-1,-1):
		sparks[i].life-=dt
		if sparks[i].life<=0:sparks.remove_at(i)

func _attached_fx(p:Dictionary,id:int)->Dictionary:
	var h:Dictionary=p.hero
	var result:Dictionary={}
	if p.down>0:return result
	if p.ranks[18]>0:result["orbits"]=mini(3,int(p.ranks[18]));result["orbit_radius"]=Upgrades.radius(p,54.)
	if not p.mines.is_empty():result["mines"]=p.mines.duplicate(true)
	if not p.kit_decoys.is_empty():result["decoys"]=p.kit_decoys.duplicate(true)
	if int(p.role)==5 and float(h.get("stage",0.))>0.:
		result["decoys"]=[]
		for c in h.copies:result.decoys.append({"p":c,"left":h.stage})
	if int(p.role)==6:
		var waves:Array=[]
		for w in h.get("broadcast",[]):
			if float(w.age)<0.:continue
			waves.append({"anchor":int(w.get("anchor",-1)),"c":Vector2(w.c),"age":float(w.age),"face":float(w.face),"scan":Powers.form(p,3),"reach":Kits.reach(int(p.role),int(p.weapon))*1.6+12.*Powers.rank(p,14),"radius":Upgrades.radius(p,Kits.radius(int(p.role),int(p.weapon))+8.*Powers.rank(p,14))-16.,"duration":float(w.get("duration",.75)),"width":2.5*Powers.rank(p,15)})
		result["radio"]=waves
	if int(p.role)==3:
		var crests:Array=[]
		for w in h.get("waves",[]):
			crests.append({"p":Vector2(w.p),"dir":Vector2(w.get("dir",Vector2.RIGHT)),"slot":int(w.get("slot",0)),"leg":int(w.get("leg",0)),"born":float(w.get("born",0.)),"width":Kits.radius(int(p.role),int(p.weapon))-24.+3.*Powers.rank(p,15)})
		result["tide"]=crests
	if int(p.role)==2 and float(h.get("left",0.))>0.:
		result["gravity"]={"centers":h.wells.duplicate(),"phase":float(h.phase),"left":float(h.left),"radius":Upgrades.radius(p,Kits.radius(int(p.role),int(p.weapon))+5.*Powers.rank(p,14)),"duration":float(h.get("duration",2.))}
	if int(p.role)==4:
		result["aura"]={"radius":Upgrades.radius(p,Kits.radius(4,int(p.weapon))),"outer":Powers.form(p,1)}
	if int(p.role)==7 and h.has("star_pending"):
		var pending:Dictionary=h.star_pending
		# Preview and release share one committed ground axis. The charged
		# focus is a separate visible source, never a retargeted rifle muzzle.
		result["star"]={"dir":Vector2(pending.dir),"left":float(pending.left),"reach":Kits.reach(7,int(p.weapon))+25.*Powers.rank(p,14),"focus_offset":Motion.BEAM_FOCUS_OFFSET}
	if int(p.role)==0:
		var wards:Array=[]
		if h.get("ward",false):wards.append({"anchor":id,"c":p.p,"radius":39. if p.ranks[26]>0 else 21.})
		if h.get("reserve",false):
			var anchor:=-1
			for buddy in players:
				if int(buddy)!=id and players[buddy].down<=0:
					anchor=int(buddy)
					break
			wards.append({"anchor":anchor,"c":Vector2(h.get("post",p.p)),"radius":19.})
		result["ward"]=wards
	return result

# Cooldowns are gameplay time, authoritatively frozen with the rest of the
# simulation. Trigger-based abilities are marked explicitly, not fake seconds.
func ability_timers(p:Dictionary)->Dictionary:
	var role:=int(p.role);var arm:=int(p.weapon);var r:Array=p.ranks
	var h:Dictionary=p.hero;var c:Dictionary=p.class_state
	var base:=Upgrades.signature_cycle(role,arm,int(p.form_mask),r)
	var result:Dictionary={-1:[Powers.remaining(p),base,""]}
	if role==7 and h.has("star_pending"):result[-1]=[float(h.star_pending.left),Kits.duration(role,arm),"заряд"]
	if role==0:result[-2]=[0. if h.get("ward",false) else maxf(0.,float(h.get("guard_cd",0.))),Upgrades.guard_cycle(r),""]
	var a:=Upgrades.TRAIT_START+role*2
	var value:=maxf(0.,float(c.get("cd",0.)))
	var duration:=float([5.8,3.7-.28*r[a],4.2-.25*r[a],1.,2.8,1.,3.7-.25*r[a],4.6-.28*r[a]][role])
	var trigger:="путь" if role in [3,5] else ("щит" if role==0 else "")
	result[a]=[value,duration,trigger] if r[a]>0 else [1.,1.,"ур. 3"]
	if r[a]>0 and role in [3,5]:
		var threshold:=210. if role==3 else 240.
		var left:=maxf(0.,threshold-float(c.get("travel",0.)))
		result[a]=[left,threshold,"%dе."%ceili(left)]
		if role==5 and c.has("decoy"):result[a]=[float(c.decoy.left),1.45+.16*r[a],""]
	if r[a]>0 and role==0 and c.has("bastion"):
		result[a]=[float(c.bastion.left),2.2+.22*r[a],""]
	if role==5:result[a+1]=[maxf(0.,float(c.guard_cd)),10.-1.5*maxi(1,int(r[a+1])),""] if r[a+1]>0 else [1.,1.,"ур. 9"]
	else:result[a+1]=[value,duration,trigger] if r[a+1]>0 else [1.,1.,"ур. 9"]
	for card in Upgrades.CLASS_ACTIVE[role]:
		if r[card]<=0:continue
		var left:=0.;var period:=1.;var caption:=""
		match int(card):
			1:left=p.batcd;period=1.6/Upgrades.cadence(r)
			2:left=p.pulsecd;period=3./Upgrades.cadence(r)
			3:left=p.orbcd;period=2.4/Upgrades.cadence(r)
			4:left=p.lancecd;period=1.8/Upgrades.cadence(r)
			10:left=p.healcd;period=Upgrades.homing_heal_period(r)
			11:left=harvest_cd;period=maxf(5.,14./(1.+r[11]*.17))
			17:left=float(p.get("blink_cd",0.));period=8.-.6*r[17]
			18:left=float(p.get("orbit_cd",0.));period=.22
			21:left=float(p.get("burst_cd",0.));period=.65
			25:left=float(p.get("mine_cd",0.));period=3.6
			8:caption="шанс"
			9:caption="%d удар."%(4-int(p.fired)%4)
			16:
				var n:=maxi(2,5-int(r[16]));caption="%d удар."%(n-int(p.fired)%n)
			22:
				var n:=maxi(3,6-int(r[22]));caption="%d удар."%(n-int(p.fired)%n)
			23:caption="путь"
		result[card]=[maxf(0.,left),maxf(.01,period),caption]
	return result

func frame() -> Dictionary:
	var ms:=PackedVector2Array()
	var ss:=PackedVector2Array()
	var gs:=PackedVector2Array()
	var fs:=PackedVector2Array()
	var hs:=PackedVector2Array()
	var lobbers:=PackedVector2Array()
	for h in hazards:
		hs.append(h.p);hs.append(Vector2(h.r,clampf(h.age/1.55,0.,1.)))
		if h.get("thrown",false) and h.age>=0.:
			lobbers.append(Vector2(h.origin));lobbers.append(Vector2(h.p));lobbers.append(Vector2(h.r,clampf(h.age/1.55,0.,1.)))
	for id in mobs:
		var m=mobs[id]
		var kind:int=int(m.k)
		var visual_kind:int=6 if kind==4 and int(m.phase)==1 else (kind+1 if kind>=GRAVE_GUARDIAN else kind)
		ms.append(m.p);ms.append(Vector2(id,visual_kind));ms.append(Vector2(m.hp/m.max,m.f))
	for id in shots:
		var s=shots[id]
		ss.append(s.p);ss.append(Vector2(id,int(s.k)+4*(int(s.get("skin",-1))+1)));ss.append(s.v)
	for id in gems:
		var g=gems[id]
		gs.append(g.p);gs.append(Vector2(id,g.v))
	for e in sparks:
		fs.append(e.p);fs.append(Vector2(e.k,e.life))
	var visible:Dictionary={}
	for id in players:
		var p=players[id]
		visible[id]={"p":p.p,"f":p.f,"cast_dir":p.get("cast_dir",p.f),"role":p.role,"hp":p.hp,"maxhp":p.maxhp,"inv":p.inv,"down":p.down,"ranks":p.ranks.duplicate(),"cards":p.cards.duplicate(),"card_rarity":p.card_rarity.duplicate(),"offer_seq":p.offer_seq,"pending":p.pending,"migration_credits":p.migration_credits,"autoup":p.autoup,"weapon":p.weapon,"fired":int(p.fired),"cast_serial":int(p.get("cast_serial",0)),"guard_serial":int(p.get("guard_serial",0)),"clip":p.clip,"reloading":p.reloading,"form":p.form,"form_mask":p.form_mask,"form_recent":p.form_recent,"evolve":p.evolve.duplicate(),"form_age":p.form_age,"moving":p.moving,"blink_id":p.blink_id,"move_dir":p.move_dir,"travel_v":p.get("travel_v",Vector2.ZERO),"action_age":p.action_age,"hit_age":p.hit_age,"hero_fx":p.hero.get("view",[]),"attached_fx":_attached_fx(p,int(id)),"abilities":ability_timers(p)}
	return {"defeated":defeated,"upgrade_waiting":selection_pending(),"selection_pending":selection_pending(),"hero_fx":hero_fx.duplicate(true),"shot_launches":shot_launches.duplicate(true),"damage_events":damage_events.duplicate(true),"hazards":hs,"lobbers":lobbers,"elite_kills":elite_kills,"t":t,"tick":net_tick,"players":visible,"mobs":ms,"shots":ss,"gems":gs,"fx":fs,"lv":lv,"xp":xp,"threshold":threshold(),"kills":kills,"season":season(),"cues":sound_cues.duplicate()}

func export_one(p:Dictionary)->Dictionary:
	return {"ranks":p.ranks.duplicate(),"hp":p.hp,"maxhp":p.maxhp,"down":p.down,"role":p.role,"autoup":p.autoup,"pending":p.pending,"cards":p.cards.duplicate(),"card_rarity":p.card_rarity.duplicate(),"offer_seq":p.offer_seq,"upgrade_version":Upgrades.UPGRADE_VERSION,"migration_credits":p.migration_credits,"retired_ranks":p.retired_ranks.duplicate(true),"kit_version":1,"pos":p.p,"weapon":p.weapon,"form":p.form,"form_mask":p.form_mask}

func restore_one(id:int,data:Dictionary)->void:
	var p=players[id]
	for key in ["ranks","hp","maxhp","role","autoup","pending","cards","card_rarity","offer_seq","weapon","form","form_mask","migration_credits","retired_ranks"]:
		if data.has(key):p[key]=data[key]
	if not data.has("upgrade_version"):p.autoup=false
	if not data.has("kit_version"):p.weapon=0
	p.weapon=clampi(int(p.weapon),0,2)
	if int(p.form_mask)>0:
		for n in 3:
			if int(p.form_mask)&(1<<n):
				p.form_mask=1<<n;p.form=1;break
	p.migration_credits=maxi(0,int(p.get("migration_credits",0)))
	if not p.retired_ranks is Dictionary:p.retired_ranks={}
	p.pending=clampi(int(p.pending),0,maxi(0,lv-1)+p.migration_credits)
	p.pending=maxi(int(p.pending),int(p.migration_credits))
	p.ranks=p.ranks.duplicate()
	while p.ranks.size()<Upgrades.COUNT:p.ranks.append(0)
	var refund:=0
	if int(data.get("upgrade_version",0))<Upgrades.UPGRADE_VERSION:
		if int(p.role)==0:
			var old_radius:=Upgrades.rnk(p.ranks,14)
			if old_radius>0:
				p.retired_ranks[14]=int(p.retired_ranks.get(14,0))+old_radius;refund+=old_radius
			# Shield frequency previously rode on the main-attack card. Its
			# newly separate, visible rank preserves that earned cooldown.
			p.ranks[14]=Upgrades.rnk(p.ranks,13)
		var retired:=Upgrades.migrate_attack_ranks(p.ranks,int(p.role),lv)
		for card in retired:p.retired_ranks[card]=int(p.retired_ranks.get(card,0))+int(retired[card])
		if p.cards.has(12) or (int(p.role)==0 and p.cards.has(14)) or (int(p.role)==4 and (p.cards.has(14) or p.cards.has(15))):p.cards=[];p.card_rarity=[]
	for card in Upgrades.COUNT:
		if (not Upgrades.allowed_for(card,int(p.role)) or card==Upgrades.TRANSFORM) and int(p.ranks[card])>0:
			var retired:=int(p.ranks[card]);refund+=retired
			p.retired_ranks[card]=int(p.retired_ranks.get(card,0))+retired;p.ranks[card]=0
	# Old earned active ranks are not destroyed or silently moved. Every
	# retired point becomes an explicit +1 reallocation credit (common
	# rarity), and the unchanged R6 source save remains migratable.
	if refund>0:
		p.migration_credits+=refund;p.pending+=refund;p.cards=[];p.card_rarity=[]
	while p.card_rarity.size()<p.cards.size():p.card_rarity.append(0)
	# Preserve valid old offers and rarity; do not strip earned ranks even
	# when R6's health cap is below a legacy rank. Reject dead capped choices.
	var legal:Array=[]
	var rarity_keep:Array=[]
	for i in p.cards.size():
		var card:int=int(p.cards[i])
		if card>=0 and not Upgrades.is_trait(card) and card!=Upgrades.TRANSFORM and not legal.has(card) and Upgrades.eligible(card,p) and Upgrades.grant(card,int(p.role),int(p.ranks[card]),int(p.card_rarity[i]))>0 and (int(p.migration_credits)==0 or int(p.card_rarity[i])==0):
			legal.append(card);rarity_keep.append(int(p.card_rarity[i]))
	if legal.size()!=p.cards.size():
		p.cards=legal;p.card_rarity=rarity_keep;p.offer_seq=int(p.offer_seq)+1
	if p.pending>0 and p.cards.is_empty():offers(p)
	if data.get("pos") is Vector2:p.p=data.pos
	# Old v2 slots have no down field and retain the original heal-on-load
	# behaviour. A downed R5 teammate still needs rescue on reconnection.
	p.down=clampf(float(data.get("down",0.)),0.,RESCUE_TIME)
	var hp_target:=Upgrades.max_health(int(p.role),p.ranks,lv)
	if hp_target>float(p.maxhp):
		if p.down<=0.:p.hp+=hp_target-float(p.maxhp)
		p.maxhp=hp_target
	p.hp=0. if p.down>0 else clampf(float(p.hp),.000001 if data.has("down") else 12.,float(p.maxhp))
	p.clip=Kits.clip(int(p.role),int(p.weapon))
	p.reloading=0.0
	p.inv=3.0
	unlock_support(p)

func checkpoint()->Dictionary:
	var roster=owner_stats.duplicate(true)
	for id in players:roster[int(players[id].slot)]=export_one(players[id])
	return {"version":2,"t":t,"lv":lv,"xp":xp,"kills":kills,"seed":seed_value,"slots":roster,"elite_cd":elite_cd,"pack_cd":pack_cd,"pack_number":pack_number,"elite_kills":elite_kills,"relics":relics}

func load_checkpoint(data:Dictionary)->void:
	if data.get("version")!=2:return
	t=maxf(0.,data.get("t",0.))
	lv=maxi(1,data.get("lv",1))
	xp=maxf(0.,data.get("xp",0.))
	kills=maxi(0,data.get("kills",0))
	seed_value=data.get("seed",seed_value)
	rng.seed=seed_value
	owner_stats=data.get("slots",[null,null])
	elite_cd=maxf(5.,data.get("elite_cd",40.))
	pack_cd=clampf(float(data.get("pack_cd",maxf(7.,66.-t))),2.,67.)
	pack_number=maxi(0,int(data.get("pack_number",0)))
	elite_kills=data.get("elite_kills",0)
	relics=data.get("relics",0)
