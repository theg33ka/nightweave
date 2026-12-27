extends Node2D
## Nightweave arena presentation. All art is original vector work in res://art.
## Read-only renderer: never advances actors, hitboxes, loot, or the simulation clock.

const HeroMotion=preload("res://assets/heroes/hero_motion.gd")
const HeroEffects=preload("res://art/hero_effects.gd")
const T_GROUND := preload("res://art/soil.svg")
const T_SPRIG := preload("res://art/sprig.svg")
const T_STONES := preload("res://art/stones.svg")
const T_MOONCAP := preload("res://art/mooncap.svg")
const T_MOSAIC := preload("res://art/mosaic.svg")
const T_FALLEN := preload("res://art/fallen.svg")
const T_WARDEN := preload("res://art/warden.svg")
const T_WEAVER := preload("res://art/weaver.svg")
const T_SHADE := preload("res://art/shade.svg")
const T_MOTH := preload("res://art/moth.svg")
const T_BRUTE := preload("res://art/brute.svg")
const T_BLOOM := preload("res://art/bloom.svg")
const T_SICKLE := preload("res://art/sicklewing.svg")
const T_BELL := preload("res://art/tollkeeper.svg")
const T_SICKLE_BRACED := preload("res://art/sicklewing_braced.svg")
const T_GUARDIAN := preload("res://art/grave_guardian.svg")
const T_GUARDIAN_STEP := preload("res://art/grave_guardian_step.svg")
const T_WISP := preload("res://art/grave_wisp.svg")
const T_WISP_MID := preload("res://art/grave_wisp_mid.svg")
const T_WISP_TUCK := preload("res://art/grave_wisp_tuck.svg")
const T_BAT := preload("res://art/bat.svg")
const T_GLOW := preload("res://art/glow.svg")

## Magnify the whole world (not the HUD or simulation).
const WORLD_ZOOM := 1.25
const HERO_DRAW_SCALE := 0.80
const INK := Color("#101321")
const WELL := Color("#0a0c15")
const MINT := Color("#a7ead1")
const CORAL := Color("#ff9c94")
const BRASS := Color("#f2c583")
const CHALK := Color("#f2f1d8")
const LILAC := Color("#c0a3de")
# Stable authoritative *visual* kinds: 6 is the existing locked sicklewing,
# 7 is the grave guardian and 8 the swift grave wisp. Do not equate these
# indices to simulation enemy kinds; the frame codec already translates them.
const MOB_GUARDIAN := 7
const MOB_WISP := 8
const MOB_SIZE := [Vector2(43, 46), Vector2(49, 39), Vector2(58, 60), Vector2(75, 76), Vector2(54, 53), Vector2(65, 64), Vector2(54, 53), Vector2(80, 80), Vector2(35, 36)]
const MOB_TEX := [T_SHADE, T_MOTH, T_BRUTE, T_BLOOM, T_SICKLE, T_BELL, T_SICKLE_BRACED, T_GUARDIAN, T_WISP]
const MOB_PACE := [5.6, 9.5, 3.3, 2.6, 7.2, 2.2, 2.2, 4.1, 21.0]
# A short, fixed-length facing mark, not a projected impact point. For the
# braced pose, the server sends the locked angle rather than a live aim.
var _tell_out := PackedVector2Array([Vector2(22,-2.5),Vector2(45,-2.5),Vector2(40,-8),Vector2(45,-8),Vector2(57,0),Vector2(45,8),Vector2(40,8),Vector2(45,2.5),Vector2(22,2.5)])
var _tell_in := PackedVector2Array([Vector2(24,-1),Vector2(48,-1),Vector2(44,-5.5),Vector2(54,0),Vector2(44,5.5),Vector2(48,1),Vector2(24,1)])
var _empty := PackedVector2Array()

var _frame: Dictionary = {}
var _local := 1
var _ready_frame := false
var _frozen := false
var _time := 0.0
var _prev_time := 0.0
var _age := 1.0
var _step := 0.0
var _interp := 1.0
var _old_p := {}
var _old_fx_players := {}
var _run_distance := {}
var _old_run_distance := {}
var _visual_turns:Dictionary={}
var _old_m := {}
var _old_s := {}
var _center := Vector2.ZERO
var _cam := Vector2.ZERO
var _bounds := Vector2.ZERO
var _clock := 0.0
var _players_now := {}
var _mob_hp := {}
var _hurt_at := {}
var _hero_hp := {}
var _hero_hurt := {}
var _pred_active:=false
var _pred_position:=Vector2.ZERO
var _pred_move_dir:=Vector2.RIGHT
var _pred_moving:=false
var _pred_distance:=0.
var _pred_clock:=0.
var _hp_bar_ids:Dictionary={}
var _damage_notes:Dictionary={}

func clear_prediction()->void:
	_pred_active=false

func present_prediction(pos:Vector2,direction:Vector2,moving:bool)->void:
	if not _pred_active:
		_pred_distance=float(_run_distance.get(_local,0.));_pred_clock=_clock
	elif moving:
		var step:=pos.distance_to(_pred_position)
		if step<100.:_pred_distance+=step
	_pred_active=true;_pred_position=pos;_pred_move_dir=direction;_pred_moving=moving
	_update_view()
	queue_redraw()

func _ready() -> void:
	scale = Vector2.ONE * WORLD_ZOOM
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	get_viewport().size_changed.connect(queue_redraw)

func set_frozen(frozen: bool) -> void:
	_frozen = frozen
	queue_redraw()

func set_frame(frame: Dictionary, local_id: int) -> void:
	var stamp := float(frame.get("t", 0.0))
	_local = local_id
	# At frozen ticks we still accept changed peer membership, but don't
	# advance phases, camera or FX on wall time after the last sample.
	if _ready_frame and absf(stamp - _time) < 0.00005:
		_frame = frame
		return
	var jump := not _ready_frame or stamp < _time or stamp - _time > 0.5
	if jump:
		_visual_turns.clear();_damage_notes.clear()
		_old_m.clear()
		_old_s.clear()
		_old_p.clear()
		_old_fx_players = {}
	else:
		_old_m = _lookup_points(_frame.get("mobs", _empty), 3)
		_old_s = _lookup_points(_frame.get("shots", _empty), 3)
		_old_p = {}
		var old_players: Dictionary = _frame.get("players", {})
		_old_fx_players = old_players
		for k in old_players:
			if frame.get("players",{}).has(k) and int(frame.players[k].get("blink_id",0))!=int(old_players[k].get("blink_id",0)):
				continue
			_old_p[int(k)] = old_players[k].get("p", Vector2.ZERO)
	_update_run_distance(frame, jump)
	_record_hits(frame, stamp, jump)
	for e in frame.get("damage_events",[]):
		var id:=int(e.id)
		if _damage_notes.has(id):continue
		_damage_notes[id]=e
		if _damage_notes.size()>96:_damage_notes.erase(_damage_notes.keys()[0])
	for id in _damage_notes.keys():
		if stamp-float(_damage_notes[id].born)>1.1:_damage_notes.erase(id)
	_prev_time = stamp if jump else _time
	_time = stamp
	_step = 0.0 if jump else clampf(_time - _prev_time, 0.0, 0.120)
	_age = 0.0
	_frame = frame
	_ready_frame = true
	_update_view()
	queue_redraw()

func _update_run_distance(frame:Dictionary, reset:bool)->void:
	var current_players:Dictionary = frame.get("players",{})
	if reset:
		_run_distance.clear()
		_old_run_distance.clear()
	_old_run_distance = _run_distance.duplicate()
	var next := {}
	for key in current_players:
		var id := int(key)
		var data:Dictionary = current_players[key]
		var point:Vector2 = data.get("p",Vector2.ZERO)
		var previous:Vector2 = _old_p.get(id,point)
		var delta := point.distance_to(previous)
		# Network jumps, spawns and restores must not trigger a fast gait.
		if reset or delta > 200.0 or not data.get("moving",false):
			delta = 0.0
		next[id] = float(_old_run_distance.get(id,0.0))+delta
	_run_distance = next

func _record_hits(data: Dictionary, stamp: float, reset: bool) -> void:
	if reset:
		_mob_hp.clear()
		_hurt_at.clear()
		_hero_hp.clear()
		_hero_hurt.clear()
	var mobs: PackedVector2Array = data.get("mobs", _empty)
	var alive := {}
	for i in range(0,mobs.size()-2,3):
		var id := int(mobs[i+1].x)
		var hp := mobs[i+2].x
		alive[id] = hp
		if _mob_hp.has(id) and hp < float(_mob_hp[id]) - 0.001:
			_hurt_at[id] = stamp
	_mob_hp = alive
	for k in _hurt_at.keys():
		if stamp-float(_hurt_at[k]) > 0.20 or not alive.has(k):
			_hurt_at.erase(k)
	var players: Dictionary = data.get("players",{})
	for k in players:
		var id := int(k)
		var hp := float(players[k].get("hp",0.0))
		if _hero_hp.has(id) and hp < float(_hero_hp[id]):
			_hero_hurt[id] = stamp
		_hero_hp[id] = hp

func _lookup_points(records: PackedVector2Array, stride: int) -> Dictionary:
	var out := {}
	for i in range(0, records.size() - stride + 1, stride):
		out[int(records[i + 1].x)] = records[i]
	return out

func _process(dt: float) -> void:
	if not _ready_frame or _frozen:
		return
	var last := _interp
	_age += minf(dt, 0.125)
	if _pred_active:_pred_clock+=minf(dt,.125)
	_update_view()
	if not is_equal_approx(last, _interp):
		queue_redraw()

func _update_view() -> void:
	_bounds = get_viewport_rect().size / WORLD_ZOOM
	_center = _bounds * 0.5
	_interp = 1.0 if _step <= 0.0001 else clampf(_age / _step, 0.0, 1.0)
	_clock = lerpf(_prev_time, _time, _interp)
	_players_now = _frame.get("players", {})
	var local_player: Dictionary = _players_now.get(_local, {})
	if local_player.is_empty() and not _players_now.is_empty():
		local_player = _players_now.values()[0]
	if not local_player.is_empty():
		var final_p: Vector2 = local_player.get("p", Vector2.ZERO)
		_cam = _pred_position if _pred_active else _blended(_old_p, _local, final_p)

func _blended(map: Dictionary, key: int, now: Vector2) -> Vector2:
	var before: Vector2 = map.get(key, now)
	if before.distance_squared_to(now) > 40000.0:
		return now
	return before.lerp(now, _interp)

func get_local_screen() -> Vector2:
	return get_viewport_rect().size * 0.5

func _screen(world: Vector2) -> Vector2:
	return world - _cam + _center

func _onscreen(s: Vector2, pad := 80.0) -> bool:
	return s.x >= -pad and s.y >= -pad and s.x <= _bounds.x + pad and s.y <= _bounds.y + pad

func _draw() -> void:
	if not _ready_frame:
		return
	_update_view()
	_draw_ground()
	preload('res://art/landmarks.gd').paint(self,_cam,_center)
	_draw_player_light()
	_draw_hazards()
	_draw_gems()
	_draw_fx(false)
	_draw_mobs()
	_draw_shots()
	_draw_lobs()
	HeroEffects.draw(self,_frame.get("hero_fx",[]),_cam,_center,_clock,maxf(0.,_time-_clock),_draw_attached_fx())
	_draw_people()
	_draw_fx(true)
	_draw_damage_numbers()

func _effect_center(effect:Dictionary)->Vector2:
	var id:=int(effect.get("anchor",-1))
	if _players_now.has(id):
		var point:Vector2=_players_now[id].get("p",Vector2.ZERO)
		return _screen(_blended(_old_p,id,point))
	return _screen(Vector2(effect.get("c",Vector2.ZERO)))

func _draw_attached_fx()->bool:
	var present:=false
	var lag:=maxf(0.,_time-_clock)
	for key in _players_now:
		var data:Dictionary=_players_now[key]
		if not data.has("attached_fx"):continue
		present=true
		var state:Dictionary=data.attached_fx
		var role:=int(data.get("role",-1))
		var point:Vector2=data.get("p",Vector2.ZERO)
		var center:=_screen(_blended(_old_p,int(key),point))
		var number:=int(state.get("orbits",0))
		for i in number:
			var angle:=_clock*3.2+i*TAU/number
			HeroEffects.orbit_blade(self,center+Vector2.from_angle(angle)*float(state.get("orbit_radius",54.)),angle,role)
		for mine in state.get("mines",[]):
			HeroEffects.mine(self,_screen(Vector2(mine.p)),float(mine.left)+lag,role)
		for decoy in state.get("decoys",[]):
			var at:=_screen(Vector2(decoy.p))
			HeroEffects.decoy_smooth(self,at,float(decoy.get("left",.5))+lag)
		for w in state.get("radio",[]):
			var duration:float=w.get("duration",1.1 if w.scan else .75)
			var phase:=(float(w.age)-lag)/duration
			if phase>=0.:
				HeroEffects.radio_smooth(self,_effect_center(w),phase,float(w.face),bool(w.scan),float(w.get("reach",262.)),float(w.get("radius",141.)),float(w.get("width",0.)))
		for w in state.get("ward",[]):
			HeroEffects.ward_smooth(self,_effect_center(w),float(w.radius),_clock)
		var prev_player:Dictionary=_old_fx_players.get(key,{})
		var old_state:Dictionary=prev_player.get("attached_fx",{})
		for w in state.get("tide",[]):
			var wave_point:Vector2=w.p
			var dir:Vector2=w.dir
			for old in old_state.get("tide",[]):
				if int(old.slot)==int(w.slot) and is_equal_approx(float(old.born),float(w.born)):
					wave_point=Vector2(old.p).lerp(wave_point,_interp)
					dir=Vector2(old.dir).lerp(dir,_interp).normalized()
					break
			HeroEffects.crest_smooth(self,_screen(wave_point),dir,float(w.get("width",0.)))
		var aura:Dictionary=state.get("aura",{})
		if not aura.is_empty():
			var rr:=float(aura.radius)
			draw_circle(center,rr,Color("#df67961a"))
			draw_arc(center,rr,0.,TAU,64,Color("#e17aaf8a"),1.4,true)
			if bool(aura.get("outer",false)):draw_arc(center,rr*(1.+35./maxf(1.,float([112.,88.,148.][clampi(int(data.get("weapon",0)),0,2)]))),0.,TAU,64,Color("#e17aaf45"),1.,true)
			for j in 8:
				var d:=Vector2.from_angle(float(j)*TAU/8.+_clock*.14)
				draw_line(center+d*(rr-6.),center+d*rr,Color("#ef87bdba"),1.7,true)
		var curse:Dictionary=state.get("curse",{})
		if not curse.is_empty():
			HeroEffects.curse_smooth(self,_screen(curse.p),float(curse.left),_clock)
		var star:Dictionary=state.get("star",{})
		if not star.is_empty():
			HeroEffects.charge_smooth(self,center,Vector2(star.dir),float(star.reach),float(star.left),_clock)
		var well:Dictionary=state.get("gravity",{})
		var wells:Array=well.get("centers",[])
		if wells.size()==2:
			HeroEffects.braid(self,_screen(wells[0]),_screen(wells[1]),maxf(0.,float(well.phase)-lag),float(well.left),float(well.get("duration",1.8)))
		for c in wells:
			HeroEffects.well_smooth(self,_screen(c),maxf(0.,float(well.phase)-lag),float(well.left),float(well.get("radius",83.)))
	return present

func _draw_ground() -> void:
	var start := _cam - _center
	# One continuous ink field. Fixed world-space design does not crawl with the camera.
	var x0 := floori(start.x / 384.0)
	var y0 := floori(start.y / 384.0)
	var nx := ceili(_bounds.x / 384.0) + 2
	var ny := ceili(_bounds.y / 384.0) + 2
	for iy in range(y0, y0 + ny):
		for ix in range(x0, x0 + nx):
			var base := _screen(Vector2(ix * 384, iy * 384))
			var mid := base.floor()+Vector2(192,192)
			draw_set_transform(mid,0,Vector2(1 if posmod(ix+iy,2)==0 else -1,1 if posmod(iy,2)==0 else -1))
			draw_texture_rect(T_GROUND,Rect2(-192,-192,385,385),false)
			draw_set_transform(Vector2.ZERO,0)
			var fog_key := posmod(ix*197+iy*443+ix*iy*29,37)
			if fog_key % 3 != 1:
				var tint := [Color("#8b739e"),Color("#7fa8aa"),Color("#c48282"),Color("#8b96bf")][int(_frame.get("season",0))%4] as Color
				var fog_pos := base + Vector2(31+posmod(fog_key*91,320),25+posmod(fog_key*47,324))
				draw_texture_rect(T_GLOW,Rect2(fog_pos-Vector2(180,100),Vector2(360,200)),false,Color(tint,0.048))
	# We vary the placement of non-blocking landmarks by world tile, all on the same ink plate.
	for iy in range(y0 - 1, y0 + ny):
		for ix in range(x0 - 1, x0 + nx):
			var key := posmod(ix * 2279 + iy * 877 + ix * iy * 19, 983)
			var base := _screen(Vector2(ix * 384 + 19 + posmod(key * 47, 343), iy * 384 + 23 + posmod(key * 137, 326)))
			if not _onscreen(base):
				continue
			if (ix == 0 and iy == 0) or (key%7==0 and posmod(ix,3)==0 and posmod(iy,2)==0):
				draw_texture_rect(T_MOSAIC, Rect2(base-Vector2(74,49),Vector2(148,99)),false)
			elif key % 8 == 3:
				draw_set_transform(base, 0.24 if key%2==0 else -0.15, Vector2(1 if key%3==0 else -1,1))
				draw_texture_rect(T_FALLEN,Rect2(-69,-41,138,82),false)
				draw_set_transform(Vector2.ZERO,0)
			elif key % 5 == 1:
				draw_texture_rect(T_MOONCAP, Rect2(base-Vector2(32,21),Vector2(65,46)),false)
				# Small silver moths stay by the mushrooms and never look like loot.
				for j in 2:
					var z := float((key*7+j*43)%109)+_clock*0.8
					var at := base+Vector2(sin(z*1.7)*(13.0+j*4.0),-12.0+cos(z*2.35)*5.5)
					var w := 0.6+absf(sin(z*8.0))*2.0
					var c := Color(0.61,0.64,0.76,0.44+0.12*cos(z))
					draw_line(at-Vector2(w,1.3),at,c,1.1,true)
					draw_line(at,at+Vector2(w,-1.3),c,1.1,true)
			elif key % 6 == 2:
				_draw_rune(base, key)
			elif key % 3 == 0:
				draw_texture_rect(T_STONES, Rect2(base - Vector2(23, 18), Vector2(46, 37)), false)
			else:
				var tall := 33.0 + float(key % 13)
				draw_texture_rect(T_SPRIG, Rect2(base - Vector2(tall * 0.47, tall * 0.70), Vector2(tall * 0.94, tall)), false)

func _draw_player_light() -> void:
	for key in _players_now:
		var id := int(key)
		var data: Dictionary = _players_now[key]
		var point: Vector2 = data.get("p",Vector2.ZERO)
		var pos := _screen(_blended(_old_p,id,point))
		if not _onscreen(pos,170):
			continue
		var tone := MINT if id == _local else CORAL
		# A broad pool of lamplight keeps player silhouettes readable in a swarm.
		var breathing := 1.0 + 0.025 * sin(_clock*2.7 + float(id % 19))
		var size := Vector2(220,154)*breathing
		draw_texture_rect(T_GLOW,Rect2(pos-size*0.5,size),false,Color(tone,0.12))

func _draw_lobs()->void:
	var lobs:PackedVector2Array=_frame.get("lobbers",_empty)
	for i in range(0,lobs.size()-2,3):
		var start:=_screen(lobs[i])
		var target:=_screen(lobs[i+1])
		var f:=clampf(lobs[i+2].y-maxf(0.,_time-_clock)/1.55,0.,1.)
		var ground:=start.lerp(target,f)
		var height:=sin(f*PI)*minf(125.,start.distance_to(target)*.40)
		var air:=ground-Vector2(0,height+9.)
		if not _onscreen(air,30.):continue
		draw_circle(ground,7.,Color(.04,.02,.055,.50))
		var tail:=start.lerp(target,maxf(0.,f-.06))-Vector2(0,sin(maxf(0.,f-.06)*PI)*minf(125.,start.distance_to(target)*.40)+9.)
		draw_line(tail,air,Color("#d97592"),4.,true)
		draw_circle(air,9.,Color("#40223d"))
		draw_circle(air,6.,Color("#ff966e"))
		draw_circle(air+Vector2(-2,-2),2.6,Color("#fff5c3"))

func _draw_hazards() -> void:
	var hazard: PackedVector2Array = _frame.get("hazards",_empty)
	for i in range(0,hazard.size()-1,2):
		var at := _screen(hazard[i])
		var r := maxf(2.0,hazard[i+1].x)
		var f := clampf(hazard[i+1].y,0,1)
		if not _onscreen(at,r+10.0):
			continue
		var danger := Color("#ff766e").lerp(Color("#ffe0ac"),maxf(0.0,(f-0.8)*4.0))
		draw_circle(at,r,Color("#da405f",0.11+f*0.09))
		# Stationary hatched boundary distinguishes enemy damage from friendly burst rings.
		for j in 18:
			var a := TAU*float(j)/18.0
			draw_arc(at,r,a+0.026,a+TAU/18.0-0.07,5,Color(danger,0.7),2.1,true)
		if f > 0.004:
			draw_arc(at,maxf(1.0,r-3.0),-PI*0.5,-PI*0.5+TAU*f,maxi(3,ceili(58*f)),danger,2.1,true)
		for j in 4:
			var d := Vector2.from_angle(PI*0.25 + float(j)*PI*0.5)
			draw_line(at+d*(r-8.0),at+d*(r-3.0),Color(danger,0.8),1.6,true)
		var cross := 3.5+f*3.0
		draw_line(at-Vector2.ONE*cross,at+Vector2.ONE*cross,danger,1.7,true)
		draw_line(at+Vector2(-1,1)*cross,at+Vector2(1,-1)*cross,danger,1.7,true)

func _draw_rune(pos: Vector2, key: int) -> void:
	var r := 23.0 + float(key % 9)
	var a := float(key % 9) * 0.34
	var line := Color("#26283a")
	draw_arc(pos, r, a + 0.4, a + 3.2, 18, line, 1.2, true)
	draw_arc(pos, r, a + 3.5, a + 6.1, 16, line, 1.2, true)
	for j in 3:
		var t := a + TAU * float(j) / 3.0
		var d := Vector2.from_angle(t)
		draw_line(pos + d * (r - 5.0), pos + d * (r + 3.0), line, 1.5, true)
	draw_texture_rect(T_STONES, Rect2(pos + Vector2(2, 1), Vector2(27, 21)), false)

func _draw_gems() -> void:
	var gems: PackedVector2Array = _frame.get("gems", _empty)
	for i in range(0, gems.size() - 1, 2):
		var pos := _screen(gems[i])
		if not _onscreen(pos, 12):
			continue
		var id := int(gems[i+1].x)
		var value := gems[i+1].y
		var a := 0.5 + 0.5 * sin(float(id % 47) + _clock * 2.8)
		var r := 2.7 + minf(log(1.0 + maxf(value, 0.0)), 4.0)
		var c := MINT if value < 7.0 else BRASS
		draw_circle(pos, r * 2.2, Color(c, 0.06))
		var y := 0.8 * a
		_diamond(pos + Vector2(0, -y), r * 0.63, r, c.darkened(0.18))
		draw_line(pos + Vector2(0, -r - y), pos + Vector2(r * 0.62, -y), c, 1.2, true)

func _select_hp_bars(mobs:PackedVector2Array)->void:
	_hp_bar_ids.clear()
	var candidates:Array=[]
	for i in range(0,mobs.size()-2,3):
		if mobs[i+2].x>=.9999:continue
		var point:=_screen(_blended(_old_m,int(mobs[i+1].x),mobs[i]))
		if not _onscreen(point,20.):continue
		var recent:=maxf(0.,1.-(_clock-float(_hurt_at.get(int(mobs[i+1].x),-100.))))
		var score:=recent*4.+(1.-mobs[i+2].x)-point.distance_to(_center)*.001
		candidates.append({"id":int(mobs[i+1].x),"p":point,"score":score})
	candidates.sort_custom(func(a,b):return float(a.score)>float(b.score))
	var occupied:Dictionary={}
	for candidate in candidates:
		var cell:=Vector2i((Vector2(candidate.p)/Vector2(54.,42.)).floor())
		if occupied.has(cell):continue
		occupied[cell]=true;_hp_bar_ids[int(candidate.id)]=true
		if _hp_bar_ids.size()>=18:break
func _draw_mobs() -> void:
	var mobs: PackedVector2Array = _frame.get("mobs", _empty)
	_select_hp_bars(mobs)
	# A flying wisp must not disappear behind the broad guardian. Only this
	# new airborne layer is deferred; the original ground-enemy order stands.
	var airborne := PackedInt32Array()
	for i in range(0, mobs.size() - 2, 3):
		if int(mobs[i+1].y) == MOB_WISP:
			airborne.append(i)
		else:
			_draw_mob(mobs, i)
	for i in airborne:
		_draw_mob(mobs, i)

func _draw_mob(mobs: PackedVector2Array, i: int) -> void:
	var id := int(mobs[i+1].x)
	var kind := int(mobs[i+1].y)
	if kind < 0 or kind >= MOB_TEX.size():
		return
	var pos := _screen(_blended(_old_m, id, mobs[i]))
	if not _onscreen(pos):
		return
	var hp := clampf(mobs[i+2].x, 0.0, 1.0)
	var angle := mobs[i+2].y
	var wave := sin(_clock * float(MOB_PACE[kind]) + float(id % 71) * 2.1)
	var sz: Vector2 = MOB_SIZE[kind]
	var shadow := maxf(6.0, sz.x * 0.26)
	if kind == MOB_WISP:
		# Small contact core and genuinely detached airborne silhouette, not
		# a painted target ring. Keep the shadow at the authoritative centre.
		_ellipse(pos + Vector2(0, 7), Vector2(6.4, 2.1), Color(0.02, 0.025, 0.047, 0.68))
	else:
		_ellipse(pos + Vector2(0, sz.y * 0.27), Vector2(shadow, shadow * 0.31), Color(0.02, 0.025, 0.047, 0.52))
	var tex: Texture2D = MOB_TEX[kind]
	var bob := wave * (2.4 if kind == 1 else 0.8)
	var sx := -1.0 if cos(angle) < -0.07 else 1.0
	var wing := 1.0 - 0.14 * absf(wave) if kind == 1 else 1.0
	if kind == 4 or kind == 6:
		# The sicklewing points along +X in its own art. Its warning
		# pose stays locked to the actual heading even at network tick rate.
		if kind == 6:
			draw_set_transform(pos, angle)
			draw_colored_polygon(_tell_out, INK)
			draw_colored_polygon(_tell_in, CORAL)
		var spread := 1.0 if kind == 6 else 0.95 + 0.07 * wave
		draw_set_transform(pos, angle, Vector2(1.0,spread))
	elif kind == 5:
		# The suspended bell sways; its mouth and clapper stay readable.
		draw_set_transform(pos + Vector2(0, 1.4*wave - 2.5), 0.065 * wave)
	elif kind == MOB_GUARDIAN:
		# Alternate only the feet, not the silhouette of the face/armour.
		# Stop stepping when authoritative interpolation has no movement.
		var gait := 0.0
		if _step > 0.0001 and _old_m.has(id):
			var before: Vector2 = _old_m[id]
			var distance := before.distance_to(mobs[i])
			if distance < 100.0:
				gait = clampf(distance / _step / 26.0, 0.0, 1.0)
		if gait > 0.07 and wave < 0.0:
			tex = T_GUARDIAN_STEP
		draw_set_transform(pos + Vector2(0, -2.0 - 0.95 * absf(wave) * gait), 0.031 * wave * gait, Vector2(sx,1.0))
	elif kind == MOB_WISP:
		# The wisp keeps its body mass while its three actual wing drawings
		# alternate. Art points +X, same authoritative heading as the flight.
		if wave < -0.32:
			tex = T_WISP_TUCK
		elif wave < 0.32:
			tex = T_WISP_MID
		var lift := -5.0 + 1.45 * sin(_clock * 6.2 + float(id % 71) * 2.1)
		draw_set_transform(pos + Vector2(0, lift), angle)
	else:
		draw_set_transform(pos + Vector2(0, bob - 2.5), 0.04 * wave, Vector2(sx * wing, 1.0))
	var hit := clampf(1.0-(_clock-float(_hurt_at.get(id,-5.0)))/0.14,0,1)
	draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false,Color(1.0+hit*1.5,1.0+hit*1.0,1.0+hit*0.7))
	draw_set_transform(Vector2.ZERO, 0.0)
	if hit > 0.05:
		var r_hit := sz.x*0.32 + (1.0-hit)*3.5
		var a_hit := float(id % 19) * 0.57
		draw_arc(pos,r_hit,a_hit,a_hit+1.15,8,Color(CHALK,0.65*hit),1.6,true)
	if hp<.9999 and _hp_bar_ids.has(id):
		var bar_width:=22. if kind==3 or kind==MOB_GUARDIAN else 14.
		var start:=pos-Vector2(bar_width*.5,sz.y*.52+2.)
		draw_line(start,start+Vector2(bar_width,0),Color(INK,.84),2.0)
		draw_line(start,start+Vector2(bar_width*hp,0),Color("#e9a1a1"),1.0)

func _draw_damage_numbers()->void:
	var notes:Array=[]
	for e in _damage_notes.values():
		var age:=maxf(0.,_clock-float(e.born))
		if age>=1.02:continue
		var point:=_screen(Vector2(e.p))
		if not _onscreen(point,16.):continue
		notes.append({"e":e,"age":age,"p":point,"score":(5. if e.crit else 0.)-age*2.-point.distance_to(_center)*.002})
	notes.sort_custom(func(a,b):return float(a.score)>float(b.score))
	var cells:Dictionary={}
	var count:=0
	var font:=ThemeDB.fallback_font
	for note in notes:
		var e:Dictionary=note.e
		var at:Vector2=note.p
		var cell:=Vector2i((at/Vector2(42.,34.)).floor())
		var number:=int(cells.get(cell,0))
		if number>=2:continue
		cells[cell]=number+1
		var age:=float(note.age)
		var alpha:=clampf(1.-smoothstep(.20,1.02,age),0.,1.)
		var label:=str(maxi(1,roundi(float(e.amount)))) if float(e.amount)>=1. else "%.1f"%float(e.amount)
		var size:=10
		var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		at+=Vector2(-width*.5+float(int(e.id)%5-2)*2.,-17.-24.*age-number*10.)
		draw_string(font,at+Vector2(1,1),label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(INK,alpha*.65))
		draw_string(font,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(Color("#ff6269") if e.crit else Color.WHITE,alpha))
		count+=1
		if count>=32:break

func _draw_shots() -> void:
	var shots: PackedVector2Array = _frame.get("shots", _empty)
	for i in range(0, shots.size() - 2, 3):
		var id := int(shots[i+1].x)
		var meta:=int(shots[i+1].y)
		var kind:=meta%4
		var skin:=floori(meta/4.)-1
		var pos := _screen(_blended(_old_s, id, shots[i]))
		if not _onscreen(pos, 32):
			continue
		var v := shots[i+2].normalized()
		if v.length_squared() < 0.2:
			v = Vector2.RIGHT
		if skin>=0 and skin<HeroEffects.PIGMENT.size():
			pos-=Vector2(0,14)
			HeroEffects.projectile(self,pos,v,kind,skin)
			continue
		match kind:
			1:
				var flap := sin(_clock * 23.0 + float(id))
				draw_line(pos - v * 13.0, pos - v * 3.5, Color(LILAC, 0.29), 1.6, true)
				draw_set_transform(pos, v.angle() + PI * 0.5, Vector2(1.0 - 0.23 * absf(flap), 1))
				draw_texture_rect(T_BAT, Rect2(-11, -9, 22, 18), false)
				draw_set_transform(Vector2.ZERO, 0)
			2:
				draw_line(pos - v * 13, pos, Color(CORAL, 0.34), 4, true)
				draw_circle(pos, 9.0, Color(CORAL, 0.12))
				draw_circle(pos, 5.1, CORAL)
				draw_circle(pos - v * 0.6, 2.8, CHALK)
			3:
				var n := v.orthogonal()
				draw_line(pos - v * 28, pos, Color(MINT, 0.24), 3.0, true)
				draw_colored_polygon(PackedVector2Array([pos+v*9, pos+n*2.7, pos-v*21, pos-n*2.7]), MINT)
				draw_line(pos, pos + v * 7.0, CHALK, 1.6, true)
			_:
				draw_line(pos - v * 15, pos - v * 3.5, Color(BRASS, 0.32), 2.4, true)
				draw_line(pos - v * 6.5, pos + v * 2.5, BRASS, 3.4, true)
				draw_circle(pos + v * 2.2, 1.6, CHALK)

func _draw_people() -> void:
	for key in _players_now:
		var id := int(key)
		var data: Dictionary = _players_now[key].duplicate()
		data['run_distance'] = lerpf(float(_old_run_distance.get(id,0.0)),float(_run_distance.get(id,0.0)),_interp)
		var p: Vector2 = data.get("p", Vector2.ZERO)
		var pos := _screen(_blended(_old_p, id, p))
		var is_local := id == _local
		if is_local and _pred_active:
			p=_pred_position;pos=_screen(p);data.move_dir=_pred_move_dir;data.moving=_pred_moving;data.run_distance=_pred_distance
		var tone := MINT if is_local else CORAL
		var down := float(data.get("down", 0.0)) > 0.0
		if not _onscreen(pos, -26.0) and not is_local:
			_draw_pointer(pos, tone, down)
			continue
		var aim: Vector2 = data.get("f", Vector2.RIGHT)
		if aim.length_squared() < 0.01:
			aim = Vector2.RIGHT
		aim = aim.normalized()
		var stamp:=_pred_clock if is_local and _pred_active else _clock
		var actual_cast:=float(data.get("action_age",999.))<.4
		if not _visual_turns.has(id):_visual_turns[id]={}
		var turn:Dictionary=_visual_turns[id]
		var serial:=int(data.get("cast_serial",0))
		# A new strike requests a committed facing. First turn through 45°
		# poses; then play its directional attack atlas, never the wrong row.
		# The short presentation phase may lag the impact VFX at extreme angles.
		if actual_cast and int(turn.get("cast_serial",-1))!=serial:
			turn.cast_serial=serial;turn.cast_row=HeroMotion.cast_sector(data);turn.cast_started=-1.
		var cast_started:=float(turn.get("cast_started",-2.))
		var in_cast:=turn.has("cast_row") and (cast_started<0. or stamp-cast_started<.4)
		var face:Vector2=HeroMotion.sector_vector(int(turn.cast_row)) if in_cast else Vector2(data.get("move_dir",aim))
		var desired:=HeroMotion.attack_row(face)
		if not in_cast and not bool(data.get("moving",false)) and turn.has("row"):desired=int(turn.row)
		var rendered:=HeroMotion.turn_step(turn,desired,stamp)
		if in_cast and rendered==desired:
			if cast_started<0.:turn.cast_started=stamp;cast_started=stamp
			data.action_age=stamp-cast_started
			data.cast_dir=HeroMotion.sector_vector(desired)
		else:data.action_age=999.
		data["render_sector"]=rendered
		face=HeroMotion.sector_vector(rendered)
		var sx := -1.0 if face.x < -0.06 else 1.0
		var before: Vector2 = _old_p.get(id, p)
		var rate := clampf(before.distance_to(p) / maxf(_step, 0.006) / 160.0, 0.0, 1.0)
		var gait := sin(_clock * 11.0 + id % 27) * rate
		var idle := sin(_clock * 2.5 + id % 27) * 0.3
		var role := int(data.get("role", 0))
		var sprite := T_WARDEN if role == 0 else T_WEAVER
		var ground := pos + Vector2(0, 14)
		_ellipse(ground, Vector2(14.5, 4), Color(0.02, 0.02, 0.04, 0.67))
		if down:
			if not HeroMotion.draw(self,role,ground,sx,data,_clock,Color("#a3a8ba"),HERO_DRAW_SCALE):
				draw_set_transform(pos + Vector2(0,7), 1.2 * sx, Vector2(sx,1.0))
				draw_texture_rect(sprite, Rect2(-19,-20,38,40), false, Color("#9395b1"))
				draw_set_transform(Vector2.ZERO, 0.0)
			draw_arc(pos, 21, -PI*0.9, PI*0.9, 30, Color(CORAL,0.64), 1.5, true)
			draw_line(pos+Vector2(-3,-25),pos+Vector2(3,-25),CORAL,2.4,true)
			draw_line(pos+Vector2(0,-28),pos+Vector2(0,-22),CORAL,2.4,true)
			if not is_local:_partner_tag(pos+Vector2(0,-74),true)
			continue
		var inv := float(data.get("inv", 0.0))
		if inv > 0.0:
			draw_arc(pos, 21, _clock*2.8, _clock*2.8 + 4.2, 30, Color(tone, 0.54), 1.6, true)
		# This tiny broken oval is a player marker, not a hitbox.
		draw_set_transform(ground, 0, Vector2(1,0.32))
		draw_arc(Vector2.ZERO, 14.5, 0.13, PI-0.1, 20, Color(tone,0.68), 2.8, true)
		draw_set_transform(Vector2.ZERO, 0)
		var body := pos + Vector2(gait*0.55, -4.8 + absf(gait)*-1.6 + idle)
		var hit := clampf(1.0-(_clock-float(_hero_hurt.get(id,-5.0)))/0.22,0,1)
		var flash_age:=maxf(0.,float(data.get("hit_age",999.))-maxf(0.,_time-_clock))
		var blink:=.48 if flash_age<.34 and int(flash_age/.075)%2==0 else 1.
		var tint:=Color(1.0+1.15*hit,1.0+0.68*hit,1.0+0.42*hit,blink)
		if not HeroMotion.draw(self,role,ground,sx,data,_clock,tint,HERO_DRAW_SCALE):
			if aim.y < -0.27:_draw_focus(body,aim,role,tone)
			draw_set_transform(body,gait*0.038,Vector2(sx,1.0))
			draw_texture_rect(sprite,Rect2(-25.5,-25.5,51,51),false,tint)
			draw_set_transform(Vector2.ZERO,0)
			if aim.y >= -0.27:_draw_focus(body,aim,role,tone)
		if not is_local:_partner_tag(pos+Vector2(0,-73),false)
		if is_local:
			draw_colored_polygon(PackedVector2Array([pos+Vector2(-3.3,-60),pos+Vector2(3.3,-60),pos+Vector2(0,-56)]),tone)
		if not is_local or float(data.get("hp",1.0)) < float(data.get("maxhp",1.0)):
			var hp := clampf(float(data.get("hp",1.0))/maxf(1.0,float(data.get("maxhp",1.0))),0.0,1.0)
			draw_rect(Rect2(pos + Vector2(-12, -66), Vector2(24, 3)), WELL)
			draw_rect(Rect2(pos + Vector2(-11, -65), Vector2(22*hp, 1.5)), tone)

func _draw_focus(body: Vector2, aim: Vector2, role: int, tone: Color) -> void:
	var grip := body + Vector2(0,4)
	var tip := grip + aim * (21.5 if role == 0 else 20.0)
	var side := aim.orthogonal()
	if role == 0:
		# Lantern-lance: metal barrel with a luminous fork and brass collar.
		draw_line(grip+aim*4,tip-aim*3,INK,7.7,true)
		draw_line(grip+aim*5,tip-aim*2,Color("#687983"),4.7,true)
		draw_line(tip-aim*7,tip,BRASS,3.8,true)
		draw_line(tip-aim*5+side*2,tip+side*2,tone,1.3,true)
		draw_line(tip-aim*5-side*2,tip-side*2,tone,1.3,true)
	else:
		draw_line(grip+aim*2,tip,LILAC,2.3,true)
		draw_colored_polygon(PackedVector2Array([tip+aim*4.2,tip+side*2.7,tip-aim*4.0,tip-side*2.7]), CORAL)
	draw_circle(grip+aim*7,2.5,Color("#b79785"))

func _partner_tag(at:Vector2,down:bool)->void:
	var font:=ThemeDB.fallback_font
	var label:="ПОМОЩЬ" if down else "СОЮЗНИК"
	var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+10.
	draw_rect(Rect2(at-Vector2(width*.5,12),Vector2(width,15)),Color(WELL,.84))
	draw_string(font,at-Vector2(width*.5,1),label,HORIZONTAL_ALIGNMENT_CENTER,width,10,CORAL)

func _draw_pointer(pos: Vector2, tone: Color, down: bool) -> void:
	var dir := (pos-_center).normalized()
	var limit := _bounds*0.5 - Vector2(41,81)
	var span := minf(limit.x/maxf(0.001,absf(dir.x)),limit.y/maxf(0.001,absf(dir.y)))
	var at := _center + dir*maxf(10.0,span)
	var right := dir.orthogonal()
	draw_circle(at,10.5,Color(WELL,0.88))
	draw_colored_polygon(PackedVector2Array([at+dir*6.8,at-dir*3.5+right*4.1,at-dir*1.6,at-dir*3.5-right*4.1]),CORAL if down else tone)
	_partner_tag(at+Vector2(0,20),down)

func _draw_fx(over: bool) -> void:
	var fx: PackedVector2Array = _frame.get("fx", _empty)
	for i in range(0,fx.size()-1,2):
		var pos := _screen(fx[i])
		if not _onscreen(pos):
			continue
		var k := int(fx[i+1].x)
		if (k == 2) != over:
			continue
		var left := maxf(0.0,fx[i+1].y)
		var seedf := fmod(absf(fx[i].x*0.143+fx[i].y*0.353),TAU)
		if k == 1 or k == 3:
			var life := clampf(left/0.55,0.0,1.0)
			var radius := 8.0+(1.0-life)*(66.0 if k==1 else 37.0)
			var c := CORAL if k == 1 else MINT
			draw_arc(pos,radius,seedf+0.12,seedf+TAU-0.16,42,Color(c,0.7*life),1.0+1.6*life,true)
			draw_arc(pos,radius*0.8,seedf+1.0,seedf+4.0,24,Color(c,0.38*life),1.1,true)
		else:
			var life := clampf(left/0.30,0.0,1.0)
			var rr := 2.5+(1.0-life)*(8.0 if k==2 else 13.0)
			var tint := BRASS if k==2 else Color("#bc849b")
			for j in 3:
				var d := Vector2.from_angle(seedf+TAU*float(j)/3.0)
				draw_line(pos+d*rr,pos+d*(rr+1.0+2.7*life),Color(tint,life*0.9),1.4,true)

func _diamond(pos: Vector2, rx: float, ry: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([pos+Vector2(0,-ry),pos+Vector2(rx,0),pos+Vector2(0,ry),pos+Vector2(-rx,0)]),c)

func _ellipse(pos: Vector2, radii: Vector2, c: Color) -> void:
	draw_set_transform(pos,0,radii)
	draw_circle(Vector2.ZERO,1.0,c)
	draw_set_transform(Vector2.ZERO,0)
