extends Control
# Future art can be assigned per slot without changing its layout or cooldown.
@export var icon_texture:Texture2D
var pigment:=Color("#80edea")
var badge:="I"
var remain:=0.
var total:=1.
var state:=""
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(40,42)
	resized.connect(queue_redraw)
func set_timer(data:Array)->void:
	remain=maxf(0.,float(data[0]));total=maxf(.01,float(data[1]));state=str(data[2]);queue_redraw()
func _draw()->void:
	var c:=Vector2(size.x*.5,18.)
	var pts:=PackedVector2Array()
	for i in 5:pts.append(c+Vector2.from_angle(-PI*.5+i*TAU/5.)*17.)
	draw_colored_polygon(pts,Color("#132139"))
	if icon_texture!=null:draw_texture_rect(icon_texture,Rect2(c-Vector2(15,15),Vector2(30,30)),false,Color.WHITE)
	else:
		var font:=ThemeDB.fallback_font
		var text_width:=font.get_string_size(badge,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		draw_string(font,c+Vector2(-text_width*.5,6.),badge,HORIZONTAL_ALIGNMENT_LEFT,-1,18,pigment)
	var fraction:=clampf(remain/total,0.,1.)
	if fraction>.001 or state.begins_with("ур."):
		draw_colored_polygon(pts,Color(.02,.035,.07,.63))
		if fraction>.001:
			var start:=-PI*.5
			draw_arc(c,17.,start,start+TAU*(1.-fraction),32,Color(pigment,.85),2.6,true)
	var outline:=pts.duplicate();outline.append(pts[0])
	draw_polyline(outline,Color(pigment,.82 if fraction<=.001 and not state.begins_with("ур.") else .38),1.6,true)
	var text:=("%.1f"%remain if remain>.01 and (state.is_empty() or state=="заряд") else state)
	if not text.is_empty():
		var fs:=11
		var font:=ThemeDB.fallback_font
		var w:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		draw_rect(Rect2(c.x-w*.5-3.,c.y+10.,w+6.,16.),Color("#080e1cdd"))
		draw_string(font,Vector2(c.x-w*.5,c.y+20.),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("#eaf5ff"))
