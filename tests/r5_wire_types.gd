extends SceneTree
const Wire=preload("res://src/wire.gd")
func _initialize()->void:
	var frame:Dictionary={"players":{1:{"p":Vector2(12.,-8.),"fired":31,"cast_serial":7}},"mobs":PackedVector2Array(),"shots":PackedVector2Array(),"gems":PackedVector2Array(),"fx":PackedVector2Array(),"hazards":PackedVector2Array(),"hero_fx":[]}
	for k in range(9):
		frame.mobs.append(Vector2(50.+22.*k,34.-10.*k))
		frame.mobs.append(Vector2(100+k,k))
		frame.mobs.append(Vector2(.4+.05*k,1.1+.2*k))
	var packet=Wire.pack(frame,1)
	var decoded=Wire.unpack(packet)
	if decoded.is_empty() or decoded.mobs.size()!=27:
		push_error("R7 wire must decode nine valid visual kinds");quit(2);return
	for k in range(9):
		if decoded.mobs[k*3+1]!=frame.mobs[k*3+1] or decoded.mobs[k*3].distance_to(frame.mobs[k*3])>.1 or absf(decoded.mobs[k*3+2].x-frame.mobs[k*3+2].x)>.004 or absf(angle_difference(decoded.mobs[k*3+2].y,frame.mobs[k*3+2].y))>.026:
			push_error("R7 wire kind/position/HP/facing mismatch %d"%k);quit(3);return
	if decoded.players[1].fired!=31 or decoded.players[1].cast_serial!=7:
		push_error("R7 wire lost audio counters");quit(4);return
	frame.mobs[1]=Vector2(100,9)
	if not Wire.unpack(Wire.pack(frame,1)).is_empty():
		push_error("R7 wire accepted invalid mob kind");quit(5);return
	print("R7 WIRE PASS 9 valid types, invalid type rejected; position, hp, facing, audio counters preserved; packet bytes ",packet.size());quit()