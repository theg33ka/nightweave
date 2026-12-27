extends Control
# Original visual language: midnight glass over a quiet field of moonlight.
# Drawn once on resize/selection; no texture downloads or runtime shader dependency.
var accent:=Color("#80edea")
func set_accent(color:Color)->void:
	accent=color
	queue_redraw()
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
func _gradient(rect:Rect2,top:Color,bottom:Color,steps:int=36)->void:
	var h:float=rect.size.y/float(steps)
	for i in steps:
		draw_rect(Rect2(rect.position+Vector2(0,i*h),Vector2(rect.size.x,h+1.)),top.lerp(bottom,float(i)/float(steps-1)))
func _draw()->void:
	var sz:=size
	if sz.x<1. or sz.y<1.:return
	_gradient(Rect2(Vector2.ZERO,sz),Color("#161d32"),Color("#070911"),44)
	# Broad glows, not bright noise under body text.
	var left:=Vector2(sz.x*.27,sz.y*.42)
	var right:=Vector2(sz.x*.92,sz.y*.10)
	for i in range(38,0,-1):
		var t:=float(i)/38.
		draw_circle(left,sz.y*.59*t,Color(accent,.010+(1.-t)*.004))
		draw_circle(right,sz.y*.55*t,Color("#646cdd22")*Color(1,1,1,.12))
	# A broken moon orbit and subtle engraved vectors frame the portrait cabinet.
	for i in 4:
		draw_arc(left,sz.y*(.26+.045*i),-PI*.97,PI*.78,96,Color(accent,.055),1.,true)
	for i in 46:
		var x:=float(posmod(i*173+29,1280))*sz.x/1280.
		var y:=float(posmod(i*i*157+37,720))*sz.y/720.
		draw_circle(Vector2(x,y),1.25 if i%7==0 else .7,Color(accent,.16 if i%7==0 else .065))
	# Small custom Nightweave mark; no copied branding/icon.
	var c:=Vector2(49,43)*Vector2(sz.x/1280.,sz.y/720.)
	for s in [-1,1]:
		var pts:=PackedVector2Array([c+Vector2(1*s,1),c+Vector2(18*s,-11),c+Vector2(16*s,6),c+Vector2(4*s,12)])
		draw_colored_polygon(pts,Color(accent,.28))
		draw_polyline(PackedVector2Array([pts[0],pts[1],pts[2],pts[3],pts[0]]),accent,1.2,true)
	draw_line(c+Vector2(0,-12),c+Vector2(0,13),accent,1.5,true)
	draw_line(Vector2(28,92),Vector2(sz.x-28,92),Color("#333d57"),1.)
	draw_line(Vector2(28,92),Vector2(148,92),accent,2.)
