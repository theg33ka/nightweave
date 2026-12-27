extends Control
# Original icon set: silhouettes are semantically distinct, with an independent label
# beside each icon so the effect never depends on color recognition.
var kind:=0
var role:=0
var form_index:=-1
var signature_kit:=-1
var compact:=false
var tint:=Color("#a3e6da")
static var _icons:Dictionary={}
static func icon_path(card:int,hero:int,form:int=-1)->String:
	if form>=0:return "res://assets/upgrades/h%02d/form_%d.png"%[hero+1,form]
	if card in [14,15,26] or card in range(27,43):
		return "res://assets/upgrades/h%02d/card_%02d.png"%[hero+1,card]
	return "res://assets/upgrades/card_%02d.png"%card
static func icon_texture(card:int,hero:int,form:int=-1)->Texture2D:
	var path:=icon_path(card,hero,form)
	if not _icons.has(path) and ResourceLoader.exists(path):
		_icons[path]=load(path) as Texture2D
	return _icons.get(path) as Texture2D
func apply(card:int,hero:int,color:Color)->void:
	kind=card;role=hero;form_index=-1;signature_kit=-1;tint=color
	queue_redraw()
func apply_form(hero:int,form:int,color:Color)->void:
	kind=26;role=hero;form_index=form;signature_kit=-1;tint=color
	queue_redraw()
func apply_signature(hero:int,kit:int,color:Color)->void:
	kind=14;role=hero;form_index=-1;signature_kit=clampi(kit,0,2);tint=color
	queue_redraw()
func set_compact(value:bool)->void:
	compact=value;queue_redraw()
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
func path(c:Vector2,pts:Array,col:Color,width:float=2.7,close:bool=false)->void:
	var a:=PackedVector2Array()
	for v in pts:a.append(c+Vector2(v))
	if close and not a.is_empty():a.append(a[0])
	draw_polyline(a,col,width,true)
func ring(c:Vector2,r:float,col:Color,width:float=2.6)->void:
	draw_arc(c,r,0.,TAU,48,col,width,true)
func bolt(c:Vector2,col:Color)->void:
	path(c,[Vector2(-1,-23),Vector2(-13,2),Vector2(1,-1),Vector2(-4,23),Vector2(15,-7),Vector2(1,-3),Vector2(6,-23)],col,3.,true)
func spark(c:Vector2,col:Color,r:float=18.)->void:
	var pts:=PackedVector2Array()
	for i in 8:
		pts.append(c+Vector2.from_angle(-PI*.5+PI*.25*i)*(r if i%2==0 else r*.31))
	draw_colored_polygon(pts,Color(col,.24))
	pts.append(pts[0]);draw_polyline(pts,col,2.4,true)
func _draw()->void:
	var c:=size*.5
	var ink:=tint
	var pale:=Color(tint,.34)
	if size.x<1. or size.y<1.:return
	if not compact:
		draw_circle(c,34.,Color(tint,.08))
		ring(c,33.,Color(tint,.16),1.)
		draw_arc(c,30.,-PI*.8,-PI*.17,30,ink,1.4,true)
	# Draw original full-color artwork in both the card and the small owned-icon strip.
	# Preserve legacy glyphs for absent assets during development; never recolor class artwork.
	var side:=minf(minf(size.x,size.y),60.)
	var rect:=Rect2(c-Vector2.ONE*side*.5,Vector2.ONE*side)
	if signature_kit>=0:
		var path:="res://assets/heroes/h%02d/skills.png"%(role+1)
		if not _icons.has(path) and ResourceLoader.exists(path):_icons[path]=load(path) as Texture2D
		var sheet:=_icons.get(path) as Texture2D
		if sheet!=null:
			draw_texture_rect_region(sheet,rect,Rect2(signature_kit*48,0,48,48),Color.WHITE)
			return
	else:
		var icon:=icon_texture(kind,role,form_index)
		if icon!=null:
			draw_texture_rect(icon,rect,false,Color.WHITE)
			return
	# Two classes of personal upgrade share a heroine motif but have visibly different secondary symbols.
	if kind==26 or kind in [14,15]:
		match role:
			0:
				path(c,[Vector2(-18,-12),Vector2(0,-20),Vector2(18,-12),Vector2(14,8),Vector2(0,21),Vector2(-14,8)],ink,3.,true)
				path(c,[Vector2(-7,0),Vector2(-2,6),Vector2(8,-7)],ink,2.7)
			1:
				for i in 6:
					var v:=Vector2.from_angle(TAU*float(i)/6.)
					draw_line(c-v*21.,c+v*21.,ink,2.,true)
					draw_line(c+v*13.,c+v*20.+v.orthogonal()*6.,ink,2.,true)
			2:
				ring(c,8.,ink,3.)
				draw_arc(c,21.,.2,PI*1.72,44,ink,2.4,true)
				draw_circle(c+Vector2(17,-12),4.,ink)
				draw_arc(c,15.,PI*.6,PI*1.3,25,pale,2.,true)
			3:
				for y in [-9,7]:
					path(c,[Vector2(-20,y+4),Vector2(-11,y-3),Vector2(-4,y-6),Vector2(5,y+2),Vector2(13,y+4),Vector2(20,y-3)],ink,2.8)
			4:
				path(c,[Vector2(-17,-18),Vector2(8,-18),Vector2(17,-10),Vector2(17,19),Vector2(-17,19)],ink,2.7,true)
				path(c,[Vector2(-8,-7),Vector2(9,-7),Vector2(-8,1),Vector2(9,1),Vector2(-8,9),Vector2(6,9)],pale,2.)
			5:
				path(c,[Vector2(-20,-18),Vector2(-9,-12),Vector2(0,-6),Vector2(9,-12),Vector2(20,-18),Vector2(17,8),Vector2(0,21),Vector2(-17,8)],ink,2.8,true)
				draw_line(c+Vector2(-12,1),c+Vector2(-4,4),ink,3.,true)
				draw_line(c+Vector2(4,4),c+Vector2(12,1),ink,3.,true)
			6:
				for i in 7:
					var h:float=[6.,13.,20.,28.,20.,13.,6.][i]
					draw_line(c+Vector2(-18+i*6,-h*.5),c+Vector2(-18+i*6,h*.5),ink,3.,true)
			7:
				spark(c,ink,22.)
				draw_line(c+Vector2(-20,17),c+Vector2(20,-17),pale,2.6,true)
		var offset:=Vector2(22,20)
		if form_index>=0:
			# The original heroine's motif remains, but the new mechanic gets its
			# own accent silhouette (not merely three color variations).
			match form_index:
				0:
					spark(c+offset,ink,8.)
					draw_line(c+offset+Vector2(-6,8),c+offset+Vector2(-11,14),pale,2.,true)
				1:
					ring(c+offset-Vector2(4,4),5.,ink,2.)
					ring(c+offset+Vector2(6,5),5.,ink,2.)
					draw_line(c+offset-Vector2(1,1),c+offset+Vector2(3,2),ink,2.,true)
				2:
					path(c+offset,[Vector2(-9,-7),Vector2(8,-7),Vector2(8,7),Vector2(-9,7)],ink,2.4)
					path(c+offset,[Vector2(-4,1),Vector2(-9,7),Vector2(-4,13)],ink,2.3)
			# Shape badges are deliberately distinct even in grayscale.
			for n in form_index+1:draw_circle(c+Vector2(-14+n*9,33),1.8,ink)
		elif kind==26:
			spark(c+offset,ink,7.)
		elif kind==14:
			draw_line(c+offset-Vector2(8,0),c+offset+Vector2(8,0),ink,2.8,true)
		else:
			draw_line(c+offset-Vector2(7,0),c+offset+Vector2(7,0),ink,2.6,true)
			draw_line(c+offset-Vector2(0,7),c+offset+Vector2(0,7),ink,2.6,true)
		return
	match kind:
		43:
			for rr in [8.,16.,24.]:ring(c,rr,ink if rr==24. else pale)
			for j in 4:
				var d:=Vector2.from_angle(float(j)*TAU/4.)
				draw_line(c+d*13.,c+d*26.,ink,2.4,true)
		0:
			for y in [-9,9]:path(c,[Vector2(-21,y),Vector2(6,y),Vector2(16,y-7),Vector2(23,y),Vector2(16,y+7)],ink,2.8)
		1:
			for i in 3:
				var p:=c+Vector2.from_angle(-PI*.7+i*.7)*16.
				draw_circle(p,5.,ink)
				draw_line(c,p,pale,2.1,true)
		2:
			for r in [9.,18.,24.]:ring(c,r,ink if r==18. else pale)
		3:
			draw_line(c+Vector2(-22,19),c+Vector2(8,-10),ink,3.,true);spark(c+Vector2(12,-12),ink,15.)
		4:
			draw_line(c+Vector2(-24,17),c+Vector2(22,-17),ink,3.8,true)
			path(c,[Vector2(3,-18),Vector2(22,-17),Vector2(16,0)],ink,2.5)
		5:
			bolt(c,ink)
		6:
			for i in 2:
				path(c+Vector2(-9+i*16,0),[Vector2(-7,-17),Vector2(7,0),Vector2(-7,17)],ink,3.)
		7:
			path(c,[Vector2(0,21),Vector2(-19,4),Vector2(-19,-9),Vector2(-10,-17),Vector2(0,-11),Vector2(10,-17),Vector2(19,-9),Vector2(19,4)],ink,3.,true)
			draw_line(c+Vector2(-7,1),c+Vector2(7,1),ink,2.5,true);draw_line(c+Vector2(0,-6),c+Vector2(0,8),ink,2.5,true)
		8:
			path(c,[Vector2(-22,12),Vector2(-9,-10),Vector2(1,1),Vector2(11,-15),Vector2(23,-5)],ink,3.)
			for p in [Vector2(-22,12),Vector2(23,-5)]:draw_circle(c+p,4.,ink)
		9:
			ring(c,20.,ink);ring(c,8.,pale);spark(c,ink,6.)
		10:
			ring(c+Vector2(-4,-3),15.,ink)
			draw_line(c+Vector2(8,13),c+Vector2(25,13),ink,3.,true);draw_line(c+Vector2(16,5),c+Vector2(16,21),ink,3.,true)
		11:
			for i in 3:
				var a:=Vector2.from_angle(-PI*.75+i*PI*.75)
				draw_line(c+a*25.,c+a*9.,ink,3.,true);draw_circle(c+a*25.,3.5,ink)
			spark(c,ink,9.)
		12:
			spark(c,ink,23.);ring(c,11.,pale)
		13:
			ring(c,21.,ink);draw_line(c,c+Vector2(2,-13),ink,3.,true);draw_line(c,c+Vector2(10,4),ink,3.,true)
		16:
			for a in [-.65,0.,.65]:
				var v:=Vector2.from_angle(a);draw_line(c-v*13.,c+v*23.,ink,3.,true);draw_circle(c+v*23.,3.,ink)
		17:
			for i in 2:path(c+Vector2(-8+i*14,0),[Vector2(-8,-18),Vector2(5,0),Vector2(-8,18)],ink,3.)
			draw_arc(c,26.,PI*.8,PI*1.2,18,pale,2.,true)
		18:
			ring(c,13.,pale)
			for i in 3:
				var a:=Vector2.from_angle(TAU*i/3.)
				path(c+a*18.,[a.orthogonal()*-6.,a*9.,a.orthogonal()*6.,-a*4.],ink,2.5,true)
		19:
			spark(c,ink,24.);draw_circle(c,5.,ink)
		20:
			path(c,[Vector2(-20,-7),Vector2(-11,-17),Vector2(0,-9),Vector2(11,-17),Vector2(20,-7),Vector2(0,19)],ink,2.8,true)
			path(c,[Vector2(-10,1),Vector2(-4,8),Vector2(5,-3),Vector2(15,-2)],ink,2.3)
		21:
			spark(c,ink,12.)
			for i in 6:
				var a:=Vector2.from_angle(TAU*i/6.);draw_line(c+a*15.,c+a*24.,ink,2.5,true)
		22:
			for i in 3:
				var x:float=-20.+i*11.;path(c+Vector2(x,0),[Vector2(0,-9),Vector2(10,0),Vector2(0,9)],ink,2.4)
		23:
			for i in 3:path(c+Vector2(0,-12+i*11),[Vector2(-24,4),Vector2(-8,-4),Vector2(4,4),Vector2(23,-4)],ink,2.4)
		24:
			path(c,[Vector2(-12,16),Vector2(-20,4),Vector2(-6,-18),Vector2(-3,-7),Vector2(9,-24),Vector2(20,1),Vector2(14,17),Vector2(0,22)],ink,2.8,true)
		25:
			for i in 3:
				var p:=c+Vector2(-16+i*16,7-i*4);ring(p,5.,ink,2.)
			draw_line(c+Vector2(-19,13),c+Vector2(19,-10),pale,1.5,true)
		27:
			# Stationary ward: defensive shield above a floor ring.
			draw_arc(c+Vector2(0,14),20.,0.,PI,30,ink,2.4,true)
			path(c,[Vector2(-13,-12),Vector2(0,-20),Vector2(13,-12),Vector2(10,4),Vector2(0,11),Vector2(-10,4)],ink,2.7,true)
			draw_line(c+Vector2(-20,17),c+Vector2(20,17),pale,2.,true)
		28:
			# Healing ward: an unmistakable cross inside a low protective dome.
			draw_arc(c+Vector2(0,5),23.,PI,TAU,36,ink,3.,true)
			draw_line(c+Vector2(-23,5),c+Vector2(23,5),ink,2.2,true)
			draw_line(c+Vector2(-8,-6),c+Vector2(8,-6),ink,3.,true)
			draw_line(c+Vector2(0,-14),c+Vector2(0,3),ink,3.,true)
			ring(c+Vector2(0,13),5.,pale,1.8)
		29:
			# Delayed frost imprint: two offset ice traces and a time arc.
			for i in 4:
				var v:=Vector2.from_angle(PI*.25+i*PI*.5)
				draw_line(c+Vector2(-6,1)-v*12.,c+Vector2(-6,1)+v*12.,ink,2.5,true)
			draw_arc(c+Vector2(8,-7),15.,-PI*.8,PI*.75,32,pale,2.4,true)
			draw_line(c+Vector2(8,-7),c+Vector2(16,-12),ink,2.,true)
		30:
			# Frozen hold: a rooted ice crystal with branches locked in place.
			path(c,[Vector2(0,-24),Vector2(9,-9),Vector2(0,3),Vector2(-9,-9)],ink,2.8,true)
			path(c,[Vector2(0,3),Vector2(0,15),Vector2(-14,23)],ink,2.8)
			path(c,[Vector2(0,15),Vector2(14,23)],ink,2.8)
			draw_line(c+Vector2(-18,23),c+Vector2(18,23),pale,2.,true)
		31:
			# Gravity anchor: converging arrows point at a heavy core.
			ring(c,10.,ink,3.)
			for i in 4:
				var v:=Vector2.from_angle(PI*.25+i*PI*.5)
				draw_line(c+v*25.,c+v*14.,ink,2.7,true)
				path(c+v*14.,[v.orthogonal()*5.+v*4.,Vector2.ZERO,-v.orthogonal()*5.+v*4.],ink,2.2)
		32:
			# Collapse/collect: fragments gathered by a closing orbit.
			for i in 3:
				var v:=Vector2.from_angle(-PI*.5+TAU*i/3.)
				spark(c+v*18.,ink,6.)
				draw_line(c+v*12.,c+v*6.,pale,2.6,true)
			ring(c,5.,ink,2.5)
		33:
			# Wake strip: two long flowing lines, distinct from a circular wave.
			path(c,[Vector2(-25,13),Vector2(-15,8),Vector2(-7,1),Vector2(5,-9),Vector2(23,-17)],ink,3.)
			path(c,[Vector2(-25,23),Vector2(-11,16),Vector2(-3,9),Vector2(9,0),Vector2(25,-8)],pale,2.7)
			draw_line(c+Vector2(9,-22),c+Vector2(24,-17),ink,2.2,true)
		34:
			# Rooting current: a wave locks into two grounded branching ends.
			path(c,[Vector2(-23,-4),Vector2(-12,-11),Vector2(0,-2),Vector2(12,5),Vector2(23,-2)],ink,3.)
			for x in [-11,12]:
				path(c+Vector2(x,5),[Vector2(0,0),Vector2(0,11),Vector2(-8,18)],ink,2.2)
				path(c+Vector2(x,5),[Vector2(0,11),Vector2(8,18)],ink,2.2)
		35:
			# Seed after a kill: a solid seed bursts into thorn-shaped rays.
			draw_colored_polygon(PackedVector2Array([c+Vector2(0,-10),c+Vector2(9,1),c+Vector2(0,12),c+Vector2(-9,1)]),Color(ink,.3))
			path(c,[Vector2(0,-10),Vector2(9,1),Vector2(0,12),Vector2(-9,1)],ink,2.5,true)
			for i in 5:
				var v:=Vector2.from_angle(-PI*.5+TAU*i/5.)
				draw_line(c+v*13.,c+v*24.,ink,2.6,true)
		36:
			# Vine network: two caught targets and a branched thorn line.
			ring(c+Vector2(-16,-11),6.,ink,2.4);ring(c+Vector2(16,12),6.,ink,2.4)
			path(c,[Vector2(-12,-7),Vector2(-5,5),Vector2(6,-2),Vector2(12,9)],ink,2.8)
			path(c,[Vector2(-5,5),Vector2(-10,18),Vector2(-18,20)],pale,2.2)
			path(c,[Vector2(6,-2),Vector2(12,-16),Vector2(20,-19)],pale,2.2)
		37:
			# Decoy along the path: mask and three footprints.
			path(c,[Vector2(-15,-21),Vector2(-6,-15),Vector2(3,-11),Vector2(12,-20),Vector2(14,1),Vector2(1,13),Vector2(-12,1)],ink,2.6,true)
			draw_line(c+Vector2(-9,-3),c+Vector2(-3,0),ink,2.4,true)
			draw_line(c+Vector2(4,0),c+Vector2(10,-3),ink,2.4,true)
			for i in 3:draw_circle(c+Vector2(-18+i*9,20-i*2),2.6,pale)
		38:
			# Real intercept/reposition: protective mask, then a short path arrow.
			path(c,[Vector2(-21,-14),Vector2(-10,-19),Vector2(1,-14),Vector2(-1,4),Vector2(-10,13),Vector2(-19,4)],ink,2.6,true)
			path(c,[Vector2(-8,14),Vector2(5,14),Vector2(21,-2),Vector2(12,-2)],ink,2.8)
			path(c,[Vector2(12,-10),Vector2(21,-2),Vector2(20,8)],ink,2.8)
		39:
			# Paired hit notes: two wave marks connected by a timing line.
			for x in [-12,11]:
				for i in 3:
					var h:float=[7.,15.,7.][i]
					draw_line(c+Vector2(x-5+i*5,-h*.5),c+Vector2(x-5+i*5,h*.5),ink,2.6,true)
			draw_arc(c,23.,PI*.07,PI*.93,28,pale,2.3,true)
			draw_circle(c+Vector2(-12,15),3.,ink);draw_circle(c+Vector2(11,15),3.,ink)
		40:
			# Support note/heal: heart and an unmistakable small waveform.
			path(c,[Vector2(0,20),Vector2(-19,2),Vector2(-17,-10),Vector2(-8,-17),Vector2(0,-10),Vector2(8,-17),Vector2(17,-10),Vector2(19,2)],ink,2.6,true)
			path(c,[Vector2(-13,1),Vector2(-5,1),Vector2(-1,-6),Vector2(4,7),Vector2(8,1),Vector2(13,1)],ink,2.5)
		41:
			# Delayed star scan: sight ring and a timed linear sweep.
			ring(c+Vector2(-6,-3),13.,ink,2.5)
			draw_line(c+Vector2(-6,-3),c+Vector2(-6,-12),ink,2.6,true)
			draw_line(c+Vector2(-6,-3),c+Vector2(1,0),ink,2.6,true)
			draw_line(c+Vector2(3,10),c+Vector2(24,-11),ink,3.,true)
			draw_line(c+Vector2(8,17),c+Vector2(28,-3),pale,2.2,true)
		42:
			# Crossing rays: two clean star beams with an intersection burst.
			draw_line(c+Vector2(-23,-18),c+Vector2(23,18),ink,3.2,true)
			draw_line(c+Vector2(-23,18),c+Vector2(23,-18),ink,3.2,true)
			spark(c,ink,10.)
		_:
			spark(c,ink)

