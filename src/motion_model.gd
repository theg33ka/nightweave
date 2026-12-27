extends RefCounted
# Small deterministic movement integrator shared by authority and prediction.
const ACCEL_SECONDS:=.12
const BRAKE_SECONDS:=.085
const TURN_SPEED:=PI/.20
const FACING_STEP:=PI*.25
const FACING_HALF_STEP:=FACING_STEP*.5
const BEAM_FOCUS_OFFSET:=28.
const PROJECTILE_MUZZLE_OFFSET:=20.
const DIRECTIONAL_ROLES:=[1,3,7]

static func facing_sector(d:Vector2)->int:
	return posmod(roundi((d.angle()+PI*.5)/FACING_STEP),8) if not d.is_zero_approx() else 2

static func sector_vector(sector:int)->Vector2:
	return Vector2.from_angle(-PI*.5+FACING_STEP*posmod(sector,8))

static func directional_role(role:int)->bool:
	return role in DIRECTIONAL_ROLES

static func visible_forward(state:Dictionary)->Vector2:
	var face:=Vector2(state.get("move_dir",Vector2.RIGHT)) if bool(state.get("moving",false)) else Vector2(state.get("f",Vector2.RIGHT))
	return sector_vector(facing_sector(face))

# Full-body atlases resolve only eight directions. A real projectile may use a
# small spread within the visible muzzle's sector, never spawn to the side/back.
static func launch_direction(state:Dictionary,intent:Vector2)->Vector2:
	var forward:=visible_forward(state)
	if intent.length_squared()<.0001:return forward
	var d:=intent.normalized()
	return d if forward.dot(d)>=cos(FACING_HALF_STEP-.005) else forward

static func velocity(previous:Vector2,input:Vector2,speed:float,dt:float)->Vector2:
	var target:=input.limit_length(1.)*speed
	var seconds:=BRAKE_SECONDS if target.length_squared()<.01 else ACCEL_SECONDS
	return previous.move_toward(target,speed*maxf(0.,dt)/seconds)

static func direction(previous:Vector2,target:Vector2,dt:float)->Vector2:
	if target.length_squared()<.0001:return previous
	if previous.length_squared()<.0001:return target.normalized()
	return Vector2.from_angle(rotate_toward(previous.angle(),target.angle(),TURN_SPEED*maxf(0.,dt)))

static func advance(state:Dictionary,move:Vector2,speed:float,dt:float)->Dictionary:
	var v:=velocity(Vector2(state.get("travel_v",Vector2.ZERO)),move,speed,dt)
	var face:=Vector2(state.get("move_dir",Vector2.RIGHT))
	if v.length_squared()>4.:face=direction(face,v,dt)
	return {"p":Vector2(state.get("p",Vector2.ZERO))+v*dt,"travel_v":v,"moving":v.length_squared()>4.,"move_dir":face}

static func replay(authority:Dictionary,pending:Array,ack:int,speed:float)->Dictionary:
	var state:Dictionary=authority.duplicate(false)
	for sample in pending:
		if int(sample.seq)>ack:state=advance(state,Vector2(sample.move),speed,float(sample.dt))
	return state
