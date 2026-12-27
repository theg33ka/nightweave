extends Button

# An optional recto/verso exhibit. No timers in the idle state, no gameplay or audio hooks.
const Heroes=preload("res://src/heroes.gd")
const ITEMS:=[
	["Ключ от порога","Гостю открывать\nна первый стук."],
	["Письмо без марки","Себе доставлю\nпо дороге домой."],
	["Кружка на орбите","Чай остыл.\nОрбита идеальная."],
	["Компас отлива","Север знаю.\nМне бы обратно."],
	["Гербарий клятв","Между страницами\nвыжил целый май."],
	["Билет за кулисы","Место для тени.\nПервый ряд."],
	["Карманное радио","Если я молчу,\nя всё равно слушаю."],
	["Складная звезда","Сгибать по линиям.\nНе по созвездиям."]
]
const EARLY:=[
	"Ключ при мне. Дверь ещё откроем.","Короткий путь оказался длиннее обычного.",
	"Пожалуй, чай я заварила слишком рано.","Отлив вернётся. Я тоже.",
	"Я обещала вернуться. Мелкого шрифта нет.","Это был прогон. Билеты пока оставьте.",
	"Приём есть. Теперь бы найти передачу.","Полярную видно и отсюда."
]
const NIGHT:=[
	"Дверь закрыта, ключ под ковриком.","Зимнюю линию на сегодня закрываю.",
	"Кружку поймала. Почти не расплескала.","Обратный путь я всё-таки запомнила.",
	"Заложила страницу. Не конец книги.","Занавес. Поклон приберегу на завтра.",
	"Запишу эту тишину на свободную дорожку.","У этой ночи хорошие звёзды."
]
const DAWN:=[
	"На пороге уже пахнет утренним хлебом.","Успела как раз к первому трамваю.",
	"Кружке тоже нужен выходной.","Вода поднялась ровно до старой метки.",
	"На полях едва уместилась вся ночь.","В гардеробе осталось только моё пальто.",
	"На частоте уже слышно утренних птиц.","Последнюю звезду оставила утру."
]
const DUET:=[
	"%s, ключ под ковриком. Заходи.","%s, обратно пойдём моей дорогой.",
	"%s, придержи кружку. Да, эту.","%s, на отливе будет короче.",
	"%s, оставь подпись рядом с моей.","%s, на бис выходим вдвоём.",
	"%s, слышу тебя и без гарнитуры.","%s, глянь: Полярная ещё на месте."
]

var hero_index:=-1
var ink:=Color.WHITE
var opened:=false
var phase:=0.
var _from:=0.
var _target:=0.
var _elapsed:=0.
var _eyebrow:Label
var _words:Label
const DURATION:=.52

# Mount is idempotent and only called when the hero selector changes.
static func mount_on(parent:Control,who:int,accent:Color)->void:
	var plate=parent.get_node_or_null("WatchKeepsake")
	if plate==null:
		plate=new()
		plate.name="WatchKeepsake"
		parent.add_child(plate)
		plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		plate.offset_left=5.;plate.offset_right=-5.;plate.offset_top=-63.;plate.offset_bottom=-5.
	plate.set_hero(who,accent)

# Uses only the real players in the terminal snapshot, never mode-string guessing.
# Handles two identical heroines as well as late or partial snapshots.
static func postscript(frame:Dictionary,local_role:int)->String:
	var players:Variant=frame.get("players",{})
	if not players is Dictionary or players.is_empty():return "До следующей вахты."
	var roles:Array[int]=[]
	for p:Variant in players.values():
		if p is Dictionary and p.get("role",-1) is int:
			var r:int=int(p.get("role",-1))
			if r>=0 and r<ITEMS.size():roles.append(r)
	if roles.is_empty():return "До следующей вахты."
	var who:int=local_role if roles.has(local_role) else roles[0]
	roles.erase(who)
	var line:String
	if not roles.is_empty():
		line=String(DUET[who])%String(Heroes.HEROES[roles[0]].name)
	else:
		var seconds:float=maxf(0.,float(frame.get("t",0.)))
		line=String(EARLY[who] if seconds<300. else (DAWN[who] if seconds>=1200. else NIGHT[who]))
	return "«%s»  ·  %s"%[line,String(Heroes.HEROES[who].name)]

func _ready()->void:
	focus_mode=Control.FOCUS_ALL
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	clip_contents=true
	_eyebrow=_label(12)
	_words=_label(15)
	pressed.connect(_toggle)
	resized.connect(_layout)
	set_process(false)
	_layout()

func _label(fs:int)->Label:
	var label:=Label.new()
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",fs)
	label.add_theme_constant_override("line_spacing",-2)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.clip_text=true
	add_child(label)
	return label

func _layout()->void:
	if not is_instance_valid(_words):return
	var w:float=maxf(1.,size.x-66.)
	_eyebrow.position=Vector2(50,3);_eyebrow.size=Vector2(w,17)
	_words.position=Vector2(50,18);_words.size=Vector2(w,maxf(1.,size.y-20.))
	queue_redraw()

func _tile(bg:Color,edge:Color,width:int)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg;s.border_color=edge
	s.set_corner_radius_all(8);s.set_border_width_all(width)
	s.content_margin_left=0.;s.content_margin_right=0.;s.content_margin_bottom=0.;s.content_margin_top=0.
	return s

func set_hero(who:int,accent:Color)->void:
	who=clampi(who,0,ITEMS.size()-1)
	if who==hero_index and ink==accent:return
	hero_index=who;ink=accent
	opened=false;phase=0.;_target=0.;_from=0.;_elapsed=0.
	set_process(false)
	add_theme_stylebox_override("normal",_tile(Color("#101624f2"),ink.darkened(.53),1))
	add_theme_stylebox_override("hover",_tile(Color("#202a3bf6"),ink.darkened(.22),1))
	add_theme_stylebox_override("pressed",_tile(Color("#101622"),ink,1))
	var ring:=_tile(Color.TRANSPARENT,ink.lightened(.2),2)
	ring.draw_center=false
	add_theme_stylebox_override("focus",ring)
	_eyebrow.add_theme_color_override("font_color",ink.lightened(.17))
	_words.add_theme_color_override("font_color",Color("#f0f3ff"))
	_layout()
	_copy()
	queue_redraw()

func _copy()->void:
	var row:Array=ITEMS[hero_index]
	var hero:String=Heroes.HEROES[hero_index].name
	_eyebrow.text=("НА ОБОРОТЕ · "+hero.to_upper()) if opened else ("ЛИЧНАЯ ВЕЩЬ  %02d/08"%(hero_index+1))
	_words.text=String(row[1] if opened else row[0])
	_words.add_theme_font_size_override("font_size",14 if opened else 16)
	tooltip_text="Перевернуть обратно" if opened else "Перевернуть личную вещь"
	accessibility_name=("%s. %s. %s."%[hero,String(row[0]),String(row[1]).replace("\n"," ")]) if opened else ("%s. %s. Перевернуть."%[hero,String(row[0])])

func _toggle()->void:
	if hero_index<0:return
	opened=not opened
	_from=phase;_target=1. if opened else 0.;_elapsed=0.
	_copy()
	set_process(true)

func _process(dt:float)->void:
	_elapsed=minf(DURATION,_elapsed+dt)
	var u:=_elapsed/DURATION
	var eased:=u*u*(3.-2.*u)
	phase=lerpf(_from,_target,eased)
	if u>=1.:
		phase=_target
		set_process(false)
	queue_redraw()

# Paths are original. Each unit roughly equals one physical pixel at the design size.
# Representation also permits CPU-only validation of the exact paths seen in game.
static func _l(lines:Array,coords:Array,shade:=1,width:=1.6)->void:
	var pts:=PackedVector2Array()
	for i in range(0,coords.size(),2):pts.append(Vector2(coords[i],coords[i+1]))
	lines.append([pts,shade,width])
static func _arc(lines:Array,x:float,y:float,rx:float,ry:float,start:float,stop:float,shade:=1,width:=1.5)->void:
	var pts:=PackedVector2Array()
	var steps:=maxi(3,ceili(absf(stop-start)*maxf(rx,ry)/2.4))
	for i in steps+1:
		var a:=lerpf(start,stop,float(i)/float(steps))
		pts.append(Vector2(x+cos(a)*rx,y+sin(a)*ry))
	lines.append([pts,shade,width])
static func _turn(lines:Array,start:int,angle:float,offset:Vector2)->void:
	for i in range(start,lines.size()):
		var path:PackedVector2Array=lines[i][0]
		for n in path.size():path[n]=path[n].rotated(angle)+offset
		lines[i][0]=path
static func _star(lines:Array,x:float,y:float,s:float,shade:=2)->void:
	_l(lines,[x,y-s,x+s*.22,y-s*.21,x+s*.74,y,x+s*.22,y+s*.21,x,y+s,x-s*.22,y+s*.21,x-s*.74,y,x-s*.22,y-s*.21,x,y-s],shade,1.3)

static func geometry(role:int,p:float)->Array:
	p=clampf(p,0.,1.)
	var a:Array=[]
	match role:
		0: # A well-used threshold key turns in its bow, revealing the second tooth.
			_arc(a,-6,-5,5,5,0,TAU,2,2.1)
			_arc(a,-6,-5,2.5,2.5,PI*.95,PI*1.95,0)
			_l(a,[-2,-1,9,10,12,7,10,5,8,7,6,5,8,3],1,2.1)
			_turn(a,0,lerpf(-.15,.62,p),Vector2.ZERO)
			_l(a,[-10,12,-5,12],0,1.3)
		1: # A winter courier's envelope. Its lifted flap reveals a frost seal.
			_l(a,[-13,-6,13,-6,13,9,-13,9,-13,-6],1)
			_l(a,[-13,9,-4,2,0,4,4,2,13,9],0,1.2)
			_l(a,[-13,-6,0,lerpf(3.,-14.,p),13,-6],2)
			for i in 3:
				var s:=a.size()
				_l(a,[0,-3-1.6*p,0,3+1.6*p],1,1.4)
				_turn(a,s,float(i)*PI/3.,Vector2(0,2.-2.*p))
		2: # Mara's cup follows a small tilted orbit around its saucer.
			_arc(a,0,5,14,4.0,PI*.15,PI*1.94,0,1.25)
			var s:=a.size()
			_l(a,[-6,-4,4,-4,3,3,1,5,-3,5,-5,3,-6,-4],2)
			_arc(a,4,-.8,3.8,2.7,-PI*.53,PI*.52,1)
			_l(a,[-4,-6,-5,-8,-4,-10],1,1.1)
			_turn(a,s,-.15+.34*sin(p*PI),Vector2(-5*cos(p*PI),-2.-4.0*sin(p*PI)))
			_star(a,10,-8,2.4)
		3: # A tide compass; the second pointer is always the return course.
			_arc(a,0,0,11.5,11.5,0,TAU,1)
			for j in 4:
				var s:=a.size();_l(a,[0,-9,0,-7],0,1.2);_turn(a,s,j*PI*.5,Vector2.ZERO)
			var s:=a.size()
			_l(a,[0,-8,3,1,0,0,-3,1,0,-8],2)
			_l(a,[0,0,0,7],1)
			_turn(a,s,lerpf(-.6,2.55,p),Vector2.ZERO)
			_l(a,[-4,-12,-2,-15,2,-15,4,-12],0)
		4: # A pressed leaf lying across an oath-book's folded spine.
			_l(a,[-13,-8,-6,-9,0,-6,6,-9,13,-8,13,9,6,8,0,11,-6,8,-13,9,-13,-8],1)
			_l(a,[0,-6,0,10],0)
			var s:=a.size()
			_l(a,[0,6,-4,0,-3,-5,3,-9,6,-8,6,-3,3,2,0,6],2)
			_l(a,[-1,8,3,-5],1,1.2)
			_l(a,[0,3,-2,-1,1,1,4,0],0,1.1)
			_turn(a,s,-.55+.87*p,Vector2(3.*p,-p))
		5: # Between two parting curtains, a paper fox waits for her cue.
			var gap:=2.+5.*p
			_l(a,[-13,-10,13,-10],2)
			_l(a,[-13,-9,-gap,-9,-gap-2,0,-11,5,-13,9,-13,-9],1)
			_l(a,[13,-9,gap,-9,gap+2,0,11,5,13,9,13,-9],1)
			var s:=a.size()
			_l(a,[-4,-2,-5,-5,-1,-3,1,-3,5,-5,4,1,0,4,-4,1,-4,-2],2,1.4)
			_l(a,[-2,0,-1,.3,0,1.5,1,.3,2,0],0,1.2)
			_turn(a,s,lerpf(-.32,.08,p),Vector2(0,4.-3.*p))
		6: # A portable tuner. The needle travels until a tiny trace resolves.
			_l(a,[-13,-7,11,-7,13,-5,13,9,-13,9,-13,-7],1)
			_l(a,[-9,-7,4,-14,6,-15],2)
			_l(a,[-9,-3,4,-3,4,4,-9,4,-9,-3],0,1.2)
			_l(a,[-8+10*p,-4,-8+10*p,3],2,1.7)
			_arc(a,8,1,2.3,2.3,0,TAU,1)
			_l(a,[-5,7,7,7],0,1.2)
		7: # A field chart opens along its central fold, keeping Polaris fixed.
			var left:=lerpf(-4.,-13.,p)
			_l(a,[left+1,-8,-2,-10,4,-7,12,-9,12,9,5,11,-2,8,left,10,left+1,-8],1)
			_l(a,[-2,-10,-2,8],0,1.1)
			_l(a,[left+2,5,-3,1,1,3,7,-4],1,1.2)
			_star(a,7,-4,3.8)
			_arc(a,-3,1,1.1,1.1,0,TAU,2)
	return a

func _draw()->void:
	if hero_index<0:return
	var center:=Vector2(24.,size.y*.5)
	var colors:=[ink.darkened(.35),ink,Color("#f0f3ff")]
	draw_set_transform(center,0.,Vector2(1.18,1.18))
	for part:Array in geometry(hero_index,phase):
		draw_polyline(part[0],colors[int(part[1])],part[2],true)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	draw_line(Vector2(43.,9.),Vector2(43.,size.y-9.),Color(ink,.3),1.,true)
	var c:=Vector2(size.x-10.,size.y*.52)
	var sign_x:float=-1. if opened else 1.
	draw_polyline(PackedVector2Array([c+Vector2(-2.*sign_x,-3.),c+Vector2(1.*sign_x,0.),c+Vector2(-2.*sign_x,3.)]),Color(ink,.85),1.5,true)
