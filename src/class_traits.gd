extends RefCounted
# Host-only original class traits. Each pair belongs to exactly one heroine.
# Transient anchors are bounded (one per owner), damage is explicit, and no
# trait recursively emits another primary hit or rerolls the player's build.
const U=preload("res://src/upgrades.gd")
const P=preload("res://src/hero_power.gd")
static func rank(p:Dictionary,card:int)->int:
	return U.rnk(p.ranks,card) if U.allowed_for(card,int(p.role)) else 0
static func power(sim,p:Dictionary)->float:return U.primary_power(int(sim.lv),p.ranks)
static func state(p:Dictionary)->Dictionary:
	if not p.has("class_state"):p.class_state={"cd":0.,"guard_cd":0.,"travel":0.}
	return p.class_state
static func mark_event(p:Dictionary)->void:
	p.class_casts=int(p.get("class_casts",0))+1
static func line(sim,p:Dictionary,a:Vector2,b:Vector2,width:float,amount:float,kind:String,root:float=0.)->void:
	P.fx(sim,int(p.role),kind,a,b,.30)
	for mid in sim.mobs.keys():
		if not sim.mobs.has(mid):continue
		var m:Dictionary=sim.mobs[mid]
		var near:=a if a.distance_squared_to(b)<.01 else Geometry2D.get_closest_point_to_segment(m.p,a,b)
		if Vector2(m.p).distance_squared_to(near)>width*width:continue
		if root>0. and int(m.k)!=3:m.nw_root_t=maxf(float(m.get("nw_root_t",0.)),float(sim.t)+root);m.vel=Vector2.ZERO
		sim.damage(mid,amount,P.dir_of(a,b)*12.)
static func ward_pop(sim,p:Dictionary,pos:Vector2)->void:
	var a:=rank(p,27)
	if a<=0:return
	var h:=state(p)
	h.bastion={"p":pos,"left":2.2+.22*a,"pulse":0.,"heal":0.}
	P.fx(sim,0,"bastion",pos,Vector2(U.radius(p,72.+8.*a),0),minf(2.4,2.2+.22*a))
	mark_event(p)
static func lure_pos(p:Dictionary)->Variant:
	if int(p.role)!=5 or rank(p,37)<=0:return null
	var h:=state(p)
	if h.has("decoy"):return Vector2(h.decoy.p)
	return null
static func intercept(sim,p:Dictionary)->bool:
	var b:=rank(p,38)
	if b<=0 or p.down>0:return false
	var h:=state(p)
	if not h.has("decoy") or float(h.guard_cd)>0.:return false
	var at:=Vector2(h.decoy.p)
	if Vector2(p.p).distance_squared_to(at)>pow(130.+20.*b,2):return false
	var old:=Vector2(p.p)
	h.erase("decoy");h.guard_cd=10.-1.5*b
	p.p=at;p.inv=.70;p.blink_id+=1
	P.fx(sim,5,"fox",old,at,.40);sim.drop_fx(at,3,.42)
	mark_event(p)
	return true
static func hit(sim,p:Dictionary,at:Vector2)->void:
	if p.down>0:return
	var h:=state(p)
	match int(p.role):
		1:
			var a:=rank(p,29)
			if a>0 and float(h.cd)<=0.:
				h.cd=3.7-.28*a;h.imprint={"p":at,"left":.65}
				P.fx(sim,1,"mirror",at,Vector2(13,0),.67);mark_event(p)
		2:
			var a:=rank(p,31)
			if a>0 and float(h.cd)<=0.:
				h.cd=4.2-.25*a;h.anchor={"p":at,"left":1.7+.24*a,"tick":0.,"phase":0.}
				P.fx(sim,2,"anchor_well",at,Vector2(U.radius(p,78.+9.*a),0),.32);mark_event(p)
		6:
			var a:=rank(p,39)
			if a<=0:return
			if h.has("note"):
				var first:=Vector2(h.note.p)
				if first.distance_squared_to(at)<35.*35. or first.distance_squared_to(at)>420.*420.:return
				h.erase("note");h.cd=3.7-.25*a
				line(sim,p,first,at,13.+2.*a,power(sim,p)*(.48+.13*a),"line")
				var b:=rank(p,40)
				if b>0:
					var peer:=P.partner(sim,p,int(sim.players.find_key(p)))
					if peer.is_empty():p.hp=minf(p.maxhp,p.hp+(.7+.4*b)*.5);sim.drop_fx(p.p,3,.35)
					elif Vector2(p.p).distance_squared_to(peer.p)<240.*240.:
						peer.hp=minf(peer.maxhp,peer.hp+.7+.4*b);sim.drop_fx(peer.p,3,.35)
				mark_event(p)
			elif float(h.cd)<=0.:
				h.note={"p":at,"left":3.};P.fx(sim,6,"spark",at,Vector2(15,0),.65)
		7:
			var a:=rank(p,41)
			if a>0 and float(h.cd)<=0. and Vector2(p.p).distance_squared_to(at)>=215.*215.:
				h.cd=4.6-.28*a;h.star={"p":Vector2(p.p),"end":at,"left":.75}
				P.fx(sim,7,"scan",p.p,at,.75);mark_event(p)
static func kill(sim,p:Dictionary,at:Vector2)->void:
	var a:=rank(p,35)
	if a<=0 or p.down>0:return
	var h:=state(p)
	if float(h.cd)>0.:return
	h.cd=2.8;h.seed={"p":at,"left":.65}
	P.fx(sim,4,"seed",at,Vector2(18,0),.65);mark_event(p)
static func tick(sim,p:Dictionary,id:int,dt:float,movement:Vector2)->void:
	var h:=state(p);h.cd=maxf(0.,float(h.cd)-dt);h.guard_cd=maxf(0.,float(h.guard_cd)-dt)
	match int(p.role):
		0:
			if not h.has("bastion"):return
			var a:=rank(p,27);var b:=rank(p,28);var q:Dictionary=h.bastion;var at:=Vector2(q.p);var radius:=U.radius(p,72.+8.*a)
			q.left-=dt;q.pulse-=dt;q.heal-=dt
			if q.left<=0.:h.erase("bastion");return
			if q.pulse<=0.:
				q.pulse=.40;P.fx(sim,0,"bastion",at,Vector2(radius,float(q.left)),.45)
				for mid in sim.mobs.keys():
					var d:=Vector2(sim.mobs[mid].p)-at
					if d.length_squared()<radius*radius:sim.damage(mid,power(sim,p)*(.10+.035*a),d.normalized()*55.)
			if b>0 and q.heal<=0.:
				q.heal=.80
				for ally in sim.players.values():
					if ally.down<=0 and Vector2(ally.p).distance_squared_to(at)<radius*radius:
						var old:=float(ally.hp);ally.hp=minf(ally.maxhp,ally.hp+.4+.26*b)
						if ally.hp>old:sim.drop_fx(ally.p,3,.35)
		1:
			if not h.has("imprint"):return
			h.imprint.left-=dt
			if h.imprint.left<=0.:
				var a:=rank(p,29);var b:=rank(p,30);var at:=Vector2(h.imprint.p);h.erase("imprint")
				line(sim,p,at,p.p,18.+2.*a,power(sim,p)*(.48+.12*a),"frost",.28+.14*b if b>0 else 0.)
		2:
			if not h.has("anchor"):return
			var a:=rank(p,31);var b:=rank(p,32);var q:Dictionary=h.anchor;var at:=Vector2(q.p);var radius:=78.+9.*a
			q.left-=dt;q.tick-=dt;q.phase+=dt
			if q.left<=0.:
				h.erase("anchor")
				if b>0:
					for g in sim.gems.values():
						if Vector2(g.p).distance_squared_to(at)<pow(U.radius(p,135.+20.*b),2):g.rush=true
					P.disk(sim,2,at,U.radius(p,radius),power(sim,p)*(.35+.14*b),75.)
				return
			if q.tick<=0.:
				q.tick=.15;P.fx(sim,2,"anchor_well",at,Vector2(U.radius(p,radius),float(q.phase)),.25)
				for mid in sim.mobs.keys():
					var d:=at-Vector2(sim.mobs[mid].p)
					if d.length_squared()<pow(U.radius(p,radius),2.):sim.damage(mid,0.,d.normalized()*60.)
		3:
			var a:=rank(p,33);var b:=rank(p,34)
			if a<=0:return
			if movement.length_squared()>.01:
				if not h.has("trail_start"):h.trail_start=Vector2(p.p)-movement
				h.travel+=movement.length()
				if h.travel>=210.:
					h.travel-=210.;h.wake={"a":Vector2(h.trail_start),"b":Vector2(p.p),"left":1.,"seen":{},"fx":0.};h.trail_start=Vector2(p.p);mark_event(p)
			if not h.has("wake"):return
			var q:Dictionary=h.wake;q.left-=dt;q.fx-=dt
			if q.left<=0.:h.erase("wake");return
			if q.fx<=0.:q.fx=.15;P.fx(sim,3,"trapline",q.a,q.b,.24)
			for mid in sim.mobs.keys():
				if q.seen.has(mid):continue
				var m:Dictionary=sim.mobs[mid];var near:=Vector2(q.a) if Vector2(q.a).distance_squared_to(q.b)<.01 else Geometry2D.get_closest_point_to_segment(m.p,q.a,q.b)
				if Vector2(m.p).distance_squared_to(near)>pow(18.+3.*a,2):continue
				q.seen[mid]=true
				if b>0 and int(m.k)!=3:m.nw_root_t=maxf(float(m.get("nw_root_t",0.)),float(sim.t)+.26+.12*b);m.vel=Vector2.ZERO
				sim.damage(mid,power(sim,p)*(.46+.12*a),Vector2.ZERO)
		4:
			if not h.has("seed"):return
			h.seed.left-=dt
			if h.seed.left<=0.:
				var a:=rank(p,35);var b:=rank(p,36);var at:=Vector2(h.seed.p);h.erase("seed")
				var mid:=P.nearest_id(sim,at,U.radius(p,140.+15.*a))
				if mid>=0:
					var end:=Vector2(sim.mobs[mid].p);line(sim,p,at,end,14.,power(sim,p)*(.62+.16*a),"vine")
					if b>0:
						var second:=P.nearest_id(sim,end,U.radius(p,115.+12.*b),[mid])
						if second>=0:line(sim,p,end,sim.mobs[second].p,12.,power(sim,p)*(.30+.09*b),"vine",.36+.14*b)
		5:
			var a:=rank(p,37)
			if a<=0:return
			if movement.length_squared()>.01:
				if not h.has("decoy_start"):h.decoy_start=Vector2(p.p)-movement
				h.travel+=movement.length()
				if h.travel>=240. and not h.has("decoy"):
					h.travel=fmod(float(h.travel),240.);h.decoy={"p":Vector2(p.p)-movement,"left":1.45+.16*a,"fx":0.};mark_event(p)
			if not h.has("decoy"):return
			var q:Dictionary=h.decoy;q.left-=dt;q.fx-=dt
			if q.left<=0.:
				var at:=Vector2(q.p);h.erase("decoy");var mid:=P.nearest_id(sim,at,U.radius(p,220.))
				if mid>=0:line(sim,p,at,sim.mobs[mid].p,15.,power(sim,p)*(.50+.13*a),"fox")
			elif q.fx<=0.:q.fx=.25;P.fx(sim,5,"lure",q.p,Vector2(15,0),.32)
		6:
			if h.has("note"):
				h.note.left-=dt
				if h.note.left<=0.:h.erase("note");h.cd=.5
		7:
			if not h.has("star"):return
			h.star.left-=dt
			if h.star.left<=0.:
				var a:=rank(p,41);var b:=rank(p,42);var from:=Vector2(h.star.p);var end:=Vector2(h.star.end);h.erase("star")
				line(sim,p,from,end,11.+2.*a,power(sim,p)*(.65+.15*a),"line")
				if b>0:
					var side:=P.dir_of(from,end).orthogonal()*(45.+12.*b)
					line(sim,p,end-side,end+side,12.,power(sim,p)*(.34+.13*b),"line")
