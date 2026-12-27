extends RefCounted
# Hero-specific primary attack mechanics. Signature ability and evolutions are separate.
const Kits=preload("res://src/loadouts.gd")
const Powers=preload("res://src/hero_power.gd")

static func target(sim,from:Vector2,aim:Vector2,reach:float)->int:
	var chosen:=-1
	var best:=reach*reach
	for key in sim.mobs:
		var delta:Vector2=Vector2(sim.mobs[key].p)-from
		var distance:=delta.length_squared()
		if distance>best or (distance>1. and delta.normalized().dot(aim)<.45):continue
		chosen=int(key);best=distance
	return chosen

static func line(sim,p:Dictionary,id:int,a:Vector2,b:Vector2,width:float,power:float,kind:String="line")->void:
	Powers.fx(sim,int(p.role),kind,a,b,.30)
	var dir:=Powers.dir_of(a,b)
	for mid in sim.mobs.keys():
		if not sim.mobs.has(mid):continue
		var at:Vector2=sim.mobs[mid].p
		if Geometry2D.get_closest_point_to_segment(at,a,b).distance_squared_to(at)<=width*width:
			sim.primary_hit(id,mid,power,dir*22.)

static func radial(sim,p:Dictionary,id:int,center:Vector2,radius:float,power:float,pull:bool=false)->void:
	Powers.fx(sim,int(p.role),"burst",center,Vector2(radius,0),.33)
	for mid in sim.mobs.keys():
		if not sim.mobs.has(mid):continue
		var delta:Vector2=Vector2(sim.mobs[mid].p)-center
		if delta.length_squared()<=radius*radius:
			sim.primary_hit(id,mid,power,delta.normalized()*(-85. if pull else 60.))

static func cone(sim,p:Dictionary,id:int,aim:Vector2,reach:float,power:float)->void:
	Powers.fx(sim,int(p.role),"cone",p.p,Vector2(reach,aim.angle()),.30)
	for mid in sim.mobs.keys():
		if not sim.mobs.has(mid):continue
		var delta:Vector2=Vector2(sim.mobs[mid].p)-Vector2(p.p)
		if delta.length_squared()<=reach*reach and (delta.length_squared()<1. or delta.normalized().dot(aim)>=cos(.65)):
			sim.primary_hit(id,mid,power,aim*48.)

static func chain(sim,p:Dictionary,id:int,first:int,power:float,rooted:bool=false)->void:
	var seen:Array=[]
	var last:Vector2=p.p
	var mid:=first
	for i in (2 if rooted else 3):
		if mid<0 or not sim.mobs.has(mid):return
		var at:Vector2=sim.mobs[mid].p
		Powers.fx(sim,int(p.role),"vine" if rooted else "frost",last,at,.30)
		if rooted and int(sim.mobs[mid].k)!=3:
			sim.mobs[mid].nw_root_t=sim.t+.65
			sim.mobs[mid].vel=Vector2.ZERO
		sim.primary_hit(id,mid,power*pow(.78,i),Vector2.ZERO)
		seen.append(mid);last=at
		mid=Powers.nearest_id(sim,at,118.,seen)

static func mark(p:Dictionary,mid:int,power:float)->void:
	if mid<0:return
	if p.kit_curses.size()>=8 and not p.kit_curses.has(mid):return
	p.kit_curses[mid]={"left":1.5,"cd":.0,"power":power*.40}

static func decoy(p:Dictionary,at:Vector2,power:float)->void:
	if p.kit_decoys.size()>=4:return
	p.kit_decoys.append({"p":at,"left":1.05,"power":power})

static func projectile(sim,p:Dictionary,id:int,origin:Vector2,aim:Vector2,k:int,power:float,reach:float,fast:float=0.)->void:
	sim.shot(origin,aim,k,power,id,int(p.role),reach,fast)

static func attack(sim,p:Dictionary,id:int,aim:Vector2,power:float,count:int)->void:
	var role:=int(p.role)
	var slot:=int(p.weapon)
	var mode:=Kits.mode_for(role,slot)
	var reach:=Kits.reach(role,slot)
	var origin:Vector2=p.p
	var primary:=power*Kits.power(role,slot)
	var group_power:=primary*(1.+.32*(count-1))
	var first:=target(sim,origin,aim,reach)
	var at:Vector2=sim.mobs[first].p if first>=0 else origin+aim*minf(150.,reach)
	var legend:=int(p.ranks[26])>0
	match mode:
		"cone":cone(sim,p,id,aim,reach+(35. if legend and role==0 else 0.),group_power)
		"pulse":radial(sim,p,id,origin,reach+(40. if legend and role==0 else 0.),group_power)
		"whirlpool":radial(sim,p,id,origin,reach,group_power,true)
		"line":
			line(sim,p,id,origin,origin+aim*reach,14.+(5. if role==3 else 0.),group_power)
		"chain","root_chain":chain(sim,p,id,first,group_power,mode=="root_chain")
		"mirror":
			var old:Vector2=p.get("kit_anchor",origin-aim*40.)
			var ghost_dir:=Powers.dir_of(old,at,aim)
			projectile(sim,p,id,origin,aim,0,group_power*.7,reach)
			projectile(sim,p,id,old,ghost_dir,0,group_power*.7,reach)
		"gravity":radial(sim,p,id,at,88.,group_power,true)
		"curse":
			if first>=0:
				mark(p,first,group_power)
				Powers.fx(sim,role,"vine",origin,at,.32)
		"decoy":
			decoy(p,at,group_power)
			Powers.fx(sim,role,"lure",at,Vector2(12,0),.48)
		"duet":
			var buddy:=Powers.partner(sim,p,id)
			var second:Vector2=Vector2(buddy.p) if not buddy.is_empty() else at
			radial(sim,p,id,origin,106.,group_power*.72)
			radial(sim,p,id,second,104.,group_power*.82)
			if not buddy.is_empty():buddy.hp=minf(buddy.maxhp,buddy.hp+1.)
		"satellites":
			for i in mini(5,1+count):projectile(sim,p,id,origin,aim.rotated((i-((count)*.5))*.22),1,primary,reach)
		"twin":
			var side:=aim.orthogonal()*11.
			projectile(sim,p,id,origin+side,aim,3,group_power,reach)
			projectile(sim,p,id,origin-side,aim,3,group_power,reach)
		"supernova":
			projectile(sim,p,id,origin,aim,2,group_power,reach,680.)
		_:
			for i in count:
				projectile(sim,p,id,origin,aim.rotated((i-(count-1)*.5)*.11),Kits.projectile(role,slot),primary,reach)
	if legend:
		match role:
			0:p.inv=maxf(p.inv,.22)
			1:
				var old:Vector2=p.get("kit_anchor",origin-aim*48.)
				line(sim,p,id,old,old+Powers.dir_of(old,at,aim)*reach,11.,group_power*.55,"frost")
			2:radial(sim,p,id,at,128.,group_power*.55,true)
			3:line(sim,p,id,origin,origin+aim*360.,30.,group_power*.65)
			4:
				if first>=0:
					mark(p,first,group_power)
					var extra:=Powers.nearest_id(sim,at,190.,[first])
					if extra>=0:mark(p,extra,group_power)
			5:decoy(p,at+aim.orthogonal()*44.,group_power*.65)
			6:
				var buddy:=Powers.partner(sim,p,id)
				radial(sim,p,id,Vector2(buddy.p) if not buddy.is_empty() else at,135.,group_power*.80)
			7:
				if int(p.fired)%3==0:line(sim,p,id,origin,origin+aim*760.,28.,group_power*1.10)
	p.kit_anchor=origin

static func tick(sim,p:Dictionary,id:int,dt:float)->void:
	for mid in p.kit_curses.keys():
		if not sim.mobs.has(mid):
			p.kit_curses.erase(mid);continue
		var curse:Dictionary=p.kit_curses[mid]
		curse.left-=dt;curse.cd-=dt
		if curse.cd<=0.:
			curse.cd=.5
			Powers.fx(sim,int(p.role),"sigil",sim.mobs[mid].p,Vector2(14,0),.35)
			sim.primary_hit(id,int(mid),float(curse.power),Vector2.ZERO)
		if curse.left<=0. and p.kit_curses.has(mid):p.kit_curses.erase(mid)
	for i in range(p.kit_decoys.size()-1,-1,-1):
		var d:Dictionary=p.kit_decoys[i]
		d.left-=dt
		if d.left<=0.:
			radial(sim,p,id,d.p,90.,float(d.power))
			p.kit_decoys.remove_at(i)
