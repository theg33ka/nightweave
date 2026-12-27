extends RefCounted
const Upgrades=preload("res://src/upgrades.gd")
const Kits=preload("res://src/loadouts.gd")
const MotionModel=preload("res://src/motion_model.gd")

# Host only. Abilities never instantiate game nodes, synthesize inputs or recursively fire proc events.
# sim.hero_fx is a capped list of inexpensive telegraphs, reproduced by both peers.
static func fx(sim, role:int, kind:String, a:Vector2, b:Vector2, life:float=.32) -> void:
	if sim.hero_fx.size()>=36: return
	sim.hero_fx.append({"k":role,"kind":kind,"a":a,"b":b,"life":life,"max":life})

static func nearest_id(sim, at:Vector2, radius:float, except:Array=[]) -> int:
	var best:=radius*radius
	var winner:=-1
	for key in sim.mobs:
		if except.has(key): continue
		var d:=at.distance_squared_to(sim.mobs[key].p)
		if d<=best:
			best=d
			winner=int(key)
	return winner

static func partner(sim, p:Dictionary, id:int) -> Dictionary:
	for k in sim.players:
		if int(k)!=id and sim.players[k].down<=0: return sim.players[k]
	return {}

static func dir_of(from:Vector2,to:Vector2,fallback:Vector2=Vector2.RIGHT) -> Vector2:
	var d:=to-from
	return d.normalized() if d.length_squared()>.01 else fallback

static func bolt(sim,role:int,a:Vector2,b:Vector2,width:float,power:float,kind:String="line",owner:Dictionary={}) -> void:
	fx(sim,role,kind,a,b)
	for mid in sim.mobs.keys():
		if not sim.mobs.has(mid):continue
		var at:Vector2=sim.mobs[mid].p
		var near:=a if a.distance_squared_to(b)<.01 else Geometry2D.get_closest_point_to_segment(at,a,b)
		if near.distance_squared_to(at)>width*width: continue
		hit(sim,owner,mid,power,dir_of(a,b)*12.)

static func disk(sim,role:int,at:Vector2,rad:float,power:float,push:float,kind:String="burst",owner:Dictionary={}) -> void:
	if not owner.is_empty():rad=Upgrades.radius(owner,rad)
	fx(sim,role,kind,at,Vector2(rad,0))
	for mid in sim.mobs.keys():
		if not sim.mobs.has(mid):continue
		var m:Dictionary=sim.mobs[mid]
		if at.distance_squared_to(m.p)<=rad*rad:hit(sim,owner,mid,power,dir_of(at,m.p)*push)

static func rank(p:Dictionary,index:int)->int:
	var ranks:Array=p.get("ranks",[])
	return int(ranks[index]) if index<ranks.size() else 0

static func hit(sim,p:Dictionary,mid:int,power:float,push:Vector2)->void:
	if not sim.mobs.has(mid):return
	var id:Variant=sim.players.find_key(p) if not p.is_empty() else null
	if id==null:sim.damage(mid,power,push)
	else:
		var critical:bool=rank(p,19)>0 and sim.rng.randf()<minf(.35,.07*rank(p,19))
		var actual:=power*(1.7 if critical else 1.)
		if critical:sim.drop_fx(sim.mobs[mid].p,2,.19)
		sim.primary_hit(int(id),mid,actual,push,critical)

static func variant(p:Dictionary)->int:return clampi(int(p.get("weapon",0)),0,2)
static func cooldown(p:Dictionary,_base:float=0.)->float:
	return Upgrades.signature_cycle(int(p.role),variant(p),int(p.get("form_mask",0)),p.ranks)
static func strength(sim,p:Dictionary)->float:
	var amount:=Upgrades.signature_strength(int(sim.lv),p.ranks)*Kits.power(int(p.role),variant(p))
	if p.hp<p.maxhp*.35:amount*=1.+.12*rank(p,24)
	return amount
static func remaining(p:Dictionary)->float:
	return maxf(0.,float(p.hero.get("attack_cd" if int(p.role)==0 else "star_cd" if int(p.role)==7 else "cd",0.)))
static func firing(p:Dictionary)->bool:
	return bool(p.hero.get("fire",true))
static func aimed(p:Dictionary)->bool:
	return bool(p.hero.get("auto",true))
static func ray(p:Dictionary)->Vector2:
	return Vector2(p.hero.get("aim",p.f))
static func target(sim,p:Dictionary,radius:float)->int:
	if aimed(p):return nearest_id(sim,p.p,radius)
	var best:=radius*radius
	var winner:=-1
	for key in sim.mobs:
		var delta:Vector2=Vector2(sim.mobs[key].p)-Vector2(p.p)
		var d:=delta.length_squared()
		if d<=best and (d<1. or delta.normalized().dot(ray(p))>.52):
			best=d;winner=int(key)
	return winner

static func form(p:Dictionary, n:int)->bool:
	return bool(int(p.get("form_mask",(1<<clampi(int(p.get("form",0)),0,3))-1)) & (1<<(n-1)))

static func charge(p:Dictionary, key:String, dt:float, initial:float=0.) -> bool:
	p.hero[key]=float(p.hero.get(key,initial))-dt
	return float(p.hero[key])<=0.

static func advance(sim,p:Dictionary,id:int,dt:float,_aim:Vector2,_input:Dictionary)->void:
	p.hero["fire"]=bool(_input.get("auto",true)) or bool(_input.get("fire",false))
	p.hero["auto"]=bool(_input.get("auto",true))
	p.hero["aim"]=dir_of(Vector2.ZERO,_aim,Vector2(p.f))
	var before_cast:int=int(p.get("cast_serial",0))
	match int(p.role):
		0: ward(sim,p,id,dt)
		1: frost(sim,p,dt)
		2: gravity(sim,p,id,dt)
		3: tide(sim,p,id,dt)
		4: thorn(sim,p,dt)
		5: theatre(sim,p,id,dt)
		6: radio(sim,p,id,dt)
		7: starlight(sim,p,dt,_input)
	if int(p.get("cast_serial",0))!=before_cast and Upgrades.linked(p.ranks,3):
		# Existing capped gold spark confirms the actual stronger signature,
		# never a separate cast, story action, or additional damage event.
		sim.drop_fx(p.p,2,.30)

static func starlight(sim,p:Dictionary,dt:float,_controls:Dictionary)->void:
	var h:Dictionary=p.hero
	var reach:=Kits.reach(7,variant(p))+25.*rank(p,14)
	if h.has("star_pending"):
		var pending:Dictionary=h.star_pending
		pending.left-=dt
		if pending.left<=0.:
			h.erase("star_pending")
			var center:Vector2=p.p
			# The hitscan is not a homing missile. The charged, visible energy
			# focus already shows its axis; never swing it at the last instant.
			var axis:Vector2=pending.dir
			var origin:=center+axis*MotionModel.BEAM_FOCUS_OFFSET
			var end:=center+axis*reach
			var power:=strength(sim,p)*2.65
			bolt(sim,7,origin,end,Kits.radius(7,variant(p))+2.*rank(p,15),power,"line",p)
			if form(p,1):disk(sim,7,center+axis*float(pending.dist),65.,power*.55,19.,"burst",p)
			if form(p,2):
				var offset:=axis.orthogonal()*33.
				bolt(sim,7,origin+offset,end+offset,15.+2.*rank(p,15),power*.72,"line",p)
			p.cast_dir=axis
			p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	if not charge(p,"star_cd",dt,.20) or h.has("star_pending") or not firing(p):return
	var origin:Vector2=p.p
	var mid:=target(sim,p,reach)
	if mid<0 and aimed(p):return
	var at:Vector2=sim.mobs[mid].p if mid>=0 else origin+ray(p)*reach*.8
	var axis:=dir_of(origin,at) if aimed(p) else ray(p)
	var delay:=Kits.duration(7,variant(p))
	h.star_cd=cooldown(p)
	# Lock the actual axis for the charge telegraph and the later release.
	# Running can continue in any direction; do not rotate the body here.
	h.star_pending={"left":delay,"dir":axis,"dist":clampf((at-origin).dot(axis),45.,reach),"target":mid if aimed(p) else -1}


static func on_shot(_sim,_p:Dictionary,_id:int,_direction:Vector2,_projectile:int,_power:float)->bool:
	return false # Secondary class perks remain distinct from the signature.

static func on_hit(sim,_p:Dictionary,_s:Dictionary,m:Dictionary,mid:int)->void:
	# A teammate can trigger a recording; secondary damage here does not create another recording.
	if not m.has("nw_record"):return
	var mark:Dictionary=m.nw_record
	m.erase("nw_record")
	if sim.t>float(mark.until) or not sim.mobs.has(mid):return
	var pos:Vector2=m.p
	sim.damage(mid,float(mark.power),Vector2.ZERO)
	fx(sim,6,"spark",pos,Vector2(12,0))

# Bounded host-only selection: score occupied circles and the useful corridor.
static func occupied_site(sim,p:Dictionary,reach:float,radius:float,away:Array=[],manual:bool=false)->Variant:
	var best_score:=-INF
	var best:Variant=null
	var origin:Vector2=p.p
	var minimum:=maxf(48.,radius*1.10)
	var preferred:=maxf(minimum,radius*1.50)
	var sectors:Array=[[],[],[],[],[],[],[],[]]
	var strong_available:=false
	for id in sim.mobs:
		var candidate:Vector2=sim.mobs[id].p
		var delta:=candidate-origin
		if delta.length_squared()>reach*reach:continue
		if manual and delta.length_squared()>1. and delta.normalized().dot(ray(p))<.40:continue
		var distinct:=true;var strong:=true
		for previous in away:
			var separation:=candidate.distance_to(Vector2(previous))
			if separation<minimum:distinct=false;break
			if separation<preferred:strong=false
		if not distinct:continue
		strong_available=strong_available or strong
		var sector:=posmod(roundi(delta.angle()/TAU*8.),8)
		sectors[sector].append({"p":candidate,"d":delta.length_squared(),"strong":strong})
	# At most four deterministic samples per angular sector, covering near,
	# middle and distant enemies. Scoring <=32 x MOB_LIMIT, not every pair.
	var shortlist:Array=[]
	for sector in sectors:
		var choices:Array=[]
		for entry in sector:
			if not strong_available or bool(entry.strong):choices.append(entry)
		choices.sort_custom(func(a,b):return float(a.d)<float(b.d))
		var count:=mini(4,choices.size())
		for i in count:
			var index:=0 if count==1 else roundi(float(choices.size()-1)*i/float(count-1))
			shortlist.append(choices[index].p)
	for candidate in shortlist:
		var delta:Vector2=Vector2(candidate)-origin
		var score:=0.
		for other in sim.mobs.values():
			var point:Vector2=other.p
			if point.distance_squared_to(candidate)<=radius*radius:score+=1.
			for previous in away:
				var prior:Vector2=previous
				if point.distance_squared_to(candidate)>radius*radius and point.distance_squared_to(prior)>radius*radius and Geometry2D.get_closest_point_to_segment(point,prior,candidate).distance_squared_to(point)<pow(maxf(28.,radius*.32),2.):score+=.6
		score-=delta.length()/maxf(1.,reach)*.20
		if score>best_score:best_score=score;best=candidate
	return best

static func projected_site(sim,p:Dictionary,reach:float,radius:float,first:Vector2,fallback:Vector2)->Vector2:
	var chosen=occupied_site(sim,p,reach,radius,[first])
	if chosen is Vector2:return chosen
	var direction:=dir_of(first,fallback,Vector2(p.f).orthogonal())
	return first+direction*maxf(80.,radius*1.50)

static func second_site(sim,p:Dictionary,id:int,fallback:Vector2)->Vector2:
	var other:=partner(sim,p,id)
	return other.p if not other.is_empty() else fallback

static func ward(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	var radius:=Kits.radius(0,variant(p))
	if charge(p,"guard_cd",dt,.12):
		h.guard_cd=Upgrades.guard_cycle(p.ranks)
		h.ward=true
		if form(p,2) or form(p,3):h.post=second_site(sim,p,id,Vector2(p.p)-Vector2(p.f)*86.)
		if form(p,2):h.reserve=true
		fx(sim,0,"ward",p.p,Vector2(23,0),.7)
	var attack_ready:=charge(p,"attack_cd",dt,.16) and firing(p)
	var origin:Vector2=p.p
	var post:=origin
	var attack_radius:=Upgrades.radius(p,radius)
	if attack_ready and (form(p,2) or form(p,3)):
		post=projected_site(sim,p,maxf(230.,attack_radius*2.7),attack_radius*.78,origin,second_site(sim,p,id,origin-Vector2(p.f)*86.))
	if attack_ready and (not aimed(p) or nearest_id(sim,p.p,Upgrades.radius(p,radius))>=0 or ((form(p,2) or form(p,3)) and nearest_id(sim,post,Upgrades.radius(p,radius*.78))>=0)):
		h.attack_cd=cooldown(p)
		var push:=100. if variant(p)==1 else 58.
		disk(sim,0,p.p,radius,strength(sim,p)*1.32,push+10.*rank(p,15),"burst",p)
		if form(p,1):
			var first:=nearest_id(sim,p.p,Upgrades.radius(p,radius+24.))
			if first>=0:
				var at:Vector2=sim.mobs[first].p
				bolt(sim,0,p.p,at,21.,strength(sim,p)*1.20,"line",p)
		if form(p,2):disk(sim,0,post,radius*.78,strength(sim,p)*.85,50.,"burst",p)
		if form(p,3):
			h.link_post=post
			bolt(sim,0,p.p,post,maxf(29.,attack_radius*.26),strength(sim,p)*1.25,"line",p)
		p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	elif attack_ready:h.attack_cd=.18
	if form(p,2) and h.get("reserve",false):h.post=second_site(sim,p,id,h.post)
	if charge(p,"ward_view",dt,.1):
		h.ward_view=.55
		if h.get("ward",false):fx(sim,0,"ward",p.p,Vector2(21,0),.60)
		if h.get("reserve",false):fx(sim,0,"ward",h.post,Vector2(19,0),.60)

static func ward_pop(sim,p:Dictionary,pos:Vector2,second:bool)->void:
	var h:Dictionary=p.hero
	h["reserve" if second else "ward"]=false
	disk(sim,0,pos,Kits.radius(0,variant(p)),strength(sim,p)*1.13,75.+10.*rank(p,15),"burst",p)
	sim.class_ward_pop(p,pos)
	if form(p,3):
		var rad:=Upgrades.radius(p,Kits.radius(0,variant(p)))
		var endpoint:=projected_site(sim,p,maxf(230.,rad*2.7),rad*.78,pos,Vector2(pos)+Vector2(p.f)*100.)
		bolt(sim,0,pos,endpoint,maxf(29.,rad*.26),strength(sim,p)*1.05,"line",p)
	p.guard_serial=int(p.get("guard_serial",0))+1
	p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1

static func absorb(sim,p:Dictionary,id:int)->bool:
	for k in sim.players:
		var owner:Dictionary=sim.players[k]
		if int(owner.role)!=0 or owner.down>0:continue
		if int(k)==id and owner.hero.get("ward",false):
			ward_pop(sim,owner,p.p,false)
			return true
		if int(k)!=id and form(owner,2) and owner.hero.get("reserve",false):
			owner.hero.post=p.p
			ward_pop(sim,owner,p.p,true)
			return true
	return false

static func frost(sim,p:Dictionary,dt:float)->void:
	var h:Dictionary=p.hero
	if not charge(p,"cd",dt,.2) or not firing(p):return
	var loc:Vector2=p.p
	var target:=target(sim,p,Kits.reach(1,variant(p))+12.*rank(p,14))
	if target<0:
		h.cd=.25
		return
	h.cd=cooldown(p)
	var old:Vector2=h.get("mirror",loc-Vector2(p.f)*42.)
	h.mirror=loc
	p.cast_dir=dir_of(loc,Vector2(sim.mobs[target].p),ray(p))
	frost_chain(sim,p,loc,target,1.)
	if form(p,1):
		if old.distance_squared_to(loc)<24.*24.:old=loc-Vector2(p.f)*38.
		var e:=nearest_id(sim,old,305.+12.*rank(p,14))
		fx(sim,1,"mirror",old,Vector2(14,0),.65)
		if e!=-1:frost_chain(sim,p,old,e,.48)
	p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1

static func frost_chain(sim,p:Dictionary,start:Vector2,first:int,scale:float)->void:
	var seen:Array=[]
	var last:=start
	var mid:=first
	var v:=strength(sim,p)*scale
	for i in range(Upgrades.rinn_hops(variant(p),p.ranks)):
		if mid<0 or not sim.mobs.has(mid):break
		var pos:Vector2=sim.mobs[mid].p
		fx(sim,1,"frost",last,pos)
		seen.append(mid)
		hit(sim,p,mid,v*(.76 if i>0 else 1.15),Vector2.ZERO)
		last=pos
		mid=nearest_id(sim,last,Upgrades.rinn_jump_reach(variant(p),p.ranks),seen)
	if form(p,2):
		var origin:=last
		for i in range(2):
			var other:=nearest_id(sim,origin,Upgrades.rinn_jump_reach(variant(p),p.ranks),seen)
			if other<0:break
			var pos:Vector2=sim.mobs[other].p
			fx(sim,1,"frost",origin,pos)
			seen.append(other)
			hit(sim,p,other,v*.60,Vector2.ZERO)
			last=pos;origin=pos
	if form(p,3):bolt(sim,1,last,p.p,12.,v*.85,"return",p)

static func gravity(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	var radius:=Kits.radius(2,variant(p))+5.*rank(p,14)
	if charge(p,"cd",dt,.25) and firing(p) and float(h.get("left",0.))<=0.:
		var reach:=Kits.reach(2,variant(p))
		var actual_radius:=Upgrades.radius(p,radius)
		var site=occupied_site(sim,p,reach,actual_radius,[],not aimed(p))
		if site==null and aimed(p):h.cd=.18
		else:
			h.duration=Kits.duration(2,variant(p))+.10*rank(p,15)
			h.cd=maxf(cooldown(p),float(h.duration)+.20)
			var center:Vector2=site if site is Vector2 else Vector2(p.p)+ray(p)*reach*.62
			h.wells=[center]
			if form(p,3):
				var off:=dir_of(p.p,center).orthogonal()*actual_radius*1.5
				h.wells.append(projected_site(sim,p,maxf(reach,actual_radius*2.),actual_radius,center,center+off))
			h.left=h.duration
			h.tick=.0;h.phase=.0
			p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
			for c in h.wells:disk(sim,2,c,radius,strength(sim,p)*(.48 if form(p,3) else .92),-24.,"burst",p)
	if float(h.get("left",0.))<=0.:return
	h.left-=dt;h.phase+=dt
	if charge(p,"tick",dt):
		h.tick=.20
		for c in h.wells:
			var center:Vector2=c
			fx(sim,2,"well",center,Vector2(Upgrades.radius(p,radius),float(h.phase)*3.),.26)
			for mid in sim.mobs.keys():
				if not sim.mobs.has(mid):continue
				var m:Dictionary=sim.mobs[mid]
				var d:Vector2=center-Vector2(m.p)
				if d.length_squared()<=pow(Upgrades.radius(p,radius),2.):
					var f:=.28 if int(m.k)==3 else 1.
					hit(sim,p,mid,strength(sim,p)*.17,d.normalized()*(92. if variant(p)==1 else 70.)*f)
			if form(p,1):
				var satellite:=center+Vector2.from_angle(float(h.phase)*4.2)*Upgrades.radius(p,radius)*.62
				disk(sim,2,satellite,25.,strength(sim,p)*.42,5.,"sat",p)
		if form(p,3) and h.wells.size()==2:
			var a:Vector2=h.wells[0];var b:Vector2=h.wells[1]
			var width:=maxf(29.,Upgrades.radius(p,radius)*.32)
			fx(sim,2,"line",a,b,.25)
			for mid in sim.mobs.keys():
				if not sim.mobs.has(mid):continue
				var pos:Vector2=sim.mobs[mid].p
				if Geometry2D.get_closest_point_to_segment(pos,a,b).distance_squared_to(pos)<width*width:
					hit(sim,p,mid,strength(sim,p)*.32,Vector2.ZERO)
	if h.left<=0.:
		for c in h.wells:
			if form(p,2):disk(sim,2,c,radius+12.,strength(sim,p)*1.55,120.,"burst",p)
			else:fx(sim,2,"burst",c,Vector2(radius*.55,0),.55)
		if form(p,3) and h.wells.size()==2:fx(sim,2,"line",h.wells[0],h.wells[1],.62)

# Choose an actual target inside the visible muzzle's sector when possible.
# A directed travelling wave cannot curve backward at birth.
static func forward_target(sim,p:Dictionary,reach:float)->int:
	var origin:=Vector2(p.p)
	var forward:=MotionModel.visible_forward(p)
	var closest:=reach*reach
	var winner:=-1
	for key in sim.mobs:
		var delta:=Vector2(sim.mobs[key].p)-origin
		if delta.length_squared()<=closest and (delta.length_squared()<1. or delta.normalized().dot(forward)>=cos(MotionModel.FACING_HALF_STEP-.005)):
			winner=int(key);closest=delta.length_squared()
	return winner

static func tide(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"cd",dt,.22) and firing(p) and h.get("waves",[]).is_empty():
		var reach:=Kits.reach(3,variant(p))
		var mid:=target(sim,p,reach)
		if mid<0 and aimed(p):h.cd=.18
		else:
			h.cd=cooldown(p)
			var start:Vector2=p.p
			var front:=forward_target(sim,p,reach) if aimed(p) else -1
			var wanted:=dir_of(start,Vector2(sim.mobs[front].p)) if front>=0 else (MotionModel.visible_forward(p) if aimed(p) else ray(p))
			var d:=MotionModel.launch_direction(p,wanted)
			var dist:=clampf(start.distance_to(sim.mobs[front].p)+26.,115.,reach) if front>=0 else reach
			var forward:=MotionModel.visible_forward(p)
			if form(p,1):
				# Reserve space for both branches in the same muzzle sector.
				var a:=wrapf(d.angle()-forward.angle(),-PI,PI)
				d=forward.rotated(clampf(a,-MotionModel.FACING_HALF_STEP+.145,MotionModel.FACING_HALF_STEP-.145))
			var muzzle:=start+forward*MotionModel.PROJECTILE_MUZZLE_OFFSET
			var waves:Array=[]
			for i in range(2 if form(p,1) else 1):
				var arm:=d.rotated((-.14 if i==0 else .14) if form(p,1) else 0.)
				waves.append({"p":muzzle,"end":start+arm*dist,"leg":0,"slot":i,"born":sim.t,"dir":arm,"seen":{},"age":0.,"vfx":0.})
			h.waves=waves
			p.cast_dir=d
			p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	if not h.has("waves"):return
	for i in range(h.waves.size()-1,-1,-1):
		var w:Dictionary=h.waves[i]
		var leg:int=w.leg
		var goal:Vector2=Vector2(p.p) if leg==2 else Vector2(w.end)
		var prev:Vector2=w.p
		var pos:=prev.move_toward(goal,([450.,560.,390.][variant(p)]+35.*rank(p,14))*dt)
		w.p=pos
		w.dir=dir_of(prev,goal)
		w.age+=dt
		w.vfx-=dt
		if w.vfx<=0.:
			w.vfx=.065
			var dir:=dir_of(prev,goal)
			fx(sim,3,"crest",pos,dir,.16)
		for mid in sim.mobs.keys():
			if w.seen.has(mid) or not sim.mobs.has(mid):continue
			var m:Dictionary=sim.mobs[mid]
			var nearest_point:=prev if prev.distance_squared_to(pos)<.0001 else Geometry2D.get_closest_point_to_segment(m.p,prev,pos)
			if nearest_point.distance_squared_to(m.p)>pow(Kits.radius(3,variant(p))+3.*rank(p,15),2.):continue
			w.seen[mid]=true
			var multi:=.72 if form(p,1) else 1.
			hit(sim,p,mid,strength(sim,p)*multi*(1.12 if leg==0 else .93),dir_of(prev,goal)*14.)
		if form(p,2) and leg>0:
			for g in sim.gems.values():
				if pos.distance_squared_to(g.p)<70.*70.:g["rush"]=true
		if pos.distance_to(goal)<2.:
			if leg==2:
				h.waves.remove_at(i)
				continue
			if leg==0 and form(p,3):
				var peer:=partner(sim,p,id)
				var lateral:Vector2=dir_of(p.p,pos).orthogonal()*(92. if i==0 else -92.)
				var bend:Vector2=Vector2(peer.p) if not peer.is_empty() else pos+lateral
				if peer.is_empty():
					var near:=nearest_id(sim,bend,105.)
					if near>=0:bend=sim.mobs[near].p
				if bend.distance_to(pos)<48. or bend.distance_to(p.p)<44. or bend.distance_to(pos)>245.:bend=pos+lateral
				w.leg=1
				w.end=bend
			else:w.leg=2
			w.seen={}
		if w.age>3.1 and i<h.waves.size():h.waves.remove_at(i)

static func thorn(sim,p:Dictionary,dt:float)->void:
	var h:Dictionary=p.hero
	var base_radius:=Kits.radius(4,variant(p))
	var actual_radius:=Upgrades.radius(p,base_radius)
	# Aura is centered on the owner, not a selected victim. A pulse has one
	# damage event per enemy and bounded death echoes to avoid recursion.
	if not charge(p,"cd",dt,.22) or not firing(p):return
	if aimed(p) and nearest_id(sim,p.p,actual_radius+(Upgrades.radius(p,35.) if form(p,1) else 0.))<0:return
	h.cd=cooldown(p)
	p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	h.aura_pulses=int(h.get("aura_pulses",0))+1
	var power:=strength(sim,p)
	var at:Vector2=p.p
	fx(sim,4,"burst",at,Vector2(actual_radius,0),.38)
	var deaths:Array=[]
	for mid in sim.mobs.keys():
		if not sim.mobs.has(mid):continue
		var m:Dictionary=sim.mobs[mid]
		var distance:=Vector2(m.p).distance_to(at)
		var dealt:=power if distance<=actual_radius else (power*.52 if form(p,1) and distance<=actual_radius+Upgrades.radius(p,35.) else 0.)
		if dealt<=0.:continue
		var old:Vector2=m.p
		if int(m.k) not in [3,7] and Upgrades.essa_root(p.ranks)>0.:m.nw_root_t=maxf(float(m.get("nw_root_t",0.)),float(sim.t)+Upgrades.essa_root(p.ranks))
		hit(sim,p,mid,dealt,dir_of(at,old)*Upgrades.essa_push(p.ranks))
		if not sim.mobs.has(mid) and form(p,2) and deaths.size()<2:deaths.append(old)
	for pos in deaths:disk(sim,4,pos,63.,power*.55,20.,"burst",p)
	if form(p,1):fx(sim,4,"trap",at,Vector2(actual_radius+Upgrades.radius(p,35.),0),.42)
	if form(p,3) and int(h.aura_pulses)%3==0:disk(sim,4,at,base_radius*.84,power*.85,34.,"burst",p)

static func lure(sim,m:Dictionary,normal_dest:Vector2)->Vector2:
	if int(m.k)==3:return normal_dest
	if float(m.get("nw_root_t",-1.))>sim.t:return m.p
	var result:=normal_dest
	var dist:=INF
	for q in sim.players.values():
		if q.role!=5 or q.down>0:continue
		var sources:Array=[]
		if float(q.hero.get("stage",0.))>0.:sources.append_array(q.hero.get("copies",[]))
		for decoy in q.get("kit_decoys",[]):sources.append(decoy.p)
		var trait_pos:Variant=sim.class_lure(q)
		if trait_pos is Vector2:sources.append(trait_pos)
		for source in sources:
			var d:=Vector2(m.p).distance_squared_to(source)
			if d<dist and d<=pow(Upgrades.radius(q,148.+9.*rank(q,14)),2.):
				dist=d
				result=source
	return result

static func theatre(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"cd",dt,.25) and firing(p) and float(h.get("stage",0.))<=0.:
		var reach:=Kits.reach(5,variant(p))
		var radius:=Upgrades.radius(p,Kits.radius(5,variant(p)))
		var pos:Vector2=p.p
		var site=occupied_site(sim,p,reach,radius,[],not aimed(p))
		if site==null and aimed(p):h.cd=.18;return
		h.cd=cooldown(p)
		var a:Vector2=site if site is Vector2 else pos+ray(p)*maxf(100.,reach*.65)
		h.copies=[a]
		if form(p,3):
			var direction:=dir_of(pos,a,ray(p))
			h.copies.append(projected_site(sim,p,reach,radius,a,a+direction.orthogonal()*radius*1.4))
		h.stage=Kits.duration(5,variant(p))
		h.ghost=0.
		p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	if float(h.get("stage",0.))<=0.:return
	h.stage-=dt
	if charge(p,"ghost",dt):
		h.ghost=.35
		for decoy in h.copies:fx(sim,5,"lure",decoy,Vector2(13,0),.4)
	if h.stage<=0.:
		for point in h.copies:
			var source:Vector2=point
			disk(sim,5,source,Kits.radius(5,variant(p))+5.*rank(p,15),strength(sim,p)*2.2,38.,"burst",p)
			if form(p,1):
				for m in sim.mobs.values():
					if m.k!=3 and source.distance_squared_to(m.p)<pow(Upgrades.radius(p,74.),2.):
						m.nw_root_t=sim.t+1.25
						m.vel=Vector2.ZERO
				fx(sim,5,"trap",source,Vector2(Upgrades.radius(p,74.),0),.7)
			if form(p,2):
				var mid:=nearest_id(sim,source,Upgrades.radius(p,270.))
				if mid>=0:
					var d:=dir_of(source,sim.mobs[mid].p)
					bolt(sim,5,source,source+d*229.,16.,strength(sim,p)*1.15,"fox",p)
		if form(p,3) and h.copies.size()>=2:bolt(sim,5,h.copies[0],h.copies[1],maxf(30.,Upgrades.radius(p,Kits.radius(5,variant(p)))*.32),strength(sim,p)*1.60,"trapline",p)

static func radio(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"cd",dt,.25) and firing(p) and h.get("broadcast",[]).is_empty():
		if aimed(p) and nearest_id(sim,p.p,(Kits.reach(6,variant(p))*1.6+8.*rank(p,14) if form(p,3) else Upgrades.radius(p,Kits.radius(6,variant(p))+8.*rank(p,14))))<0:return
		h.cd=cooldown(p)
		var centers:Array=[Vector2(p.p)]
		var anchors:Array=[id]
		if form(p,1):
			var buddy:=partner(sim,p,id)
			var at:Vector2
			var buddy_id:=-1
			if buddy.is_empty():
				var far:=0.
				at=Vector2(p.p)+Vector2(p.f)*86.
				for m in sim.mobs.values():
					var dist:=Vector2(p.p).distance_squared_to(m.p)
					if dist>far and dist<270.*270.:
						far=dist
						at=m.p
			else:
				at=buddy.p
				for key in sim.players:
					if int(key)!=id and sim.players[key].down<=0:
						buddy_id=int(key)
						break
			centers.append(at)
			anchors.append(buddy_id)
		h.broadcast=[]
		for j in range(centers.size()):
			var c:Vector2=centers[j]
			var mid:=nearest_id(sim,c,350.)
			var face:=dir_of(c,sim.mobs[mid].p).angle() if aimed(p) and mid!=-1 else ray(p).angle()
			h.broadcast.append({"c":c,"anchor":anchors[j],"age":-.24*j,"seen":{},"face":face,"vfx":0.,"scale":.68 if j==1 else 1.,"duration":1.1 if form(p,3) else Kits.duration(6,variant(p))})
		p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	var waves:Array=h.get("broadcast",[])
	for i in range(waves.size()-1,-1,-1):
		var w:Dictionary=waves[i]
		w.age+=dt
		if w.age<0.:continue
		var anchor:=int(w.get("anchor",-1))
		if sim.players.has(anchor):
			w.c=sim.players[anchor].p
		var c:Vector2=w.c
		var turn:=form(p,3)
		var duration:float=w.duration
		var phase:=clampf(float(w.age)/duration,0.,1.)
		var r:=16.+phase*(Upgrades.radius(p,Kits.radius(6,variant(p))+8.*rank(p,14))-16.)
		var a:=float(w.face)-1.2+phase*2.4
		var end:=c+Vector2.from_angle(a)*(Kits.reach(6,variant(p))*1.6+12.*rank(p,14))
		w.vfx-=dt
		if w.vfx<=0.:
			w.vfx=.085
			fx(sim,6,"scan" if turn else "radio",c,end if turn else Vector2(r,0),.13)
		for mid in sim.mobs.keys():
			if w.seen.has(mid) or not sim.mobs.has(mid):continue
			var pos:Vector2=sim.mobs[mid].p
			var hit:=false
			if turn:
				hit=Geometry2D.get_closest_point_to_segment(pos,c,end).distance_squared_to(pos)<pow(17.+2.5*rank(p,15),2.)
			else:hit=absf(c.distance_to(pos)-r)<19.+2.5*rank(p,15)
			if not hit:continue
			w.seen[mid]=true
			hit(sim,p,mid,strength(sim,p)*1.50*float(w.scale),Vector2.ZERO)
			if form(p,2) and sim.mobs.has(mid):sim.mobs[mid].nw_record={"until":sim.t+2.7,"power":strength(sim,p)*1.15}
		if phase>=1.:waves.remove_at(i)
