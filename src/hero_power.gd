extends RefCounted
const Upgrades=preload("res://src/upgrades.gd")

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

static func bolt(sim,role:int,a:Vector2,b:Vector2,width:float,power:float,kind:String="line") -> void:
	fx(sim,role,kind,a,b)
	for mid in sim.mobs.keys():
		var at:Vector2=sim.mobs[mid].p
		var near:=a if a.distance_squared_to(b)<.01 else Geometry2D.get_closest_point_to_segment(at,a,b)
		if near.distance_squared_to(at)>width*width: continue
		sim.damage(mid,power,dir_of(a,b)*12.)

static func disk(sim,role:int,at:Vector2,rad:float,power:float,push:float,kind:String="burst") -> void:
	fx(sim,role,kind,at,Vector2(rad,0))
	for mid in sim.mobs.keys():
		var m:Dictionary=sim.mobs[mid]
		if at.distance_squared_to(m.p)<=rad*rad: sim.damage(mid,power,dir_of(at,m.p)*push)

static func rank(p:Dictionary,index:int)->int:
	var ranks:Array=p.get("ranks",[])
	return int(ranks[index]) if index<ranks.size() else 0

static func cooldown(p:Dictionary,base:float)->float:
	return base/Upgrades.signature_frequency(p.ranks)

static func strength(sim,p:Dictionary)->float:
	return Upgrades.signature_strength(int(sim.lv),p.ranks)

static func form(p:Dictionary, n:int)->bool:
	return bool(int(p.get("form_mask",(1<<clampi(int(p.get("form",0)),0,3))-1)) & (1<<(n-1)))

static func charge(p:Dictionary, key:String, dt:float, initial:float=0.) -> bool:
	p.hero[key]=float(p.hero.get(key,initial))-dt
	return float(p.hero[key])<=0.

static func advance(sim,p:Dictionary,id:int,dt:float,_aim:Vector2,_input:Dictionary)->void:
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

static func starlight(sim,p:Dictionary,dt:float,controls:Dictionary)->void:
	if not charge(p,"star_cd",dt,.55):return
	var origin:Vector2=p.p
	var target:=nearest_id(sim,origin,550.+25.*rank(p,14))
	if target<0:return
	var at:Vector2=sim.mobs[target].p
	var axis:=dir_of(origin,at)
	if not controls.get("auto",true):
		if not controls.get("fire",false):return
		axis=Vector2(controls.get("a",axis)).normalized()
		if axis.is_zero_approx():return
		at=origin+axis*clampf((at-origin).dot(axis),45.,550.+25.*rank(p,14))
	p.hero.star_cd=cooldown(p,2.5 if form(p,3) else 3.4)
	p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	p.f=axis
	var end:=origin+axis*(620.+25.*rank(p,14))
	var power:=strength(sim,p)*3.7
	bolt(sim,7,origin,end,14.+2.*rank(p,15),power)
	if form(p,1):disk(sim,7,at,65.,power*.45,19.)
	if form(p,2):
		var offset:=axis.orthogonal()*22.
		bolt(sim,7,origin+offset,end+offset,15.+2.*rank(p,15),power*.62)

static func on_shot(_sim,_p:Dictionary,_id:int,_direction:Vector2,_projectile:int,_power:float)->bool:
	return false # Signatures supplement the player's independently chosen weapon.

static func on_hit(sim,_p:Dictionary,_s:Dictionary,m:Dictionary,mid:int)->void:
	# A teammate can trigger a recording; secondary damage here does not create another recording.
	if not m.has("nw_record"):return
	var mark:Dictionary=m.nw_record
	m.erase("nw_record")
	if sim.t>float(mark.until) or not sim.mobs.has(mid):return
	var pos:Vector2=m.p
	sim.damage(mid,float(mark.power),Vector2.ZERO)
	fx(sim,6,"spark",pos,Vector2(12,0))

static func second_site(sim,p:Dictionary,id:int,fallback:Vector2)->Vector2:
	var other:=partner(sim,p,id)
	return other.p if not other.is_empty() else fallback

static func ward(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"guard_cd",dt,.12):
		h.guard_cd=cooldown(p,5.8*(.8 if int(p.get("weapon",0))==0 else 1.))
		h.ward=true
		if form(p,3):h.post=second_site(sim,p,id,Vector2(p.p)-Vector2(p.f)*66.)
		fx(sim,0,"ward",p.p,Vector2(23,0),.7)
		if form(p,2):
			h.reserve=true
			h.post=second_site(sim,p,id,Vector2(p.p)-Vector2(p.f)*66.)
			fx(sim,0,"ward",h.post,Vector2(22,0),.7)
	if form(p,1) and charge(p,"counter",dt,.3):
		h.counter=.30
		if h.get("ward",false) and nearest_id(sim,p.p,78.)!=-1:
			ward_pop(sim,p,p.p,false)
		if form(p,2) and h.get("reserve",false):
			h.post=second_site(sim,p,id,h.post)
			if nearest_id(sim,h.post,65.)!=-1:ward_pop(sim,p,h.post,true)
	# Held wards remain readable, not just the charging flash.
	if charge(p,"ward_view",dt,.1):
		h.ward_view=.55
		if h.get("ward",false):fx(sim,0,"ward",p.p,Vector2(21,0),.60)
		if h.get("reserve",false):fx(sim,0,"ward",h.post,Vector2(19,0),.60)

static func ward_pop(sim,p:Dictionary,pos:Vector2,second:bool)->void:
	var h:Dictionary=p.hero
	h["reserve" if second else "ward"]=false
	disk(sim,0,pos,83.+6.*rank(p,14)+(45. if rank(p,26)>0 else 0.),strength(sim,p)*1.13,75.+10.*rank(p,15))
	sim.class_ward_pop(p,pos)
	if form(p,3) and h.has("post"):
		bolt(sim,0,p.p,h.post,18.,strength(sim,p)*.8)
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
	if not charge(p,"cd",dt,.4):return
	var loc:Vector2=p.p
	var target:=nearest_id(sim,loc,330.+12.*rank(p,14))
	if target<0:
		h.cd=.25
		return
	h.cd=cooldown(p,2.65)
	var old:Vector2=h.get("mirror",loc-Vector2(p.f)*42.)
	h.mirror=loc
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
	for i in range(2):
		if mid<0 or not sim.mobs.has(mid):break
		var pos:Vector2=sim.mobs[mid].p
		fx(sim,1,"frost",last,pos)
		seen.append(mid)
		sim.damage(mid,v*(.8 if i>0 else 1.),Vector2.ZERO)
		last=pos
		mid=nearest_id(sim,last,120.+9.*rank(p,15),seen)
	if form(p,2):
		var origin:=last
		for i in range(2):
			var other:=nearest_id(sim,origin,115.+9.*rank(p,15),seen)
			if other<0:break
			var pos:Vector2=sim.mobs[other].p
			fx(sim,1,"frost",origin,pos)
			seen.append(other)
			sim.damage(other,v*.60,Vector2.ZERO)
			last=pos
	if form(p,3):bolt(sim,1,last,p.p,12.,v*.58,"return")

static func gravity(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"cd",dt,.5):
		var mid:=nearest_id(sim,p.p,320.)
		if mid<0:h.cd=.35
		else:
			h.cd=cooldown(p,5.3)
			var center:Vector2=sim.mobs[mid].p
			h.wells=[center]
			if form(p,3):
				var peer:=partner(sim,p,id)
				var off:=dir_of(p.p,center).orthogonal()*92.
				var b:Vector2=Vector2(peer.p) if not peer.is_empty() else center+off
				if b.distance_to(center)<56.:b=center+off
				h.wells.append(b)
				bolt(sim,2,center,b,17.,strength(sim,p)*.7)
			h.left=2.45+.16*rank(p,15)
			h.tick=.0
			h.phase=.0
			p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	if float(h.get("left",0.))<=0.:return
	h.left-=dt
	h.phase+=dt
	if charge(p,"tick",dt):
		h.tick=.22
		for c in h.wells:
			var center:Vector2=c
			fx(sim,2,"well",center,Vector2(83.+5.*rank(p,14),float(h.phase)*3.),.26)
			for mid in sim.mobs.keys():
				var m:Dictionary=sim.mobs[mid]
				var d:Vector2=center-Vector2(m.p)
				if d.length_squared()<=pow(83.+5.*rank(p,14),2.):
					var f:=.28 if int(m.k)==3 else 1.
					sim.damage(mid,strength(sim,p)*.085,d.normalized()*68.*f)
			if form(p,1):
				var satellite:=center+Vector2.from_angle(float(h.phase)*4.2)*51.
				disk(sim,2,satellite,23.,strength(sim,p)*.29,5.,"sat")
	if h.left<=0. and form(p,2):
		for c in h.wells:disk(sim,2,c,94.+5.*rank(p,14),strength(sim,p)*1.12,102.)

static func tide(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"cd",dt,.32):
		var mid:=nearest_id(sim,p.p,310.)
		if mid<0:h.cd=.25
		else:
			h.cd=cooldown(p,3.45)
			var start:Vector2=p.p
			var d:=dir_of(start,sim.mobs[mid].p)
			var dist:=clampf(start.distance_to(sim.mobs[mid].p)+26.,115.,245.)
			var waves:Array=[]
			for i in range(2 if form(p,1) else 1):
				var arm:=d.rotated((-.14 if i==0 else .14) if form(p,1) else 0.)
				waves.append({"p":start,"end":start+arm*dist,"leg":0,"slot":i,"born":sim.t,"dir":arm,"seen":{},"age":0.,"vfx":0.})
			h.waves=waves
			p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	if not h.has("waves"):return
	for i in range(h.waves.size()-1,-1,-1):
		var w:Dictionary=h.waves[i]
		var leg:int=w.leg
		var goal:Vector2=Vector2(p.p) if leg==2 else Vector2(w.end)
		var prev:Vector2=w.p
		var pos:=prev.move_toward(goal,(420.+35.*rank(p,14))*dt)
		w.p=pos
		w.dir=dir_of(prev,goal)
		w.age+=dt
		w.vfx-=dt
		if w.vfx<=0.:
			w.vfx=.065
			var dir:=dir_of(prev,goal)
			fx(sim,3,"crest",pos,dir,.16)
		for mid in sim.mobs.keys():
			if w.seen.has(mid):continue
			var m:Dictionary=sim.mobs[mid]
			var nearest_point:=prev if prev.distance_squared_to(pos)<.0001 else Geometry2D.get_closest_point_to_segment(m.p,prev,pos)
			if nearest_point.distance_squared_to(m.p)>pow(27.+3.*rank(p,15),2.):continue
			w.seen[mid]=true
			var multi:=.72 if form(p,1) else 1.
			sim.damage(mid,strength(sim,p)*multi*(.9 if leg==0 else .75),dir_of(prev,goal)*14.)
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
				if bend.distance_to(pos)<48. or bend.distance_to(p.p)<44.:bend=pos+lateral
				w.leg=1
				w.end=bend
			else:w.leg=2
			w.seen={}
		if w.age>3.1 and i<h.waves.size():h.waves.remove_at(i)

static func thorn(sim,p:Dictionary,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"cd",dt,.55):
		var mid:=nearest_id(sim,p.p,325.)
		if mid<0:h.cd=.25
		else:
			h.cd=cooldown(p,4.)
			h.victim=mid
			h.contract=2.4+.18*rank(p,14)
			h.ink=0.
			h.heir=true
			h.page=sim.mobs[mid].p
			h.second=nearest_id(sim,h.page,147.,[mid]) if form(p,1) else -1
			p.action_age=0.;p.cast_serial=int(p.get("cast_serial",0))+1
	if float(h.get("contract",0.))>0.:
		h.contract-=dt
		var mid:int=h.victim
		if sim.mobs.has(mid):
			h.page=sim.mobs[mid].p
			if charge(p,"ink",dt):
				h.ink=maxf(.31,.55-.02*rank(p,15))
				fx(sim,4,"sigil",h.page,Vector2(15,0),.43)
				sim.damage(mid,strength(sim,p)*.42,Vector2.ZERO)
				if form(p,1) and sim.mobs.has(h.second):
					var b:Vector2=sim.mobs[h.second].p
					fx(sim,4,"vine",h.page,b,.4)
					sim.damage(h.second,strength(sim,p)*.28,Vector2.ZERO)
		if not sim.mobs.has(mid) or h.contract<=0.:
			if form(p,3):
				if not h.has("pods"):h.pods=[]
				if h.pods.size()<3:
					h.pods.append({"p":h.page,"ttl":.62})
					fx(sim,4,"seed",h.page,Vector2(48,0),.63)
			if not sim.mobs.has(mid) and h.heir and form(p,2):
				var next:=nearest_id(sim,h.page,170.)
				if next>=0:
					h.victim=next
					h.contract=1.2
					h.ink=.04
					h.heir=false
					h.second=nearest_id(sim,sim.mobs[next].p,147.,[next]) if form(p,1) else -1
					fx(sim,4,"vine",h.page,sim.mobs[next].p,.45)
				else:h.contract=0.
			else:h.contract=0.
	if h.has("pods"):
		for i in range(h.pods.size()-1,-1,-1):
			var pod:Dictionary=h.pods[i]
			pod.ttl-=dt
			if pod.ttl<=0.:
				disk(sim,4,pod.p,57.,strength(sim,p)*.85,16.)
				h.pods.remove_at(i)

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
			if d<dist and d<=pow(148.+9.*rank(q,14),2.):
				dist=d
				result=source
	return result

static func theatre(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"cd",dt,1.15):
		h.cd=cooldown(p,5.1)
		var pos:Vector2=p.p
		var threat:=nearest_id(sim,pos,345.)
		var d:=dir_of(pos,sim.mobs[threat].p) if threat>=0 else Vector2(p.f)
		var a:=pos+d*52.
		h.copies=[a]
		if form(p,3):
			var b:=second_site(sim,p,id,pos-d*65.)
			if b.distance_to(a)<40.:b=pos-d*74.
			h.copies.append(b)
		h.stage=2.15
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
			disk(sim,5,source,62.+5.*rank(p,15),strength(sim,p)*.92,12.)
			if form(p,1):
				for m in sim.mobs.values():
					if m.k!=3 and source.distance_squared_to(m.p)<74.*74.:
						m.nw_root_t=sim.t+1.25
						m.vel=Vector2.ZERO
				fx(sim,5,"trap",source,Vector2(74,0),.7)
			if form(p,2):
				var mid:=nearest_id(sim,source,270.)
				if mid>=0:
					var d:=dir_of(source,sim.mobs[mid].p)
					bolt(sim,5,source,source+d*229.,16.,strength(sim,p)*.88,"fox")
		if form(p,3) and h.copies.size()>=2:bolt(sim,5,h.copies[0],h.copies[1],19.,strength(sim,p)*1.05,"trapline")

static func radio(sim,p:Dictionary,id:int,dt:float)->void:
	var h:Dictionary=p.hero
	if charge(p,"cd",dt,.58):
		h.cd=cooldown(p,3.4)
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
			var face:=dir_of(c,sim.mobs[mid].p).angle() if mid!=-1 else Vector2(p.f).angle()
			h.broadcast.append({"c":c,"anchor":anchors[j],"age":-.24*j,"seen":{},"face":face,"vfx":0.,"scale":.68 if j==1 else 1.})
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
		var duration:=1.1 if turn else .75
		var phase:=clampf(float(w.age)/duration,0.,1.)
		var r:=16.+phase*(141.+8.*rank(p,14))
		var a:=float(w.face)-1.2+phase*2.4
		var end:=c+Vector2.from_angle(a)*(262.+12.*rank(p,14))
		w.vfx-=dt
		if w.vfx<=0.:
			w.vfx=.085
			fx(sim,6,"scan" if turn else "radio",c,end if turn else Vector2(r,0),.13)
		for mid in sim.mobs.keys():
			if w.seen.has(mid):continue
			var pos:Vector2=sim.mobs[mid].p
			var hit:=false
			if turn:
				hit=Geometry2D.get_closest_point_to_segment(pos,c,end).distance_squared_to(pos)<pow(17.+2.5*rank(p,15),2.)
			else:hit=absf(c.distance_to(pos)-r)<19.+2.5*rank(p,15)
			if not hit:continue
			w.seen[mid]=true
			if form(p,2):sim.mobs[mid].nw_record={"until":sim.t+2.7,"power":strength(sim,p)*.82}
			sim.damage(mid,strength(sim,p)*.86*float(w.scale),Vector2.ZERO)
		if phase>=1.:waves.remove_at(i)
