extends RefCounted
const MotionModel=preload("res://src/motion_model.gd")
## Pixel atlas reader. Foot contact (48,89); no transforms or timelines own physics.
const CELL := Vector2(96,96)
const FOOT := Vector2(48,89)
## Two steps across roughly two displayed body lengths per cycle.
const RUN_STRIDE := 112.0
const IDS := ["nema","rinn","mara","teira","essa","saya","luma","vega"]
const CAST_BEATS := [0.048,0.091,0.126,0.172,0.216,0.274,0.332,0.400]
const HIT_BEATS := [0.045,0.095,0.160,0.240]
static var _sheets: Dictionary = {}
static var _runs: Dictionary = {}
static var _hybrids: Dictionary = {}
static var _attacks:Dictionary={}
static var _diagonal_runs:Dictionary={}
const TURN_BEAT:=.050
static func attack_row(aim:Vector2)->int:
	return MotionModel.facing_sector(aim)

# Renderer-only turn state. Keep physics/input and travel-driven gait unchanged.
# A 90° turn passes through its diagonal, 180° through three sectors.
static func turn_step(state:Dictionary,target:int,stamp:float)->int:
	target=posmod(target,8)
	if not state.has("row") or stamp<float(state.get("stamp",-1.)):
		state.clear();state["row"]=target;state["hold"]=stamp;state["stamp"]=stamp;state["sign"]=1
		return target
	state["stamp"]=stamp
	var current:=int(state.row)
	if current==target or stamp<float(state.hold):return current
	var delta:=posmod(target-current+4,8)-4
	var sign_step:=int(state.get("sign",1)) if delta==-4 else (1 if delta>0 else -1)
	state["sign"]=sign_step
	# Never skip intermediate sectors even if render FPS drops.
	state["row"]=posmod(current+sign_step,8);state["hold"]=stamp+TURN_BEAT
	return int(state.row)

# Attack artwork must face the committed attack, not a delayed visual turn.
static func cast_sector(data:Dictionary)->int:
	return attack_row(Vector2(data.get("cast_dir",data.get("f",Vector2.RIGHT))))

static func sector_vector(sector:int)->Vector2:
	return MotionModel.sector_vector(sector)

# Operates on a renderer-only copy. Running owns body/feet: never substitute
# an aim-facing whole-body attack frame or queue a moving cast for later replay.
# Standing directed attacks turn toward their committed axis; auras/traps and
# broad pulses can animate in the held body sector without chasing a target.
static func prepare_pose(data:Dictionary,turn:Dictionary,stamp:float)->int:
	if turn.has("stamp") and stamp<float(turn.stamp):turn.clear()
	var moving:=bool(data.get("moving",false))
	var role:=int(data.get("role",-1))
	var directed:=MotionModel.directional_role(role)
	var facing:=Vector2(data.get("f",Vector2.RIGHT))
	var desired:=attack_row(Vector2(data.get("move_dir",facing))) if moving else attack_row(facing)
	if not moving and not directed and turn.has("row"):desired=int(turn.row)
	if not turn.has("row"):turn_step(turn,desired,stamp)
	var age:=float(data.get("action_age",999.))
	var actual_cast:=age>=0. and age<.4
	var serial:=int(data.get("cast_serial",0))
	if moving:
		if actual_cast:turn.blocked_serial=serial
		turn.erase("cast_row")
	elif actual_cast and int(turn.get("blocked_serial",-1))!=serial:
		if int(turn.get("cast_serial",-1))!=serial or not turn.has("cast_row"):
			turn.cast_serial=serial
			turn.cast_row=cast_sector(data) if directed else int(turn.row)
		desired=int(turn.cast_row)
	else:
		turn.erase("cast_row")
	var rendered:=turn_step(turn,desired,stamp)
	data.render_sector=rendered
	var show_cast:=actual_cast and not moving and int(turn.get("blocked_serial",-1))!=serial and turn.has("cast_row") and rendered==int(turn.cast_row)
	# Keep the real event timeline and direction unchanged. A late visual turn
	# never restarts a completed cast; actual effects already happen on time.
	if show_cast:data.render_cast_sector=rendered
	else:data.action_age=999.
	return rendered

static func movement_region(data:Dictionary,world_time:float)->Vector2i:
	var sector:=posmod(int(data.get("render_sector",attack_row(Vector2(data.get("move_dir",Vector2.RIGHT))))),8)
	var row:int=int((sector-1)/2) if sector%2==1 else int([0,3,1,2][sector/2])
	return Vector2i(run_column(data,world_time),row)

static func _beat(age:float,ends:Array) -> int:
	for i in ends.size():
		if age < float(ends[i]):
			return i
	return ends.size()-1

static func frame_for(data:Dictionary, world_time:float, hero_index:int) -> Vector2i:
	var hit_age := float(data.get("hit_age",999.0))
	var action_age := float(data.get("action_age",999.0))
	if float(data.get("down",0.0)) > 0.0:
		var age := float(data.get("down_age",minf(hit_age,6.0-float(data.get("down",0.0)))))
		return Vector2i(clampi(floori(maxf(age,0.0)*11.5),0,5),4)
	if hit_age >= 0.0 and hit_age < 0.24:
		return Vector2i(_beat(hit_age,HIT_BEATS),3)
	if action_age >= 0.0 and action_age < 0.40:
		return Vector2i(_beat(action_age,CAST_BEATS),2)
	if bool(data.get("moving",false)):
		return Vector2i(posmod(floori(world_time*13.0)+hero_index,8),1)
	return Vector2i(posmod(floori(world_time*4.8)+2*hero_index,8),0)

static func region_for(data:Dictionary, world_time:float, hero_index:int, has_hybrid:bool=true) -> Vector2i:
	var frame := frame_for(data,world_time,hero_index)
	if has_hybrid and frame.y == 2 and bool(data.get('moving',false)):
		return Vector2i(hybrid_column(data,world_time),frame.x)
	return frame

static func run_column(data:Dictionary, world_time:float)->int:
	# Production frames use travelled world distance. Standalone previews
	# without a position stream use a conservative six frames per second.
	var travelled := float(data.get("run_distance",world_time*168.0))
	return posmod(floori(travelled*4.0/RUN_STRIDE),4)

static func hybrid_column(data:Dictionary, world_time:float)->int:
	var travelled:=float(data.get("run_distance",world_time*168.0))
	return posmod(floori(travelled*8.0/RUN_STRIDE),8)

static func selected_clip(data:Dictionary,world_time:float,hero_index:int)->String:
	var f:=frame_for(data,world_time,hero_index)
	if f.y==2 and bool(data.get("moving",false)):return "cast_walk"
	if f.y==1:return "run4"
	return "motion"

static func draw(canv:Node2D, hero_index:int, foot:Vector2, sx:float, data:Dictionary, world_time:float, tint:Color=Color.WHITE, scale_px:float=0.61) -> bool:
	if hero_index < 0 or hero_index >= IDS.size():
		return false
	if not _sheets.has(hero_index):
		var path := "res://assets/heroes/h%02d/motion.png" % (hero_index+1)
		if not ResourceLoader.exists(path):
			return false
		_sheets[hero_index] = load(path) as Texture2D
	var tex := _sheets[hero_index] as Texture2D
	if tex == null: return false
	var f := frame_for(data,world_time,hero_index)
	var clip:=selected_clip(data,world_time,hero_index)
	if f.y==2 and not _attacks.has(hero_index):
		var path8:="res://assets/heroes/h%02d/attack8.png"%(hero_index+1)
		if ResourceLoader.exists(path8):_attacks[hero_index]=load(path8) as Texture2D
	if f.y==2 and _attacks.has(hero_index):
		tex=_attacks[hero_index] as Texture2D
		f=Vector2i(clampi(f.x/2,0,3),posmod(int(data.get("render_cast_sector",cast_sector(data))),8))
		sx=1.
	elif clip=="cast_walk":
		if not _hybrids.has(hero_index):
			var alt := "res://assets/heroes/h%02d/cast_walk.png" % (hero_index+1)
			if ResourceLoader.exists(alt):_hybrids[hero_index] = load(alt) as Texture2D
		if _hybrids.has(hero_index):
			tex = _hybrids[hero_index] as Texture2D
			f = region_for(data,world_time,hero_index,true)
			# Strafe towards the actual attack during its brief pose, then
			# return to the directional run atlas without resetting gait.
			var aim:Vector2=data.get("f",Vector2.RIGHT)
			if absf(aim.x)>.08:sx=-1. if aim.x<0. else 1.
	elif clip=="run4":
		if not _runs.has(hero_index):
			_runs[hero_index] = load("res://assets/heroes/h%02d/run4.png" % (hero_index+1))
		tex = _runs[hero_index] as Texture2D
		var sector:=posmod(int(data.get("render_sector",attack_row(Vector2(data.get("move_dir",Vector2.RIGHT))))),8)
		if sector%2==1:
			if not _diagonal_runs.has(hero_index):
				var pathdiag:="res://assets/heroes/h%02d/run_diag.png"%(hero_index+1)
				if ResourceLoader.exists(pathdiag):_diagonal_runs[hero_index]=load(pathdiag) as Texture2D
			if _diagonal_runs.has(hero_index):
				tex=_diagonal_runs[hero_index] as Texture2D
				f=Vector2i(run_column(data,world_time),int((sector-1)/2))
			else:
				f=Vector2i(run_column(data,world_time),[0,3,1,2][int((sector+1)%8/2)])
		else:f=Vector2i(run_column(data,world_time),[0,3,1,2][sector/2])
		sx=1.0
	canv.draw_set_transform(foot.round(),0.0,Vector2(-1.0 if sx<0 else 1.0,1.0)*scale_px)
	canv.draw_texture_rect_region(tex,Rect2(-FOOT,CELL),Rect2(Vector2(f)*CELL,CELL),tint,false,true)
	canv.draw_set_transform(Vector2.ZERO,0.0)
	return true


