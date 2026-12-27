extends RefCounted

# Original Nightweave vector effects, one shape language per class. These
# routines receive render-state only; no damage, collision, clocks or RNG.
const PIGMENT := [Color("#80edea"),Color("#c1ddff"),Color("#ffb260"),Color("#86e2bd"),Color("#edacc5"),Color("#fbc18d"),Color("#b9bdff"),Color("#61ffcb")]

static func diamond(n:CanvasItem,c:Vector2,s:float,col:Color)->void:
	var v:=PackedVector2Array([c+Vector2(0,-s),c+Vector2(s*.64,0),c+Vector2(0,s),c+Vector2(-s*.64,0),c+Vector2(0,-s)])
	n.draw_polyline(v,col,1.8,true)

static func axis(a:Vector2,b:Vector2)->Vector2:
	var v:=b-a
	return v.normalized() if v.length_squared()>.001 else Vector2.RIGHT

static func cut_star(n:CanvasItem,c:Vector2,s:float,col:Color)->void:
	n.draw_line(c-Vector2(s,0),c+Vector2(s,0),col,1.4,true)
	n.draw_line(c-Vector2(0,s),c+Vector2(0,s),col,1.4,true)

# A narrow chord is not a full circular laser. Every class uses the existing
# transmitted reach/position, but the art clearly identifies its source.
static func draw_line_effect(n:CanvasItem,r:int,k:String,a:Vector2,b:Vector2,f:float,col:Color)->void:
	var d:=axis(a,b)
	var p:=d.orthogonal()
	var dim:=Color(col,col.a*.24)
	if r==7 and k=="scan":
		# Delayed star imprint from actual origin to mark. During the charge
		# there is no white damage ray: short separated luminous segments
		# and a small cross at the real target make the pending hit legible.
		for j in range(5):
			n.draw_line(a.lerp(b,j/5.),a.lerp(b,(j+.62)/5.),Color(col,col.a*.50),1.35,true)
		cut_star(n,b,5.5,col)
		return
	if r==7 and k=="line":
		# Vega is the only long continuous white star-ray. No duplicate
		# generic line underneath, no permanent circles or trail diamonds.
		a-=Vector2(0,20)
		b-=Vector2(0,13)
		n.draw_line(a,b,dim,maxf(2.0,12.*f),true)
		n.draw_line(a,b,Color(.88,1.,1.,col.a),maxf(1.15,2.7*f),true)
		cut_star(n,a.lerp(b,.12),5.*f+2.,col)
		cut_star(n,a.lerp(b,.87),4.*f+2.,col)
		return
	if k=="frost" or r==1:
		var amp:=minf(8.,a.distance_to(b)*.045)
		var points:=PackedVector2Array([a,a.lerp(b,.21)+p*amp,a.lerp(b,.40)-p*amp*.72,a.lerp(b,.62)+p*amp*.55,a.lerp(b,.82)-p*amp*.42,b])
		n.draw_polyline(points,dim,5.,true)
		n.draw_polyline(points,col,2.,true)
		var c:=a.lerp(b,.62)+p*amp*.55
		n.draw_line(c-p*4.,c+p*4.,Color(col,col.a*.78),1.25,true)
		return
	if k=="vine" or r==4:
		var nodes:=PackedVector2Array([a,a.lerp(b,.25)+p*4.,a.lerp(b,.5)-p*4.,a.lerp(b,.75)+p*3.,b])
		n.draw_polyline(nodes,dim,4.2,true)
		n.draw_polyline(nodes,col,1.8,true)
		for j in range(1,4):
			var z:=nodes[j]
			n.draw_line(z-d*5.+p*5.,z,col,1.25,true)
			n.draw_line(z-d*5.-p*5.,z,col,1.25,true)
		return
	if r==3:
		# Flowing tide has two short lateral ripples and a directional spine.
		var pts:=PackedVector2Array([a,a.lerp(b,.24)+p*4.,a.lerp(b,.53),a.lerp(b,.77)-p*4.,b])
		var wake:=PackedVector2Array([a+d*4.,a.lerp(b,.27)-p*5.,a.lerp(b,.56),a.lerp(b,.79)+p*5.,b-d*4.])
		n.draw_polyline(pts,dim,6.,true)
		n.draw_polyline(pts,col,1.8,true)
		n.draw_polyline(wake,Color(col,col.a*.48),1.25,true)
		return
	if k=="fox" or k=="trapline" or r==5:
		if k=="fox":
			var fox:=a.lerp(b,1.-f)
			n.draw_line(a,fox,dim,2.,true)
			mask(n,fox,8.5,d.angle(),col,dim)
		else:
			n.draw_line(a,b,dim,4.,true)
			for j in range(1,5):
				var z:=a.lerp(b,j/5.)
				n.draw_polyline(PackedVector2Array([z-p*4.-d*3.,z+d*4.,z+p*4.-d*3.]),col,1.4,true)
		return
	if r==6:
		# Sound is a jagged waveform, never a laser of the Vega family.
		var pts:=PackedVector2Array([a])
		for j in range(1,9):
			var amplitude:=sin(float(j)*1.57)*minf(6.,a.distance_to(b)*.035)
			pts.append(a.lerp(b,j/9.)+amplitude*p)
		pts.append(b)
		n.draw_polyline(pts,dim,4.,true)
		n.draw_polyline(pts,col,1.7,true)
		return
	if r==0:
		# Broad bounded shield slash, with two clearly square-ended rails.
		n.draw_line(a,b,dim,6.,true)
		n.draw_line(a+p*2.,b+p*2.,col,1.4,true)
		n.draw_line(a-p*2.,b-p*2.,col,1.4,true)
		n.draw_line(b-p*4.,b+p*4.,col,1.4,true)
		return
	# Mara's rare tether between actual gravity cores.
	n.draw_line(a,b,dim,4.,true)
	n.draw_line(a,b,col,1.5,true)
	n.draw_arc(a,4.,0.,TAU,10,col,1.2,true)
	n.draw_arc(b,4.,0.,TAU,10,col,1.2,true)

static func shield_segment(n:CanvasItem,c:Vector2,radius:float,angle:float,col:Color)->void:
	var pts:=PackedVector2Array()
	for a in [-.69,-.47,.0,.47,.69]:
		pts.append(c+Vector2.from_angle(angle+float(a))*radius)
	n.draw_polyline(pts,Color(col,col.a*.25),6.,true)
	n.draw_polyline(pts,col,2.2,true)
	var lo:=Vector2.from_angle(angle-.69)
	var hi:=Vector2.from_angle(angle+.69)
	n.draw_line(c+lo*radius,c+lo*(radius-4.),col,1.6,true)
	n.draw_line(c+hi*radius,c+hi*(radius-4.),col,1.6,true)

static func burst_effect(n:CanvasItem,r:int,a:Vector2,radius:float,t:float,col:Color)->void:
	# The real circular impact radius remains the maximum outline; only the
	# decorative fronts change. Gravity implies inward, tide rolling, etc.
	var rad:=maxf(2.,radius)
	var front:=rad*(.45+.55*t)
	var dim:=Color(col,col.a*.26)
	var edge:=Color(col,col.a*.19)
	match r:
		0:
			n.draw_arc(a,rad,0.,TAU,40,edge,1.,true)
			for j in range(4):shield_segment(n,a,front,j*PI*.5,col)
		1:
			n.draw_arc(a,rad,0.,TAU,40,edge,1.,true)
			for j in range(6):
				var v:=Vector2.from_angle(j*TAU/6.)
				var tip:=a+v*front
				var side:=v.orthogonal()
				n.draw_polyline(PackedVector2Array([tip-v*7.+side*5.,tip,tip-v*7.-side*5.]),col,1.7,true)
		2:
			n.draw_arc(a,rad,0.,TAU,40,edge,1.,true)
			var rr:=rad*(.89-.56*t)
			for j in range(3):
				var ang:=j*TAU/3.+t*1.1
				n.draw_arc(a,rr,ang,ang+1.23,18,col,2.1,true)
				var v:=Vector2.from_angle(ang+1.23)
				n.draw_line(a+v*rr,a+v.rotated(.16)*maxf(3.,rr-8.),dim,2.,true)
			n.draw_circle(a,2.2,col)
		3:
			n.draw_arc(a,rad,0.,TAU,40,edge,1.,true)
			for j in range(3):
				var ang:=j*TAU/3.+t*.85
				n.draw_arc(a,front,ang,ang+1.35,20,col,2.5,true)
				n.draw_arc(a,maxf(3.,front-8.),ang+.32,ang+1.18,13,dim,1.8,true)
		4:
			# Thin root branches occupy only the reported disk; no generic
			# spinning blades or bright fully filled ground markers.
			n.draw_arc(a,rad,0.,TAU,40,edge,1.,true)
			for j in range(6):
				var v:=Vector2.from_angle(j*TAU/6.)
				var p:=v.orthogonal()
				var tip:=a+v*front
				var mid:=a+v*(front*.69)
				n.draw_polyline(PackedVector2Array([a+v*(front*.43)+p*2.,mid-p*3.,tip]),col,1.35,true)
				n.draw_line(mid-p*3.,mid+p*5.-v*4.,dim,1.5,true)
		5:
			# Decoy collapses in four angular folds of its stage curtain.
			n.draw_arc(a,rad,0.,TAU,40,edge,1.,true)
			for j in range(4):
				var v:=Vector2.from_angle(j*PI*.5+PI*.25)
				var p:=v.orthogonal()
				var tip:=a+v*front
				n.draw_polyline(PackedVector2Array([tip-v*12.+p*7.,tip,tip-v*12.-p*7.]),col,2.,true)
		6:
			n.draw_arc(a,front,0.,TAU,48,col,2.0,true)
			n.draw_arc(a,maxf(2.,front-7.),0.,TAU,48,dim,1.2,true)
			for j in range(8):
				var v:=Vector2.from_angle(j*TAU/8.)
				n.draw_line(a+v*(front-6.),a+v*front,col,1.2,true)
		7:
			# Star detonation is a small centre flash and eight straight
			# light spokes, bounded by the transmitted disk.
			n.draw_arc(a,rad,0.,TAU,40,edge,1.,true)
			for j in range(8):
				var v:=Vector2.from_angle(j*TAU/8.)
				n.draw_line(a+v*(front*.55),a+v*front,col,1.4,true)
			cut_star(n,a,5.5,col)

static func cone_effect(n:CanvasItem,r:int,a:Vector2,rad:float,angle:float,col:Color)->void:
	# This is the exact authoritative 1.3 radian cone, not wider decorative
	# knockback. No opaque fill, leaving enemy tells readable underneath.
	var pts:=PackedVector2Array([a])
	for j in 17:pts.append(a+Vector2.from_angle(angle-.65+j*1.3/16.)*rad)
	n.draw_colored_polygon(pts,Color(col,col.a*.095))
	if r==0:
		n.draw_arc(a,rad,angle-.65,angle+.65,24,col,2.5,true)
		n.draw_arc(a,rad*.66,angle-.58,angle+.58,17,Color(col,col.a*.35),2.1,true)
		for q in [-.65,.65]:
			var v:=Vector2.from_angle(angle+float(q))
			n.draw_line(a+v*(rad*.78),a+v*rad,col,1.7,true)
	elif r==5:
		for j in range(3):
			var v:=Vector2.from_angle(angle-.33+j*.33)
			var side:=v.orthogonal()
			var end:=a+v*(rad*.91)
			n.draw_polyline(PackedVector2Array([end-v*18.+side*9.,end,end-v*18.-side*9.]),col,2.,true)
		n.draw_arc(a,rad,angle-.65,angle+.65,24,Color(col,col.a*.48),1.25,true)
	else:
		n.draw_arc(a,rad,angle-.65,angle+.65,26,col,2.6,true)
		n.draw_arc(a,rad*.83,angle-.59,angle+.59,22,Color(col,col.a*.57),1.6,true)
		n.draw_arc(a,rad*.62,angle-.37,angle+.37,15,Color(col,col.a*.25),2.1,true)

static func thorn_tag(n:CanvasItem,c:Vector2,s:float,col:Color)->void:
	for j in range(4):
		var v:=Vector2.from_angle(j*PI*.5+PI*.25)
		var side:=v.orthogonal()
		n.draw_polyline(PackedVector2Array([c+v*s+side*4.,c+v*(s-5.),c+v*s-side*4.]),col,1.5,true)

static func mask(n:CanvasItem,c:Vector2,s:float,angle:float,col:Color,dim:Color)->void:
	# Recognizable standing two-eared theatrical mask; not an enemy, orb,
	# loot diamond, or simulated hitbox.
	var points:=PackedVector2Array([Vector2(-.82,.05),Vector2(-.78,-1.02),Vector2(-.25,-.60),Vector2(.25,-.60),Vector2(.78,-1.02),Vector2(.82,.05),Vector2(.45,.46),Vector2(.0,.69),Vector2(-.45,.46),Vector2(-.82,.05)])
	for i in points.size():points[i]=c+(points[i]*s).rotated(angle)
	n.draw_colored_polygon(points.slice(0,points.size()-1),dim)
	n.draw_polyline(points,col,1.6,true)
	var le:=c+Vector2(-.48*s,-.14*s).rotated(angle)
	var re:=c+Vector2(.48*s,-.14*s).rotated(angle)
	n.draw_line(le,le+Vector2(.25*s,.10*s).rotated(angle),col,1.5,true)
	n.draw_line(re,re+Vector2(-.25*s,.10*s).rotated(angle),col,1.5,true)

static func decoy_smooth(n:CanvasItem,c:Vector2,left:float)->void:
	var col:=Color(PIGMENT[5],.42+.42*clampf(left/.32,0.,1.))
	mask(n,c,17.,0.,col,Color(col,.16*col.a))
	# Short base stand, not an amber target ring.
	n.draw_line(c+Vector2(-10,14),c+Vector2(10,14),Color(col,col.a*.45),1.5,true)

static func draw(n:CanvasItem,effects:Array,cam:Vector2,center:Vector2,_time:float,sample_lag:float=0.,persistent:bool=false)->void:
	for item in effects:
		var k:=String(item.kind)
		var r:=clampi(int(item.k),0,7)
		# Continuous signature copies are already rendered from attached
		# authoritative states. New fixed bastion/anchor_well use explicit
		# wire keys, and Vega's non-Luma scan has no attached duplicate.
		if persistent and k in ["radio","scan","ward","crest","well"] and not (k=="scan" and r==7):continue
		var a:Vector2=Vector2(item.a)-cam+center
		var b:Vector2=Vector2(item.b)-cam+center
		var v:Vector2=item.b
		var f:=clampf((float(item.life)+sample_lag)/maxf(float(item.max),.001),0.,1.)
		if f<=.01:continue
		var t:=1.-f
		var col:=Color(PIGMENT[r],clampf(f*2.,.08,.90))
		var dim:=Color(col,col.a*.24)
		match k:
			"cone":cone_effect(n,r,a,v.x,v.y,col)
			"frost","vine","line","return","fox","trapline","scan":draw_line_effect(n,r,k,a,b,f,col)
			"burst":burst_effect(n,r,a,v.x,t,col)
			"trap":
				var rad:=maxf(2.,v.x)
				# Actual root zone; gentle thorns instead of an angry danger ring.
				n.draw_arc(a,rad,0.,TAU,42,dim,1.,true)
				for j in range(6):
					var d:=Vector2.from_angle(j*TAU/6.)
					n.draw_line(a+d*(rad-7.),a+d*rad,col,1.4,true)
			"radio":
				n.draw_arc(a,maxf(2.,v.x),0.,TAU,48,col,2.,true)
				n.draw_arc(a,maxf(2.,v.x-6.),0.,TAU,48,dim,1.2,true)
			"well":well_shape(n,a,v.y,v.x,col)
			"bastion":
				var rad:=maxf(2.,v.x)
				n.draw_arc(a,rad,0.,TAU,48,Color(col,col.a*.22),1.1,true)
				for j in range(4):shield_segment(n,a,rad,j*PI*.5+PI*.25,col)
				# Fixed floor emblem differentiates a deployed bastion from
				# a personal ward and from a timed pulse explosion.
				var s:=minf(13.,rad*.27)
				n.draw_polyline(PackedVector2Array([a+Vector2(-s,0),a+Vector2(0,-s*.72),a+Vector2(s,0),a+Vector2(0,s*.72),a+Vector2(-s,0)]),dim,1.3,true)
			"anchor_well":
				well_shape(n,a,v.y,v.x,col)
				var rr:=maxf(8.,v.x*.46)
				for j in range(3):
					var d:=Vector2.from_angle(v.y+j*TAU/3.)
					n.draw_line(a+d*(rr+5.),a+d*(rr-6.),Color(col,col.a*.40),1.3,true)
			"sat":
				n.draw_circle(a,5.,dim)
				n.draw_arc(a,7.,t*TAU,t*TAU+TAU*.76,13,col,1.7,true)
				n.draw_circle(a,2.,col)
			"spark":
				if r==6:
					n.draw_polyline(PackedVector2Array([a+Vector2(-7,1),a+Vector2(-4,1),a+Vector2(-2,-6),a+Vector2(1,6),a+Vector2(4,0),a+Vector2(7,0)]),col,1.6,true)
				else:cut_star(n,a,5.+3.*t,col)
			"seed":
				var h:=6.+3.*t
				n.draw_polyline(PackedVector2Array([a+Vector2(0,-h),a+Vector2(h*.6,0),a+Vector2(0,h),a+Vector2(-h*.6,0),a+Vector2(0,-h)]),col,1.5,true)
				n.draw_line(a,a+Vector2(0,h+4.),dim,1.8,true)
				thorn_tag(n,a,12.,dim)
				# A seed's transmitted search/trigger range is only a quiet
				# boundary cue, not another damaging full-screen ring.
				if v.x>25.:
					for j in range(3):
						var ang:=j*TAU/3.
						n.draw_arc(a,v.x,ang,ang+.21,6,Color(col,col.a*.18),1.05,true)
			"sigil":thorn_tag(n,a,12.+2.*t,col)
			"mirror":
				var s:=10.+2.*t
				n.draw_polyline(PackedVector2Array([a+Vector2(-s,-s),a+Vector2(s,-s),a+Vector2(s,s),a+Vector2(-s,s),a+Vector2(-s,-s)]),col,1.2,true)
				n.draw_line(a+Vector2(-s,s),a+Vector2(s,-s),dim,2.,true)
			"crest":crest_shape(n,a,v,17.,col)
			"ward":shield_segment(n,a,v.x,0.,col);shield_segment(n,a,v.x,PI,col)
			"lure":mask(n,a,15.,0.,col,dim)

# Continuous display-time effects. Position is an interpolated world anchor.
static func radio_smooth(n:CanvasItem,c:Vector2,phase:float,face:float,scan:bool,reach:float=262.,radius_gain:float=141.,width:float=0.)->void:
	var t:=clampf(phase,0.,1.)
	var alpha:=smoothstep(0.,.07,t)*(1.-smoothstep(.72,1.,t))
	if alpha<=0.:return
	var col:=Color(PIGMENT[6],alpha*.85)
	if scan:
		var angle:=face-1.2+t*2.4
		var d:=Vector2.from_angle(angle)
		n.draw_colored_polygon(PackedVector2Array([c,c+d.rotated(-.15)*reach,c+d*reach]),Color(col,alpha*.10))
		n.draw_line(c,c+d*reach,Color(col,alpha*.20),7.,true)
		n.draw_line(c,c+d*reach,col,2.,true)
		n.draw_arc(c,reach,angle-.16,angle,12,Color(col,alpha*.40),1.2,true)
		# Three short range ticks on the true ray, an oscillator/radar cue.
		for j in range(1,4):
			var p:=c+d*reach*j*.25
			n.draw_line(p-d.orthogonal()*3.,p+d.orthogonal()*3.,col,1.0,true)
	else:
		var radius:=16.+t*radius_gain
		n.draw_arc(c,radius,0.,TAU,64,Color(col,alpha*.14),8.+width*.45,true)
		n.draw_arc(c,radius,0.,TAU,64,col,2.1,true)
		if radius>25.:
			n.draw_arc(c,radius-7.,0.,TAU,56,Color(col,alpha*.34),1.4,true)
		for j in range(8):
			var a:=Vector2.from_angle(j*TAU/8.+t*.9)
			n.draw_line(c+a*(radius-4.),c+a*(radius+2.),Color(col,alpha*.62),1.25,true)

static func ward_smooth(n:CanvasItem,c:Vector2,radius:float,time:float)->void:
	var col:=Color(PIGMENT[0],.70+.10*sin(time*3.4))
	shield_segment(n,c,radius,0.,col)
	shield_segment(n,c,radius,PI,col)
	# Top/bottom compact emblems, distinct from an attacking full circle.
	cut_star(n,c+Vector2(0,-radius),3.1,col)

static func crest_shape(n:CanvasItem,c:Vector2,dir:Vector2,radius:float,col:Color)->void:
	var d:=dir.normalized() if dir.length_squared()>.001 else Vector2.RIGHT
	var a:=d.angle()
	n.draw_arc(c,radius,a-.95,a+.95,24,Color(col,col.a*.24),7.,true)
	n.draw_arc(c,radius,a-.95,a+.95,24,col,2.8,true)
	n.draw_arc(c-d*7.,maxf(3.,radius-4.),a-.90,a+.90,20,Color(col,col.a*.52),1.9,true)
	var p:=d.orthogonal()
	n.draw_line(c+d*radius*.55-p*radius*.65,c+d*radius*.38-p*radius*.72,Color(col,col.a*.55),1.25,true)
	n.draw_line(c+d*radius*.55+p*radius*.65,c+d*radius*.38+p*radius*.72,Color(col,col.a*.55),1.25,true)

static func crest_smooth(n:CanvasItem,c:Vector2,dir:Vector2,width:float=0.)->void:
	crest_shape(n,c,dir,24.+width,Color(PIGMENT[3],.90))

static func well_shape(n:CanvasItem,c:Vector2,angle:float,radius:float,col:Color)->void:
	n.draw_circle(c,8.,Color(.06,.035,.06,.65*col.a))
	for j in range(3):
		var a:=angle+j*TAU/3.
		n.draw_arc(c,22.,a,a+1.12,15,col,2.,true)
		n.draw_arc(c,12.,a+.42,a+1.48,10,Color(col,col.a*.45),1.8,true)
		# Short quiet influence marks at the actual radius, not a second beam.
		if radius>30.:
			n.draw_arc(c,radius,a,a+.18,6,Color(col,col.a*.20),1.1,true)
	n.draw_circle(c,2.2,col)

static func well_smooth(n:CanvasItem,c:Vector2,phase:float,left:float,radius:float=83.)->void:
	var fade:=clampf(left/.28,0.,1.)
	well_shape(n,c,phase*3.,radius,Color(PIGMENT[2],.70*fade))

static func orbit_blade(n:CanvasItem,c:Vector2,angle:float,role:int=-1)->void:
	var d:=Vector2.from_angle(angle+PI*.5)
	var side:=d.orthogonal()
	if role==0:
		var col:=PIGMENT[0]
		var plate:=PackedVector2Array([c+d*11.,c+side*5.+d*4.,c+side*5.-d*5.,c-d*10.,c-side*5.-d*5.,c-side*5.+d*4.,c+d*11.])
		n.draw_colored_polygon(plate.slice(0,plate.size()-1),Color("#284f62"))
		n.draw_polyline(plate,col,1.6,true)
		n.draw_line(c-d*5.,c+d*5.,Color(col,.62),1.25,true)
	elif role==2:
		var col:=PIGMENT[2]
		n.draw_circle(c,7.,Color("#503448"))
		n.draw_arc(c,8.5,angle,angle+PI*1.54,16,col,1.6,true)
		n.draw_arc(c,4.5,angle+PI,angle+TAU,10,Color(col,.6),1.2,true)
		n.draw_circle(c,2.3,col)
	else:
		# Legacy/read-only fallback; new active pool allows only Nema/Mara.
		var col:=Color("#c7b9ff")
		n.draw_colored_polygon(PackedVector2Array([c+d*12.,c-side*4.,c-d*8.,c+side*4.]),Color("#3c5798"))
		n.draw_polyline(PackedVector2Array([c+d*12.,c+side*4.,c-d*8.,c-side*4.,c+d*12.]),col,1.3,true)

static func mine(n:CanvasItem,c:Vector2,left:float,role:int=-1)->void:
	var alpha:=.55+.45*clampf(1.-left/.75,0.,1.)
	var col:=Color(PIGMENT[clampi(role,0,7)] if role>=0 else Color("#ffb981"),alpha)
	match role:
		3:
			n.draw_arc(c,11.,.2,PI*1.14,16,col,2.,true)
			n.draw_arc(c,7.,PI+.18,TAU-.35,12,Color(col,alpha*.5),1.3,true)
		4:
			thorn_tag(n,c,13.,col)
			diamond(n,c,6.,Color(col,alpha*.70))
		5:mask(n,c,9.5,0.,col,Color(col,alpha*.20))
		_:
			diamond(n,c,9.,col)
			n.draw_arc(c,13.,0.,TAU,8,Color(col,alpha*.3),2.,true)
			n.draw_circle(c,2.4,col)

static func projectile(n:CanvasItem,c:Vector2,direction:Vector2,kind:int,role:int)->void:
	var d:=direction.normalized() if direction.length_squared()>.001 else Vector2.RIGHT
	var p:=d.orthogonal()
	var col:Color=PIGMENT[clampi(role,0,7)]
	var dim:=Color(col,.30)
	var length:=16. if kind==3 else 10.
	match role:
		0:
			n.draw_line(c-d*length,c,dim,2.,true)
			n.draw_colored_polygon(PackedVector2Array([c+d*4.,c+p*3.,c-d*5.,c-p*3.]),col)
		1:
			var shape:=PackedVector2Array([c+d*6.,c+p*2.,c-d*length,c-p*2.,c+d*6.])
			n.draw_colored_polygon(shape.slice(0,4),dim)
			n.draw_polyline(shape,col,1.3,true)
		2:
			var radius:=6.6 if kind==2 else 4.8
			n.draw_circle(c,radius-1.2,Color("#4a3448"))
			n.draw_arc(c,radius,d.angle(),d.angle()+TAU*.73,13,col,1.8,true)
			n.draw_circle(c,2.1 if kind==2 else 1.5,col)
		3:
			n.draw_arc(c,5.8,d.angle()-.94,d.angle()+.94,12,col,2.0,true)
			n.draw_arc(c-d*5.,4.7,d.angle()-.86,d.angle()+.86,10,dim,1.5,true)
		4:
			n.draw_line(c-d*length,c+d*4.,col,1.8,true)
			n.draw_line(c-d*5.+p*4.,c,dim,1.4,true)
			n.draw_line(c-d*5.-p*4.,c,dim,1.4,true)
		5:
			n.draw_polyline(PackedVector2Array([c-d*6.+p*5.,c+d*2.+p*3.,c+d*6.,c+d*2.-p*3.,c-d*6.-p*5.]),col,1.7,true)
			n.draw_line(c-d*10.,c+d*4.,dim,1.25,true)
		6:
			n.draw_polyline(PackedVector2Array([c-d*9.,c-d*5.+p*3.,c-d*2.-p*3.,c+d*2.+p*3.,c+d*6.]),col,1.5,true)
		7:
			if kind==2:
				n.draw_circle(c,4.9,dim)
				cut_star(n,c,6.2,col)
			else:
				n.draw_line(c-d*length,c+d*5.,dim,4.,true)
				n.draw_line(c-d*maxf(6.,length*.65),c+d*5.,col,1.7,true)
				n.draw_line(c+d*2.-p*3.,c+d*2.+p*3.,Color(.90,1.,1.,1.),1.3,true)
