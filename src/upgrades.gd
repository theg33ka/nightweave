extends RefCounted
# Per-card weighted rarity, independent for each of the three slots.
const WEIGHTS:=[60,28,10,2]
const RARITY_NAMES:=["Обычное","Редкое","Эпическое","Легендарное"]
const RARITY_COLORS:=[Color("#a3e6da"),Color("#7faafa"),Color("#d49aff"),Color("#f9ce79")]
const COUNT:=44
const UPGRADE_VERSION:=4
const RADIUS_CARD:=43
const TRAIT_START:=27
const TRANSFORM:=26
const PERSONAL_START:=14
const COMMON:=[
	["Двойной свет","Увеличивает урон основной атаки и боевых модификаций."],
	["Тихий рой","Рой сам находит врагов. За ранг добавляется 2 урона на снаряд. Больше трёх снарядов за раз не вылетает."],
	["Полночный круг","Импульс бьёт врагов вокруг героини. Каждый ранг добавляет 2 урона и увеличивает радиус, пока тот не достигнет 240."],
	["Падшая звезда","Выпускает звезду, которая взрывается при попадании. Каждый ранг добавляет 3 урона."],
	["Пронзающая нить","Выпускает снаряд, который пробивает несколько врагов. Каждый ранг добавляет 3 урона."],
	["Боевой темп","Ускоряет рой, круг, звезду и нить. Не меняет урон и основную атаку."],
	["Тихий шаг","Героиня быстрее бежит и притягивает осколки с большего расстояния."],
	["Второе дыхание","Каждый ранг даёт 8 ед. к запасу здоровья, сразу лечит на 17 и добавляет 0,075 здоровья в секунду."],
	["Цепная искра","Попадание основной атакой или невзрывным снарядом может вызвать разряд по соседнему врагу. С рангом растут шанс и урон."],
	["Звёздная метка","При каждой четвёртой основной атаке появляется ещё один снаряд. Он пробивает врагов насквозь."],
	["Тихий рой: жизнь","Попадание самонаводящимся снарядом восстанавливает здоровье. Чем выше ранг, тем больше лечения."],
	["Прилив","Осколки чаще летят к героиням. При каждом таком сборе Люма бьёт импульсом по врагам вокруг себя."],
	["Закалка","Снижает получаемый урон. Каждый ранг укрепляет защиту с убывающей отдачей, до 32%."],
	["Синхронизация","Основная атака срабатывает чаще: каждый ранг добавляет 7% к частоте до минимального интервала."]
]
# Two genuine, character-specific mechanical upgrades in addition to the three forms.
const PERSONAL:=[
	[["Стойкий щит","Встроенный защитный щит Нэмы восстанавливается быстрее: +7% к частоте за ранг. Не ускоряет основную атаку."],["Кулак бастиона","Отбрасывание при взрыве щита: +10 за ранг, до +30."]],
	[["Дальний маршрут","Радиус поиска первой цели цепи Рин: +12 за ранг."],["Перекрёсток","За ранг ещё одна цель цепи и +9 к дальности скачка."]],
	[["Глубина орбиты","Радиус притяжения гравитационного колодца Мары: +5 за ранг."],["Долгая орбита","Длительность колодца: +0,10 с за ранг."]],
	[["Быстрый прилив","Скорость волны Тэйры: +35 за ранг."],["Гребень","Ширина зоны попадания волны: +3 за ранг."]],
	[["Колючий заслон","Импульс ауры отбрасывает врагов: +5 силы толчка за ранг."],["Чернильные путы","Импульс ауры удерживает обычных врагов на +0,04 с за ранг; не действует на элит и каменных стражей."]],
	[["Сцена теней","Радиус приманки Сайи: +9 за ранг."],["Бурные аплодисменты","Радиус взрыва иллюзии: +5 за ранг."]],
	[["Дальний эфир","Радиус звуковой волны Люмы: +8; дальность скана +12 за ранг."],["Широкая частота","С каждым рангом расширяется зона, в которой волна или сканирующий луч задевает врагов."]],
	[["Дальний космос","Дальность луча и поиска цели Веги: +25 за ранг."],["Полярный разрез","Луч задевает врагов ещё на 2 ед. по обе стороны от линии за каждый ранг."]]
]
const LEGENDARY:=[
	["Крепость ночи","Щит взрывается в большем радиусе. Каждая атака ненадолго защищает Нэму от урона."],
	["Белый маршрут","Каждая атака оставляет дополнительный ледяной след из предыдущей позиции."],
	["Чёрная дыра","При каждой атаке Мара стягивает врагов к цели дополнительным импульсом."],
	["Цунами","Каждый удар Тэйры выпускает вдобавок широкую пронзающую волну."],
	["Живой договор","При каждой атаке Эсса проклинает цель и ещё одного врага рядом, если он есть."],
	["Большая сцена","При каждой атаке Сайя оставляет ещё одного двойника. Он отвлекает врагов, а затем взрывается."],
	["Сверхэфир","Каждая атака создаёт второй круг от союзника или дальней цели."],
	["Сверхсветовая","Каждый третий выстрел Веги дополнительно прожигает врагов широким звёздным лучом."]
]
const EXTRA:=[
	["Тройной веер","Добавляет к атаке веер из трёх снарядов. Чем выше ранг, тем чаще срабатывает веер."],
	["Фазовый шаг","Получив удар, героиня мгновенно перемещается от врага и ненадолго получает защиту."],
	["Лунные клинки","Клинки вращаются вокруг героини и задевают врагов на орбите. С рангом растут урон и число клинков, но их не больше трёх."],
	["Счастливый выстрел","Каждый ранг добавляет 7 процентных пунктов к шансу критического удара основной атакой. Предел: 35%. Крит наносит урон ×1,7."],
	["Похититель жизни","Добивай врагов основной атакой или снарядами, чтобы лечиться. Срабатывает не чаще раза в 1,05 с."],
	["Посмертный всплеск","Когда основная атака или снаряд добивает врага, от цели расходится волна урона. Не чаще раза в 0,65 с."],
	["Эхо выстрела","К атаке добавляется самонаводящийся снаряд. Чем выше ранг, тем чаще он вылетает."],
	["Бегущая буря","Каждые 240 ед. пути от героини расходится ударная волна. С рангом растут радиус и урон."],
	["Отчаянный огонь","При здоровье ниже 35% урон основной атаки +12% за ранг."],
	["След из мин","Пока героиня бежит, за ней остаются мины. Каждая взрывается через 0,75 с."]
]
# Shared passives never grant another hero's active attack. Old IDs remain
# stable; each heroine owns a small active pool and two new linked traits.
const SHARED_PASSIVE:=[0,5,6,7,12,13,19,20,24,RADIUS_CARD]
const CLASS_ACTIVE:=[
	[17,18,21],[2,8,17,23],[2,18,21,23],[2,17,23,25],
	[2,8,21,25],[2,17,21,25],[2,8,11,23],[3,4,9,16,22]
]
const TRAITS:=[
	["Крепость щита","Когда щит Нэмы срабатывает, на его месте остаётся бастион. Он отталкивает врагов."],
	["Тепло бастиона","Бастион лечит Нэму и напарницу, пока они стоят внутри."],
	["Ледяной отпечаток","Рин оставляет отпечаток в месте попадания. Через миг от него к Рин проходит ледяной луч."],
	["Иней на следе","Ледяной луч останавливает обычных врагов. Стражей он только ранит."],
	["Якорь притяжения","Мара открывает колодец в месте попадания. Он тянет врагов к центру."],
	["Жатва колодца","Когда колодец исчезает, он наносит урон врагам и притягивает осколки опыта к героиням."],
	["Прибойный след","На бегу Тэйра оставляет за собой водяной след. Враги получают урон, когда его пересекают."],
	["Водяные путы","Водяной след останавливает обычного врага при первом касании. На стражей путы не действуют."],
	["Терновое семя","Добив врага, Эсса оставляет на его месте семя. Из него вырастает шип, который бьёт ближайшую цель."],
	["Наследие терна","От шипа тянется ветка ко второму врагу. Она наносит урон и удерживает обычных врагов на своей линии."],
	["Лисья подмена","На бегу Сайя оставляет приманку. Когда та исчезает сама, призрачная лиса бьёт врага поблизости."],
	["Ускользающая маска","При ударе Сайя может поменяться местами с приманкой. Приманка исчезает, а Сайя на 0,7 с защищена от урона."],
	["Созвучие нот","Попади дважды за 3 с. Если между точками попадания от 35 до 420 ед., звуковая волна ударит по врагам между ними."],
	["Тёплый аккорд","Соединив ноты, Люма лечит напарницу ближе 240 ед. Если Люма одна на ногах, половину лечения получает она сама."],
	["Отложенный свет","Попадание издалека намечает линию. Через миг по ней бьёт звёздный луч Веги."],
	["Перекрестие звёзд","В конце звёздного луча вспыхивает второй, поперёк первого."]
]
static func is_trait(card:int)->bool:return card>=TRAIT_START and card<RADIUS_CARD
# The old per-ability circular radius cards are refunded into ordinary
# reallocatable ranks. Reach and half-width of directional attacks stay separate.
static func retired_radius(card:int,role:int)->bool:
	return (card==14 and role in [2,5,6]) or (card==15 and role==5)
static func radius_scale(r:Array)->float:
	var n:=rnk(r,RADIUS_CARD)
	return minf(8.,1.+.06*mini(10,n)+.18*(sqrt(1.+maxi(0,n-10))-1.))
static func rinn_hops(weapon:int,r:Array)->int:return mini(116,[3,2,4][clampi(weapon,0,2)]+rnk(r,15))
static func rinn_jump_reach(weapon:int,r:Array)->float:return minf(620.,K.radius(1,weapon)+9.*rnk(r,15))
static func radius(p:Dictionary,base:float)->float:return base*radius_scale(p.get("ranks",[]))
static func level_hp(level:int)->float:return 2.*maxi(0,level-1)
static func max_health(role:int,r:Array,level:int)->float:
	return float(H.HEROES[clampi(role,0,7)].hp)+8.*rnk(r,7)+level_hp(level)
static func allowed_for(card:int,role:int)->bool:
	if card<0 or card>=COUNT:return false
	role=clampi(role,0,7)
	if card==RADIUS_CARD:return true
	if retired_radius(card,role):return false
	if is_trait(card):return int((card-TRAIT_START)/2)==role
	return SHARED_PASSIVE.has(card) or card in [14,15,TRANSFORM] or CLASS_ACTIVE[role].has(card)
static func available_cards(role:int)->Array:
	var result:Array=[]
	for card in COUNT:
		if allowed_for(card,role):result.append(card)
	return result
static func class_tag(card:int,role:int)->String:
	if not allowed_for(card,role):return "unavailable"
	if SHARED_PASSIVE.has(card):return "common"
	if card in [14,15]:return "personal"
	return "class"
static func combat_category(card:int)->String:
	if card==-1:return "Основная атака"
	if card==-2 or is_trait(card):return "Доп. способность"
	if card==TRANSFORM:return "Форма"
	if card in [1,2,3,4,8,9,10,11,16,17,18,20,21,22,23,25]:return "Боевая модификация"
	return "Пассивное усиление"
static func category_short(card:int)->String:
	match combat_category(card):
		"Основная атака":return "ОСН. АТАКА"
		"Доп. способность":return "ДОП. УМЕНИЕ"
		"Боевая модификация":return "МОДИФИКАЦИЯ"
		"Форма":return "ФОРМА"
		_:return "ПАССИВНОЕ"
static func is_personal(card:int)->bool:
	return card==14 or card==15 or card==TRANSFORM or is_trait(card)
static func title(card:int,role:int)->String:
	if card==RADIUS_CARD:return "Радиусы"
	if is_trait(card):return str(TRAITS[card-TRAIT_START][0])
	if card==TRANSFORM:return str(LEGENDARY[role][0])
	if is_personal(card):return str(PERSONAL[role][card-PERSONAL_START][0])
	return str(COMMON[card][0]) if card<PERSONAL_START else str(EXTRA[card-16][0])
static func description(card:int,role:int)->String:
	if card==RADIUS_CARD:return "Каждый ранг увеличивает все круговые радиусы нанесения урона, привлечения, лечения и контроля на 6% от базовых. Не влияет на дальность прямых лучей и скорость."
	if is_trait(card):return str(TRAITS[card-TRAIT_START][1])
	if card==TRANSFORM:return str(LEGENDARY[role][1])
	if is_personal(card):return str(PERSONAL[role][card-PERSONAL_START][1])
	return str(COMMON[card][1]) if card<PERSONAL_START else str(EXTRA[card-16][1])
static func cap(card:int,role:int)->int:
	if card==RADIUS_CARD or (card==15 and role==1):return 1000000
	if is_trait(card):return 5 if (card-TRAIT_START)%2==0 else 3
	if card==TRANSFORM:return 1
	if card==13 or (role==0 and card==14):return 1000000
	if card==12:return 1000000
	if card==7:return 12
	if card==15 and role==0:return 3
	if is_personal(card):return 12
	if card>=16:return [3,5,5,5,8,8,3,8,5,8][card-16]
	return 1000000
static func grant(card:int,role:int,rank:int,rarity:int)->int:
	if not allowed_for(card,role):return 0
	return mini(clampi(rarity,0,3)+1,maxi(0,cap(card,role)-rank))
static func rarity_for_roll(roll:int)->int:
	var index:=clampi(roll,0,99)
	var limit:=0
	for i in WEIGHTS.size():
		limit+=WEIGHTS[i]
		if index<limit:return i
	return 3
static func roll_rarity(rng:RandomNumberGenerator)->int:
	return rarity_for_roll(rng.randi_range(0,99))

# R6: real derived statistics used by the simulation and the visible cards.
# Existing append-only card IDs and ranks remain compatible with R5 checkpoints.
const H=preload("res://src/heroes.gd")
const K=preload("res://src/loadouts.gd")
const SYNERGIES=[
	{"name":"Сердце роя","a":1,"b":10,"need":3,"effect":"Самонаводящийся снаряд лечит на 1 больше за попадание. Не чаще раза в 0,95 с."},
	{"name":"Лунная опека","a":7,"b":18,"need":3,"effect":"Клинки лечат 0,65 здоровья за попадание, не чаще раза в 0,85 с."},
	{"name":"Грозовой прилив","a":2,"b":23,"need":3,"effect":"Бегущая волна притягивает осколки в радиусе 180."},
	{"name":"Созвучие","a":0,"b":13,"need":3,"effect":"Основная атака наносит ещё +20% урона."},
	{"name":"После свечи","a":20,"b":21,"need":3,"effect":"Радиус волны после убийства увеличен ещё на 18."},
	{"name":"Последний свет","a":17,"b":24,"need":3,"effect":"Если осталось меньше 35% здоровья, защита после фазового шага длится 1,15 с вместо 0,85."},
	{"name":"Созвездие игл","a":4,"b":9,"need":3,"effect":"Каждая четвёртая атака выпускает иглу, которая пробивает на одного врага больше."}
]
static func rnk(r:Array,i:int)->int:
	return maxi(0,int(r[i])) if i>=0 and i<r.size() else 0
static func linked(r:Array,id:int)->bool:
	var s:Dictionary=SYNERGIES[id]
	return rnk(r,int(s.a))>=int(s.need) and rnk(r,int(s.b))>=int(s.need)
static func synergies(p:Dictionary)->Array:
	var r:Array=p.get("ranks",[])
	var result:Array=[]
	for i in SYNERGIES.size():
		var s:Dictionary=SYNERGIES[i]
		if not allowed_for(int(s.a),int(p.get("role",0))) or not allowed_for(int(s.b),int(p.get("role",0))):continue
		var item:=s.duplicate()
		item["active"]=linked(r,i)
		item["requirements"]="%s %d/%d + %s %d/%d"%[readable_name(int(s.a),int(p.get("role",0))),mini(rnk(r,int(s.a)),int(s.need)),int(s.need),readable_name(int(s.b),int(p.get("role",0))),mini(rnk(r,int(s.b)),int(s.need)),int(s.need)]
		result.append(item)
	return result
static func eligible(card:int,p:Dictionary)->bool:
	var r:Array=p.get("ranks",[])
	var role:int=int(p.get("role",0))
	if not allowed_for(card,role) or rnk(r,card)>=cap(card,role):return false
	# No cards with completely saturated gameplay parameters.
	if card in [RADIUS_CARD,13] or (role==1 and card==15):
		var after:=r.duplicate()
		while after.size()<COUNT:after.append(0)
		after[card]=rnk(r,card)+1
		var kit:=int(p.get("weapon",0));var mask:=int(p.get("form_mask",0))
		if card==RADIUS_CARD and is_equal_approx(radius_scale(r),radius_scale(after)):return false
		if role==1 and card==15 and rinn_hops(kit,r)==rinn_hops(kit,after) and is_equal_approx(rinn_jump_reach(kit,r),rinn_jump_reach(kit,after)):return false
		if card==13 and is_equal_approx(signature_cycle(role,kit,mask,r),signature_cycle(role,kit,mask,after)):return false
	if card==5:
		var timed:=false
		for active_card in [1,2,3,4]:
			if allowed_for(active_card,role) and rnk(r,active_card)>0:timed=true;break
		if not timed or is_equal_approx(cadence(r),1.+(1.-exp(-float(rnk(r,5)+1)*.19))*1.15):return false
	if role==0 and card==14 and is_equal_approx(guard_cycle(r),guard_cycle_for_rank(rnk(r,14)+1)):return false
	if card==12 and is_equal_approx(damage_reduction(r),reduction_for_rank(rnk(r,12)+1)):return false
	if is_trait(card) and (card-TRAIT_START)%2==1 and rnk(r,card-1)<=0:return false
	# No lifeless healing card before any known homing source. Existing
	# owners may still strengthen a migrated R5 rank and grow the relevant branch.
	if card==10 and rnk(r,10)==0 and rnk(r,1)==0 and rnk(r,22)==0 and K.projectile(role,int(p.get("weapon",0)))!=1:return false
	return true
static func linked_offers(p:Dictionary)->Array:
	var r:Array=p.get("ranks",[])
	var result:Array=[]
	for s in SYNERGIES:
		var a:int=int(s.a)
		var b:int=int(s.b)
		var need:int=int(s.need)
		if rnk(r,a)>0 and rnk(r,b)<need and eligible(b,p) and not result.has(b):result.append(b)
		if rnk(r,b)>0 and rnk(r,a)<need and eligible(a,p) and not result.has(a):result.append(a)
	return result
static func primary_power(level:int,r:Array)->float:
	return 12.+float(level)*.23+float(mini(7,rnk(r,0)))*2.2+float(maxi(0,rnk(r,0)-7))*.85
static func cadence(r:Array)->float:
	return 1.+(1.-exp(-float(rnk(r,5))*.19))*1.15
static func hero_speed(role:int,r:Array)->float:
	return float(H.HEROES[clampi(role,0,7)].speed)+45.*(1.-exp(-rnk(r,6)*.2))
static func regen(r:Array)->float:
	return .16+float(rnk(r,7))*.075
static func pickup_radius(role:int,r:Array)->float:
	return float(H.HEROES[clampi(role,0,7)].magnet)+minf(200.,float(rnk(r,6))*12.)
static func signature_strength(level:int,r:Array)->float:
	return (14.+float(level)*.30+float(mini(7,rnk(r,0)))*1.8+float(maxi(0,rnk(r,0)-7))*.55)*(1.20 if linked(r,3) else 1.)
static func reduction_for_rank(n:int)->float:return .32*float(maxi(0,n))/(8.+float(maxi(0,n)))
static func damage_reduction(r:Array)->float:return reduction_for_rank(rnk(r,12))
static func guard_cycle_for_rank(n:int)->float:return maxf(.4,5.8/(1.+.07*maxi(0,n)))
static func guard_cycle(r:Array)->float:return guard_cycle_for_rank(rnk(r,14))
static func essa_push(r:Array)->float:return 5.*rnk(r,14)
static func essa_root(r:Array)->float:return .04*rnk(r,15)

# Convert old overlapping offense bonuses to the canonical damage/frequency ranks.
# Round upwards at the loaded level, retaining all prior DPS rather than
# awarding the unrelated new defensive/control effects for legacy ranks.
static func migrate_attack_ranks(r:Array,role:int,level:int)->Dictionary:
	var old:=r.duplicate();var retired:Dictionary={}
	var old_extra:=12.+float(level)*.23+float(mini(7,rnk(old,0)))*2.2+float(maxi(0,rnk(old,0)-7))*.85+float(rnk(old,5))*.90
	var old_main:float=(14.+float(level)*.30+float(mini(7,rnk(old,0)))*1.8+float(maxi(0,rnk(old,0)-7))*.55+float(rnk(old,5))*.65)*(1.+.06*rnk(old,12))*(1.20 if rnk(old,12)>=3 and rnk(old,13)>=3 else 1.)
	if role==4:
		old_main*=1.+.045*rnk(old,14)
		r[13]=maxi(rnk(r,13),ceili(((1.+.07*rnk(old,13))*(1.+.025*rnk(old,15))-1.)/.07-.00001))
	for card in ([12,14,15] if role==4 else [12]):
		if rnk(r,card)>0:retired[card]=rnk(r,card);r[card]=0
	# Invert the monotonic piecewise damage curve by binary search (no rank loop).
	var lo:=rnk(r,0);var hi:=maxi(maxi(1000000,lo),ceili(old_main/.55+old_extra/.85))
	while lo<hi:
		var mid:=lo+(hi-lo)/2;r[0]=mid
		if signature_strength(level,r)+.0001>=old_main and primary_power(level,r)+.0001>=old_extra:hi=mid
		else:lo=mid+1
	r[0]=lo
	return retired
static func kill_heal(rank:int)->float:return .7+.35*rank if rank>0 else 0.
static func homing_heal(r:Array)->float:return (.7+.25*rnk(r,10)+(1. if linked(r,0) else 0.)) if rnk(r,10)>0 else 0.
static func homing_heal_period(r:Array)->float:return .95 if linked(r,0) else 1.15
static func signature_frequency(r:Array)->float:
	return 1.+.07*rnk(r,13)
static func signature_base(role:int,weapon:int,form_mask:int)->float:
	return K.interval(role,weapon)*(.72 if role==7 and form_mask&4 else 1.)
static func signature_cycle(role:int,weapon:int,form_mask:int,r:Array)->float:
	var cycle:=signature_base(role,weapon,form_mask)/signature_frequency(r)
	var minimum:=.40
	match role:
		2:minimum=K.duration(role,weapon)+.10*rnk(r,15)+.20
		3:minimum=K.reach(role,weapon)*2./maxf(1.,[450.,560.,390.][weapon]+35.*rnk(r,14))+.10
		4:minimum=.48
		5:minimum=K.duration(role,weapon)+.12
		6:minimum=(1.1 if form_mask&4 else K.duration(role,weapon))+(.24 if form_mask&1 else 0.)+.10
		7:minimum=K.duration(role,weapon)+.20
	return maxf(minimum,cycle)
# Normal main-attack damage is a concrete per-event figure, not aggregate
# DPS. Multi-hit kits have explicit event counts and conditional/critical
# modifiers; use the same hero+kit with rank 0 / level 1 as the denominator.
static func _primary_event(base:float,role:int,weapon:int,count:int)->Dictionary:
	var mode:=K.mode_for(role,weapon)
	var unit:=base*K.power(role,weapon)
	var group:=unit*(1.+.32*(count-1))
	match mode:
		"pierce","orb":return {"damage":unit,"count":count,"label":"за снаряд","count_label":"снарядов"}
		"satellites":return {"damage":unit,"count":mini(5,count+1),"label":"за спутник","count_label":"спутников"}
		"mirror":return {"damage":group*.7,"count":2,"label":"за снаряд","count_label":"снаряда"}
		"twin":return {"damage":group,"count":2,"label":"за снаряд","count_label":"снаряда"}
		"supernova":return {"damage":group,"count":1,"label":"за сгусток","count_label":"сгусток"}
		"curse":return {"damage":group*.4,"count":1,"label":"за удар проклятия","count_label":"цель"}
		"duet":return {"damage":group*.72,"count":2,"label":"за свой импульс","count_label":"импульса","secondary_damage":group*.82}
		"chain","root_chain":return {"damage":group,"count":1,"label":"по первой цели","count_label":"цепь"}
		"decoy":return {"damage":group,"count":1,"label":"за взрыв","count_label":"приманка"}
		_:return {"damage":group,"count":1,"label":"за удар","count_label":"удар"}

static func build_stats(p:Dictionary,level:int=1)->Dictionary:
	var role:=clampi(int(p.get("role",0)),0,7)
	var weapon:=clampi(int(p.get("weapon",0)),0,2)
	var r:Array=p.get("ranks",[])
	var c:=cadence(r)
	var form_mask:int=int(p.get("form_mask",0))
	var base:=signature_strength(level,r)
	var mode:=K.mode_for(role,weapon)
	var factor:float=[1.32,1.15,.17,1.12,1.,2.2,1.50,2.65][role]
	var event:Dictionary={"damage":base*K.power(role,weapon)*factor,"count":1,"label":["за волну","по первой цели","за тик колодца","за проход","за импульс ауры","за взрыв","за кольцо","за луч"][role],"count_label":"удар"}
	var base_factor:float=1. if role==4 else factor
	var base_event:Dictionary={"damage":signature_strength(1,[])*K.power(role,weapon)*base_factor,"count":1}
	var level_event:Dictionary={"damage":signature_strength(level,[])*K.power(role,weapon)*base_factor}
	var normal_damage:=float(event.damage)
	var baseline:=float(base_event.damage)
	# Sum only the deterministic emitted events; a chain, curse or area
	# may hit more/less targets, so this is not promised actual DPS.
	var nominal_total:=normal_damage*int(event.count) if mode!="duet" else normal_damage+float(event.secondary_damage)
	var baseline_total:=baseline*int(base_event.count) if mode!="duet" else baseline+float(base_event.secondary_damage)
	var maxhp:=float(p.get("maxhp",max_health(role,r,level)))
	var hp:=float(p.get("hp",maxhp))
	var condition:float=12.*rnk(r,24) if hp<maxhp*.35 else 0.
	var reach:=K.reach(role,weapon)
	var effect_reach:=reach+(35. if role==0 and mode=="cone" and rnk(r,26)>0 else (40. if role==0 and mode=="pulse" and rnk(r,26)>0 else 0.))
	var radii:Dictionary={"pickup":pickup_radius(role,r)}
	if mode in ["pulse","ward","gravity","decoy"]:radii["primary"]=K.radius(role,weapon)
	match role:
		0:radii["signature"]=K.radius(role,weapon)
		2:
			radii["signature"]=K.radius(role,weapon)+5.*rnk(r,14)
			if form_mask&2:radii["signature_secondary"]=K.radius(role,weapon)+12.+5.*rnk(r,14)
		4:
			radii["signature"]=K.radius(role,weapon)
			if form_mask&1:radii["signature_secondary"]=K.radius(role,weapon)+35.
		5:radii["signature"]=K.radius(role,weapon)+5.*rnk(r,15)
		6:
			if not form_mask&4:radii["signature"]=K.radius(role,weapon)+8.*rnk(r,14)
		7:
			if form_mask&1:radii["signature_secondary"]=65.
	if rnk(r,2)>0:radii["pulse"]=115.+minf(125.,9.*rnk(r,2))
	if rnk(r,3)>0 or mode in ["orb","supernova"]:radii["orb_burst"]=92.
	if rnk(r,8)>0:radii["chain"]=95.
	if rnk(r,18)>0:radii["orbit_path"]=54.;radii["orbit_hit"]=22.
	if rnk(r,21)>0:radii["kill_burst"]=43.+5.*rnk(r,21)+(18. if linked(r,4) else 0.)
	if rnk(r,23)>0:radii["movement_pulse"]=68.+5.*rnk(r,23)
	if rnk(r,25)>0:radii["mine"]=48.+4.*rnk(r,25)
	if linked(r,2):radii["movement_link_pickup"]=180.
	for key in radii.keys():
		if key not in ["pickup"]:radii[key]=radius(p,float(radii[key]))
	var details:Array[String]=[]
	for card in [14,15]:
		if not allowed_for(card,role) or (role==0 and card==14):continue
		var metric:=personal_metric(role,card,rnk(r,card),form_mask,rnk(r,26)>0,weapon)
		details.append("%s: %s%s"%[str(metric[0]),str(snappedf(float(metric[1]),.01)),str(metric[2])])
	if role==1:details.append("Целей цепи: %d"%rinn_hops(weapon,r))
	details.append("Все круговые радиусы: +%.0f%%"%(100.*(radius_scale(r)-1.)))
	return {"base_damage":base,"attack_damage":normal_damage,"base_kit_damage":baseline,"damage_bonus_pct":100.*(normal_damage/baseline-1.),"damage_bonus_rank_pct":100.*(normal_damage/float(level_event.damage)-1.),"attack_nominal_total":nominal_total,"damage_total_bonus_pct":100.*(nominal_total/baseline_total-1.),"conditional_damage_bonus_pct":condition,"damage_with_condition":normal_damage*(1.+condition*.01),"secondary_damage":float(event.get("secondary_damage",0.)),"attack_damage_label":event.label,"attack_count":event.count,"attack_count_label":event.count_label,"attack_mode":mode,"attack_interval":signature_cycle(role,weapon,form_mask,r),"reload":signature_cycle(role,weapon,form_mask,r),"charges":K.clip(role,weapon),"reach":reach,"effect_reach":effect_reach,"speed":hero_speed(role,r),"speed_bonus_pct":100.*(hero_speed(role,r)/float(H.HEROES[role].speed)-1.),"magnet":pickup_radius(role,r),"hp":hp,"maxhp":maxhp,"regen":regen(r),"crit":minf(.35,.07*rnk(r,19)),"crit_multiplier":1.7,"radius_bonus_pct":100.*(radius_scale(r)-1.),"damage_reduction":damage_reduction(r),"signature_strength":signature_strength(level,r)*K.power(role,weapon),"signature_bonus_pct":100.*(signature_strength(level,r)/signature_strength(1,[])-1.),"signature_cd":signature_cycle(role,weapon,form_mask,r),"signature_details":details,"radii":radii,"ability_name":H.ability_name(role),"ability_description":signature_description(p,level),"weapon_name":K.name_for(role,weapon),"active_synergies":synergies(p)}

static func pair(a:float,b:float,suffix:String="",places:int=1)->String:
	var f: String="%.2f" if places==2 else ("%.0f" if places==0 else "%.1f")
	return (f%a)+" → "+(f%b)+suffix
# Main card label says what the upgrade does. The original evocative title
# remains for flavor/search/save compatibility.
static func readable_name(card:int,role:int)->String:
	if card==RADIUS_CARD:return "Радиусы"
	if card>=TRANSFORM and card<RADIUS_CARD:return title(card,role) if card==TRANSFORM else ["Бастион после щита","Лечение в бастионе","Ледяной луч к Рин","Заморозка ледяным лучом","Колодец в точке попадания","Взрыв колодца и сбор опыта","Водяной след на бегу","Остановка водяным следом","Терновый шип за убийство","Вторая ветвь с захватом","Лисья приманка на бегу","Подмена при ударе","Волна между попаданиями","Лечение парой нот","Луч за дальнее попадание","Поперечный звёздный луч"][card-TRAIT_START]
	if card==14 or card==15:
		return [
			["Восстановление щита","Отбрасывание щита"],
			["Дальность поиска цепи","Дальность скачка цепи"],
			["Радиус колодца","Длительность колодца"],
			["Скорость волны","Ширина волны"],
			["Отбрасывание ауры","Удержание аурой"],
			["Радиус приманки","Радиус взрыва иллюзии"],
			["Дальность звуковой волны","Ширина звуковой волны"],
			["Дальность звёздного луча","Ширина звёздного луча"]
		][clampi(role,0,7)][card-14]
	return ["Усиление основной атаки","Самонаводящийся рой","Круговой импульс","Взрывная звезда","Пробивающий след","Темп боевых модификаций","Скорость и сбор","Здоровье и восстановление","Цепной разряд","Пробивающий четвёртый выстрел","Лечение от роя","Магнитный импульс","Снижение получаемого урона","Частота основной атаки","","","Дополнительный веер","Защитный фазовый шаг","Орбитальные клинки","Шанс критического удара","Лечение за убийство","Волна после убийства","Самонаводящееся эхо","Импульс на бегу","Урон при низком здоровье","Взрывной след","Новая форма основной атаки"][card] if card>=0 and card<COUNT else ""
static func trait_summary(card:int,rank:int,p:Dictionary={},level:int=1)->String:
	if rank<=0:return "Не приобретено"
	var r:Array=p.get("ranks",[])
	var power:=primary_power(level,r)
	match card:
		27:return "Радиус %d, длительность %.1f с. Урон %.1f раз в 0,40 с."%[int(72+8*rank),2.2+.22*rank,power*(.10+.035*rank)]
		28:return "Бастион лечит на %.2f раз в 0,80 с."%(.4+.26*rank)
		29:return "Луч бьёт через 0,65 с. Урон: %.1f. Метка доступна раз в %.1f с."%[power*(.48+.12*rank),3.7-.28*rank]
		30:return "Задетый лучом враг замирает на %.2f с."%(.28+.14*rank)
		31:return "Радиус %d. Притягивает %.1f с, перезарядка %.1f с."%[int(78+9*rank),1.7+.24*rank,4.2-.25*rank]
		32:return "Радиус сбора осколков: %d. Урон при исчезновении колодца: %.1f."%[int(135+20*rank),power*(.35+.14*rank)]
		33:return "Каждые 210 ед. пути. По %.0f в стороны от следа; урон %.1f."%[18.+3.*rank,power*(.46+.12*rank)]
		34:return "При касании следа враг замирает на %.2f с."%(.26+.12*rank)
		35:return "Росток через 0,65 с; радиус %d, урон %.1f. Интервал: 2,8 с."%[int(140+15*rank),power*(.62+.16*rank)]
		36:return "Дальность второй ветки: %d. Она удерживает врага %.2f с."%[int(115+12*rank),.36+.14*rank]
		37:return "Приманка раз в 240 ед. пути. Живёт %.1f с. Урон лисы: %.1f."%[1.45+.16*rank,power*(.50+.13*rank)]
		38:return "Дальность подмены: %d. Приём доступен раз в %.1f с."%[int(130+20*rank),10.-1.5*rank]
		39:return "Ноты за 3 с. По %.0f в стороны от линии; урон %.1f, откат %.1f с."%[13.+2.*rank,power*(.48+.13*rank),3.7-.25*rank]
		40:return "Лечение напарницы: %.1f. Без напарницы на ногах — половина себе."%(.7+.4*rank)
		41:return "Цель от 215 ед. Луч через 0,75 с: урон %.1f, откат %.1f с."%[power*(.65+.15*rank),4.6-.28*rank]
		42:return "Длина поперечного луча: %.0f. Урон: %.1f."%[2.*(45.+12.*rank),power*(.34+.13*rank)]
	return ""

# Mechanics-first, concrete descriptions. Numeric values are derived from the
# same rank curves as combat, rather than a second hardcoded set of stats.
static func signature_description(p:Dictionary,level:int=1)->String:
	var role:=clampi(int(p.get("role",0)),0,7)
	var arm:=clampi(int(p.get("weapon",0)),0,2)
	var r:Array=p.get("ranks",[])
	var a:=rnk(r,14);var b:=rnk(r,15)
	var form_mask:=int(p.get("form_mask",0))
	var cd:=signature_cycle(role,arm,form_mask,r)
	var strength:=signature_strength(level,r)*K.power(role,arm)
	var reach:=K.reach(role,arm);var radius:=K.radius(role,arm);var duration:=K.duration(role,arm)
	var body:=""
	match role:
		0:body="Нэма выпускает волну вокруг себя: %.1f урона всем врагам в радиусе %.0f ед. и отбрасывание. Отдельный щит блокирует один удар и взрывается; восстанавливается за %.2f с."%[strength*1.32,radius_scale(r)*radius,guard_cycle(r)]
		1:body="Рин поражает первую цель в пределах %.0f ед. на %.1f урона. Цепь скачет ещё по %d врагам в радиусе %.0f ед. от предыдущей цели, нанося по %.1f урона."%[reach+12.*a,strength*1.15,rinn_hops(arm,r)-1,rinn_jump_reach(arm,r),strength*.76]
		2:body="Мара создаёт у цели в пределах %.0f ед. колодец радиусом %.0f ед. на %.2f с. При появлении наносит %.1f урона, затем стягивает врагов и бьёт по %.1f каждые 0,20 с."%[reach,radius_scale(r)*(radius+5.*a),duration+.1*b,strength*(.48 if form_mask&4 else .92),strength*.17]
		3:body="Тэйра пускает волну на %.0f ед. и возвращает её к себе. Скорость %.0f ед./с, зона попадания ±%.0f ед. Урон при движении вперёд %.1f, на обратном пути %.1f. Одного врага задевает один раз за проход."%[reach,[450.,560.,390.][arm]+35.*a,radius+3.*b,strength*1.12*(.72 if form_mask&1 else 1.),strength*.93*(.72 if form_mask&1 else 1.)]
		4:body="Эсса окружена терновой аурой радиусом %.0f ед. Каждый импульс наносит %.1f урона всем врагам в круге. Эффект следует за Эссой, не требует выбора цели."%[radius_scale(r)*radius,strength]
		5:body="Сайя создаёт двойника у группы врагов в пределах %.0f ед. Он %.2f с отвлекает обычных врагов в радиусе %.0f ед., затем взрывается: %.1f урона в радиусе %.0f ед. Элиты не идут на приманку."%[reach,duration,radius_scale(r)*(148.+9.*a),strength*2.2,radius_scale(r)*(radius+5.*b)]
		6:
			if form_mask&4:body="Люма за 1,10 с проводит сканирующим лучом по сектору. Дальность %.0f ед., полуширина %.1f ед., %.1f урона каждому задетому врагу один раз."%[reach*1.6+12.*a,17.+2.5*b,strength*1.5]
			else:body="Люма выпускает расширяющееся от себя кольцо на %.2f с. Волна движется вместе с ней, достигает %.0f ед. и наносит %.1f урона каждому врагу однажды за проход."%[duration,radius_scale(r)*(radius+8.*a),strength*1.5]
		7:body="Вега заряжает выстрел %.2f с и выпускает звёздный луч длиной %.0f ед. Луч задевает всех врагов в пределах ±%.0f ед. от линии, нанося каждому %.1f урона."%[duration,reach+25.*a,radius+2.*b,strength*2.65]
	body+=" Минимальный интервал применения: %.2f с."%cd
	for i in 3:
		if form_mask&(1<<i):body+=" Форма «%s»: %s"%[H.HEROES[role].forms[i].name,H.HEROES[role].forms[i].description]
	return body

static func mechanic(card:int,role:int,rank:int,p:Dictionary={},level:int=1)->String:
	var r:Array=p.get("ranks",[]).duplicate()
	while r.size()<COUNT:r.append(0)
	var n:=maxi(1,rank);r[card]=n
	var power:=primary_power(level,r);var pace:=cadence(r)
	var scale:=radius_scale(r)
	match card:
		1:return "Не чаще раза в %.2f с выпускает %d самонаводящихся снаряда по %.1f базового урона каждый."%[1.6/pace,mini(3,n),power*.85+2.*n]
		2:return "Каждые %.2f с выпускает круговой импульс: %.1f урона всем врагам в радиусе %.0f ед. Требуется доступная цель при автоатаке."%[3./pace,power+2.*n,(115.+minf(125.,9.*n))*scale]
		3:return "Раз в %.2f с выпускает звезду: %.1f урона при попадании, затем взрыв радиусом %.0f ед. на %.1f урона."%[2.4/pace,power+3.*n,92.*scale,(power+3.*n)*.75]
		4:return "Раз в %.2f с выпускает пронзающий снаряд на %.1f урона за попадание. Он проходит через врагов."%[1.8/pace,power+3.*n]
		8:return "При попадании невзрывной атакой с шансом %.1f%% возникает разряд по другому врагу ближе 95 ед. Урон: %.0f%% от попадания."%[(.18+.28*(1.-exp(-.15*n)))*100.,(.52+.08*n)*100.]
		9:return "Каждая 4-я основная атака выпускает дополнительный пробивающий снаряд на %.1f базового урона."%(power*(1.35+.095*n))
		10:return "Попадание самонаводящимся снарядом восстанавливает %.2f здоровья. Внутренний откат: %.2f с."%[homing_heal(r),homing_heal_period(r)]
		11:return "Раз в %.2f с все осколки опыта летят к героиням. При сборе Люма выпускает импульс: %.1f урона в радиусе 96 ед."%[maxf(5.,14./(1.+n*.17)),7.+3.*n]
		16:return "Каждая %d-я основная атака выпускает 3 дополнительных снаряда веером, каждый наносит %.1f базового урона."%[maxi(2,5-n),power*.58]
		17:return "При получении урона мгновенно перемещается на %.0f ед. от источника удара. Защита минимум 0,85 с. Внутренний откат %.1f с."%[50.+25.*n,8.-.6*n]
		18:return "%d клинка вращаются на расстоянии %.0f ед. от героини. Каждый задевает врагов в радиусе %.0f ед., наносит %.1f урона; проверка раз в 0,22 с."%[mini(3,n),54.*scale,22.*scale,power*(.32+.08*n)]
		20:return "При добивании врага основной атакой или снарядом восстанавливает %.2f здоровья. Срабатывает не чаще раза в 1,05 с."%kill_heal(n)
		21:return "При добивании врага от него расходится волна: %.0f%% урона добивающего удара в радиусе %.0f ед. Внутренний откат 0,65 с."%[(.40+.10*n)*100.,(43.+5.*n+(18. if linked(r,4) else 0.))*scale]
		22:return "Каждая %d-я основная атака дополнительно выпускает самонаводящийся снаряд, наносящий %.1f базового урона."%[maxi(3,6-n),power*.78]
		23:return "Каждые пройденные 240 ед. от героини расходится ударная волна: %.1f урона всем врагам в радиусе %.0f ед."%[power*(.55+.10*n),(68.+5.*n)*scale]
		25:return "Во время движения оставляет взрывной заряд не чаще раза в 3,60 с. Через 0,75 с он взрывается: %.1f урона всем врагам в радиусе %.0f ед."%[power*(.65+.13*n),(48.+4.*n)*scale]
		27:return "Когда щит Нэмы блокирует удар, создаётся бастион на %.2f с. Каждые 0,40 с отталкивает и наносит %.1f урона врагам в радиусе %.0f ед."%[2.2+.22*n,power*(.10+.035*n),(72.+8.*n)*scale]
		28:return "Пока Нэма или союзница находится внутри бастиона, каждые 0,80 с восстанавливается %.2f здоровья."%(.4+.26*n)
		29:return "При попадании Рин оставляет ледяную метку. Через 0,65 с от неё до Рин проходит луч на %.1f урона. Откат %.2f с."%[power*(.48+.12*n),3.7-.28*n]
		30:return "Ледяной луч от метки Рин останавливает обычных врагов на %.2f с; элитам наносит урон без остановки."%(.28+.14*n)
		31:return "При попадании Мара создаёт колодец радиусом %.0f ед. на %.2f с. Каждые 0,15 с притягивает врагов; откат %.2f с."%[(78.+9.*n)*scale,1.7+.24*n,4.2-.25*n]
		32:return "При исчезновении колодца Мары он притягивает осколки опыта в радиусе %.0f ед. и взрывается на %.1f урона в радиусе колодца."%[135.+20.*n,power*(.35+.14*n)]
		33:return "Каждые пройденные 210 ед. Тэйра оставляет водяной след на 1 с. Враг, пересёкший его в пределах ±%.0f ед., получает %.1f урона один раз."%[18.+3.*n,power*(.46+.12*n)]
		34:return "Первое касание водяного следа Тэйры останавливает обычного врага на %.2f с. Элиты не останавливаются."%(.26+.12*n)
		35:return "При убийстве Эсса оставляет семя. Через 0,65 с оно выпускает шип к ближайшему врагу в радиусе %.0f ед.: %.1f урона. Откат 2,80 с."%[140.+15.*n,power*(.62+.16*n)]
		36:return "После шипа семени Эссы появляется вторая ветка к цели в радиусе %.0f ед.: %.1f урона и остановка обычных врагов на %.2f с."%[115.+12.*n,power*(.30+.09*n),.36+.14*n]
		37:return "Каждые пройденные 240 ед. Сайя оставляет лисью приманку на %.2f с (одну одновременно). Манит врагов в радиусе %.0f ед. При исчезновении лиса атакует ближайшего врага в радиусе %.0f ед. на %.1f урона."%[1.45+.16*n,(148.+9.*rnk(r,14))*scale,220.*scale,power*(.50+.13*n)]
		38:return "При получении удара Сайя меняется местами с лисьей приманкой в пределах %.0f ед., предотвращает урон, приманка исчезает. Защита 0,70 с; откат %.2f с."%[130.+20.*n,10.-1.5*n]
		39:return "Два попадания Люмы за 3 с на расстоянии 35–420 ед. друг от друга создают волну между точками: %.1f урона. Откат %.2f с."%[power*(.48+.13*n),3.7-.25*n]
		40:return "При соединении нот Люма лечит союзницу в пределах 240 ед. на %.1f здоровья; если союзницы нет на ногах, себе на %.2f."%[.7+.4*n,(.7+.4*n)*.5]
		41:return "Попадание Веги по врагу на расстоянии от 215 ед. оставляет метку. Через 0,75 с по линии от исходной позиции проходит луч на %.1f урона; откат %.2f с."%[power*(.65+.15*n),4.6-.28*n]
		42:return "В конце отложенного луча Веги возникает поперечный луч длиной %.0f ед., наносящий %.1f урона задетым врагам."%[2.*(45.+12.*n),power*(.34+.13*n)]
	return description(card,role)

# Each metric is a real circular gameplay distance before the common scale.
# Direct beams, ordinary pickup, and fixed-width traces are deliberately absent.
static func radius_parameters(role:int,p:Dictionary)->Array:
	role=clampi(role,0,7)
	var r:Array=p.get("ranks",[])
	var mask:int=int(p.get("form_mask",0))
	var kit:=clampi(int(p.get("weapon",0)),0,2)
	var base:=K.radius(role,kit)
	var main:=H.ability_name(role)
	var forms:Array=H.HEROES[role].forms
	var out:Array=[]
	match role:
		0:
			out.append([main,"радиус волны/щита",base])
			if mask&1:out.append([forms[0].name,"поиск цели",base+24.])
			if mask&2:out.append([forms[1].name,"радиус волны",base*.78])
		2:
			base+=5.*rnk(r,14)
			out.append([main,"радиус колодца",base])
			if mask&1:
				out.append([forms[0].name,"орбита",base*.62]);out.append([forms[0].name,"радиус удара",25.])
			if mask&2:out.append([forms[1].name,"радиус взрыва",base+12.])
		4:
			out.append([main,"радиус ауры",base])
			if mask&1:out.append([forms[0].name,"внешний радиус",base+35.])
		5:
			out.append([main,"радиус приманки",148.+9.*rnk(r,14)])
			out.append([main,"радиус взрыва",base+5.*rnk(r,15)])
			if mask&1:out.append([forms[0].name,"радиус захвата",74.])
			if mask&2:out.append([forms[1].name,"поиск цели",270.])
		6:
			if not (mask&4):out.append([main,"радиус кольца",base+8.*rnk(r,14)])
		7:
			if mask&1:out.append([str(forms[0].name)+" (взрыв)","радиус",65.])
	for id in [2,3,8,11,18,21,23,25]:
		var n:=rnk(r,id)
		if n<=0 or not allowed_for(id,role):continue
		var name:=title(id,role)
		match id:
			2:out.append([name,"радиус",115.+minf(125.,9.*n)])
			3:out.append([name,"радиус взрыва",92.])
			8:out.append([name,"поиск цели",95.])
			11:out.append([name,"радиус импульса",96.])
			18:out.append([name,"орбита",54.]);out.append([name,"радиус удара",22.])
			21:out.append([name,"радиус",43.+5.*n+(18. if linked(r,4) else 0.)])
			23:out.append([name,"радиус",68.+5.*n])
			25:out.append([name,"радиус взрыва",48.+4.*n])
	if role==0 and rnk(r,27)>0:
		out.append([title(27,role),"радиус бастиона",72.+8.*rnk(r,27)])
		if rnk(r,28)>0:out.append([title(28,role),"радиус лечения",72.+8.*rnk(r,27)])
	if role==2 and rnk(r,31)>0:
		out.append([title(31,role),"радиус притяжения",78.+9.*rnk(r,31)])
		if rnk(r,32)>0:
			out.append([title(32,role),"радиус взрыва",78.+9.*rnk(r,31)])
			out.append([title(32,role),"радиус сбора",135.+20.*rnk(r,32)])
	if role==4 and rnk(r,35)>0:
		out.append([title(35,role),"поиск цели",140.+15.*rnk(r,35)])
		if rnk(r,36)>0:out.append([title(36,role),"поиск цели",115.+12.*rnk(r,36)])
	if role==5 and rnk(r,37)>0:
		out.append([title(37,role),"радиус приманки",148.+9.*rnk(r,14)])
		out.append([title(37,role),"поиск цели",220.])
	if linked(r,2) and allowed_for(2,role) and allowed_for(23,role):out.append([SYNERGIES[2].name,"радиус сбора",180.])
	return out

static func radius_targets(role:int,p:Dictionary)->PackedStringArray:
	var out:=PackedStringArray()
	for item in radius_parameters(role,p):
		if not out.has(str(item[0])):out.append(str(item[0]))
	return out

static func _impact_number(value:float,places:int)->String:
	var result:=(("%.2f" if places==2 else "%.1f")%value).replace(".",",")
	while result.ends_with("0"):result=result.left(-1)
	if result.ends_with(","):result=result.left(-1)
	return result
static func _impact_line(lines:PackedStringArray,name:String,param:String,before:float,after:float,unit:String="",places:int=1)->void:
	if is_equal_approx(before,after):return
	lines.append("%s · %s: %s → %s%s"%[name,param,_impact_number(before,places),_impact_number(after,places),unit])

# Damage of independently emitted, owned skills using primary_power. Trigger-
# dependent proc multipliers are unchanged; don't invent a single hit value.
static func _perk_damage(card:int,n:int,power:float)->float:
	match card:
		1:return power*.85+2.*n
		2:return power+2.*n
		3,4:return power+3.*n
		9:return power*(1.35+.095*n)
		16:return power*.58
		18:return power*(.32+.08*n)
		22:return power*.78
		23:return power*(.55+.10*n)
		25:return power*(.65+.13*n)
		27:return power*(.10+.035*n)
		29:return power*(.48+.12*n)
		32:return power*(.35+.14*n)
		33:return power*(.46+.12*n)
		35:return power*(.62+.16*n)
		36:return power*(.30+.09*n)
		37:return power*(.50+.13*n)
		39:return power*(.48+.13*n)
		41:return power*(.65+.15*n)
		42:return power*(.34+.13*n)
	return 0.

static func ability_affected_text(card:int,role:int,p:Dictionary,r:Array,after:Array,level:int)->String:
	if card not in [RADIUS_CARD,0,5,12,13,14,15,19,24]:return ""
	var lines:=PackedStringArray()
	var before_p:=p.duplicate(false);before_p.role=role;before_p.ranks=r
	var after_p:=p.duplicate(false);after_p.role=role;after_p.ranks=after
	if card==RADIUS_CARD:
		for item in radius_parameters(role,before_p):
			_impact_line(lines,str(item[0]),str(item[1]),float(item[2])*radius_scale(r),float(item[2])*radius_scale(after))
	else:
		var name:=H.ability_name(role)
		var kit:=clampi(int(p.get("weapon",0)),0,2)
		var mask:=int(p.get("form_mask",0))
		if card in [0,13]:
			var old_stats:=build_stats(before_p,level);var new_stats:=build_stats(after_p,level)
			var old_hit:=float(old_stats.attack_damage);var new_hit:=float(new_stats.attack_damage)
			_impact_line(lines,name,"урон "+str(old_stats.attack_damage_label),old_hit,new_hit)
			# Proc damage follows the actual triggering attack. Show the typical
			# noncritical main-hit example, not a purported fixed proc value.
			if rnk(r,8)>0 and allowed_for(8,role):
				var factor:=.52+.08*rnk(r,8)
				_impact_line(lines,title(8,role),"урон от осн. удара",old_hit*factor,new_hit*factor)
			if rnk(r,21)>0 and allowed_for(21,role):
				var factor:=.40+.10*rnk(r,21)
				_impact_line(lines,title(21,role),"урон от осн. добивания",old_hit*factor,new_hit*factor)
		if card==13:
			_impact_line(lines,name,"перезарядка",signature_cycle(role,kit,mask,r),signature_cycle(role,kit,mask,after)," с",2)
		if card in [0,5]:
			for id in [1,2,3,4,9,16,18,22,23,25,27,29,32,33,35,36,37,39,41,42]:
				var n:=rnk(r,id)
				if n<=0 or not allowed_for(id,role):continue
				_impact_line(lines,title(id,role),"урон",_perk_damage(id,n,primary_power(level,r)),_perk_damage(id,n,primary_power(level,after)))
				if card==5 and id in [1,2,3,4]:
					var interval:float=[1.6,3.,2.4,1.8][id-1]
					_impact_line(lines,title(id,role),"перезарядка",interval/cadence(r),interval/cadence(after)," с",2)
		if card==12:_impact_line(lines,"Закалка","снижение входящего урона",100.*damage_reduction(r),100.*damage_reduction(after),"%",1)
		if card in [14,15]:
			var a:=personal_metric(role,card,rnk(r,card),mask,rnk(r,26)>0,kit)
			var b:=personal_metric(role,card,rnk(after,card),mask,rnk(after,26)>0,kit)
			_impact_line(lines,"Защитный щит Нэмы" if role==0 and card==14 else name,str(a[0]).to_lower(),float(a[1]),float(b[1]),str(a[2]),int(a[3]))
			if role==1 and card==15:_impact_line(lines,name,"целей цепи",rinn_hops(kit,r),rinn_hops(kit,after),"",0)
		if card==19:_impact_line(lines,name,"шанс крита",100.*minf(.35,.07*rnk(r,card)),100.*minf(.35,.07*rnk(after,card)),"%")
		if card==24:
			var base:=float(build_stats(before_p,level).attack_damage)
			_impact_line(lines,name,"урон при HP <35%",base*(1.+.12*rnk(r,card)),base*(1.+.12*rnk(after,card)))
	if lines.is_empty():return "Пока нет затронутых активных эффектов." if card==RADIUS_CARD and radius_parameters(role,before_p).is_empty() else "Текущие параметры не изменятся."
	return "Влияет:\n"+"\n".join(lines)

static func presentation(card:int,role:int,rank:int,rarity:int,p:Dictionary={},level:int=1)->Dictionary:
	role=clampi(role,0,7)
	if card<0 or card>=COUNT:return {}
	var r:Array=p.get("ranks",[]).duplicate()
	while r.size()<COUNT:r.append(0)
	r[card]=maxi(0,rank)
	var amount:=grant(card,role,rank,rarity)
	var next:=rank+amount
	var after:Array=r.duplicate()
	after[card]=next
	var label:=readable_name(card,role)
	if is_trait(card):
		var branch:="Автоматически с уровня 9" if (card-TRAIT_START)%2==1 else "Автоматически с уровня 3"
		var dnew:=("Нет → " if rank<=0 else "%d → %d: "%[rank,next])+trait_summary(card,next,p,level)
		return {"name":label,"flavor":title(card,role),"category":combat_category(card),"effect":mechanic(card,role,next,p,level),"delta":dnew,"rank":rank,"after_rank":next,"grant":amount,"cap":cap(card,role),"uncapped":false,"evolution":branch,"synergy":branch}
	var cat:String="Атака"
	var d:String=""
	var effect:=mechanic(card,role,next,p,level)
	var evolution:String=""
	var before_power:=primary_power(level,r)
	var after_power:=primary_power(level,after)
	var bp:=p.duplicate(false);bp.role=role;bp.ranks=r
	var ap:=p.duplicate(false);ap.role=role;ap.ranks=after
	var rs:=radius_scale(r);var ars:=radius_scale(after)
	var before_cd:=signature_cycle(role,int(p.get("weapon",0)),int(p.get("form_mask",0)),r)
	var after_cd:=signature_cycle(role,int(p.get("weapon",0)),int(p.get("form_mask",0)),after)
	match card:
		RADIUS_CARD:
			cat="Область";d="Все круговые радиусы +"+pair(100.*(radius_scale(r)-1.),100.*(radius_scale(after)-1.),"%",0)
			effect="Первые 10 рангов: +6% за ранг; дальше мягкий рост. Только круговые области."

		0:d="Урон основной атаки "+pair(float(build_stats(bp,level).attack_damage),float(build_stats(ap,level).attack_damage))+"; модификации "+pair(before_power,after_power)
		1:d="Снаряды: %d → %d; бонус к урону %d → %d."%[mini(3,rank),mini(3,next),2*rank,2*next]
		2:d="Радиус "+pair((115.+minf(125.,9.*rank))*rs,(115.+minf(125.,9.*next))*ars,"",0)+"; урон "+pair(before_power+2.*rank,after_power+2.*next)
		3,4:d="Урон "+pair(before_power+3.*rank,after_power+3.*next)+"; период "+pair((2.4 if card==3 else 1.8)/cadence(r),(2.4 if card==3 else 1.8)/cadence(after)," с",2)
		5:
			d="Темп боевых модификаций "+pair(cadence(r),cadence(after),"×",2)
		6:cat="Движение";d="Скорость "+pair(hero_speed(role,r),hero_speed(role,after))+"; сбор "+pair(pickup_radius(role,r),pickup_radius(role,after),"",0)
		7:
			cat="Защита"
			var hp:float=float(p.get("maxhp",float(H.HEROES[role].hp)+8.*rank))
			d="Запас здоровья "+pair(hp,hp+8.*amount,"",0)+"; сразу +%d; лечение "%(17*amount)+pair(regen(r),regen(after),"/с",2)
		8:d="Шанс "+pair((.18+.28*(1.-exp(-.15*rank)))*100. if rank>0 else 0.,(.18+.28*(1.-exp(-.15*next)))*100. if next>0 else 0.,"%")+"; множитель "+pair(.52+.08*rank,.52+.08*next,"×",2)
		9:d="Урон пробивающего снаряда "+pair(1.35+.095*rank,1.35+.095*next,"×",2)+" от базовой силы"
		10:
			cat="Защита"
			d="Лечение за попадание "+pair(homing_heal(r),homing_heal(after))+"; период "+pair(homing_heal_period(r),homing_heal_period(after)," с",2)
		11:cat="Поддержка";d="Период сбора "+pair(maxf(5.,14./(1.+rank*.17)),maxf(5.,14./(1.+next*.17))," с")+"; свой импульс "+pair(7.+3.*rank,7.+3.*next,"",0)
		12:cat="Защита";d="Снижение входящего урона "+pair(100.*damage_reduction(r),100.*damage_reduction(after),"%",1)
		13:cat="Основная атака";d="Интервал "+pair(before_cd,after_cd," с",2)
		14,15:
			cat="Личное"
			var a:Array=personal_metric(role,card,rank,int(p.get("form_mask",0)),rnk(r,26)>0,int(p.get("weapon",0)))
			var b:Array=personal_metric(role,card,next,int(p.get("form_mask",0)),rnk(after,26)>0,int(p.get("weapon",0)))
			d=str(a[0])+" "+pair(float(a[1]),float(b[1]),str(a[2]),int(a[3]))
			if role==1 and card==15:d+="; целей "+pair(rinn_hops(int(p.get("weapon",0)),r),rinn_hops(int(p.get("weapon",0)),after),"",0)
		16:d="Веер: "+("нет" if rank==0 else "каждые %d"%maxi(2,5-rank))+" → каждые %d атаки"%maxi(2,5-next)
		17:cat="Защита";d="Шаг "+pair(50.+25.*rank,50.+25.*next,"",0)+"; период "+pair(8.-.6*rank,8.-.6*next," с")
		18:
			cat="Защита"
			d="Клинков %d → %d; урон "%[mini(3,rank),mini(3,next)]+pair(before_power*(.32+.08*rank),after_power*(.32+.08*next))
		19:d="Шанс крита "+pair(minf(.35,.07*rank)*100.,minf(.35,.07*next)*100.,"%",0)+"; ×1,7"
		20:cat="Защита";d="Лечение за убийство "+pair(kill_heal(rank),kill_heal(next))+" здоровья"
		21:d="Радиус "+pair(43.+5.*rank+(18. if linked(r,4) else 0.),43.+5.*next+(18. if linked(after,4) else 0.),"",0)+"; множитель "+pair(.40+.10*rank,.40+.10*next,"×",2)
		22:d="Эхо: "+("нет" if rank==0 else "каждые %d"%maxi(3,6-rank))+" → каждые %d атаки"%maxi(3,6-next)
		23:cat="Движение";d="Радиус "+pair((68.+5.*rank)*rs,(68.+5.*next)*ars,"",0)+"; урон "+pair(before_power*(.55+.10*rank),after_power*(.55+.10*next))
		24:cat="Риск";d="При здоровье ниже 35%: урон +"+pair(12.*rank,12.*next,"%",0)
		25:cat="Движение";d="Радиус "+pair((48.+4.*rank)*rs,(48.+4.*next)*ars,"",0)+"; урон "+pair(before_power*(.65+.13*rank),after_power*(.65+.13*next))
		26:cat="Преображение";d=["Каждая атака даёт защиту на 0,22 с. Радиус взрыва щита +45.","При каждой атаке от прежней позиции Рин проходит ледяной луч.","Каждая атака стягивает врагов к цели и бьёт по ним. Радиус: 128.","Каждая атака выпускает вторую волну. Она бьёт по линии длиной 360.","Каждая атака проклинает цель и ещё одного врага рядом.","При каждой атаке Сайя оставляет взрывного двойника рядом с целью.","Второй импульс бьёт от напарницы, а в соло — от цели. Радиус: 135.","Каждый третий выстрел добавляет пробивающий луч дальностью 760."][role];evolution=effect
	if rank==0:
		match card:
			1:d="Снаряды роя: %d; бонус к урону +%d."%[mini(3,next),2*next]
			2:d="Радиус: %d. Урон: %.1f."%[roundi((115.+minf(125.,9.*next))*ars),after_power+2.*next]
			3,4:d="Базовый урон: %.1f. Раз в %.2f с."%[after_power+3.*next,(2.4 if card==3 else 1.8)/cadence(after)]
			8:d="Шанс разряда %.0f%%; урон ×%.2f."%[(.18+.28*(1.-exp(-.15*next)))*100.,.52+.08*next]
			9:d="Каждый 4-й выстрел даёт снаряд с уроном ×%.2f."%(1.35+.095*next)
			10:d="Лечение за попадание +%.1f, раз в %.2f с."%[homing_heal(after),homing_heal_period(after)]
			17:d="Дальность шага %d; раз в %.1f с."%[int(50.+25.*next),8.-.6*next]
			18:d="Клинки: %d; урон каждого %.1f."%[mini(3,next),after_power*(.32+.08*next)]
			20:d="Лечение за убийство +%.1f."%kill_heal(next)
			21:d="Радиус: %d. Урон: ×%.2f от добивающего удара."%[int(43.+5.*next+(18. if linked(after,4) else 0.)),.40+.10*next]
			23:d="Радиус: %d. Урон: %.1f."%[roundi((68.+5.*next)*ars),after_power*(.55+.10*next)]
			24:d="Урон +%d%% при здоровье ниже 35%%."%(12*next)
			25:d="Радиус: %d. Урон: %.1f."%[roundi((48.+4.*next)*ars),after_power*(.65+.13*next)]
	for i in SYNERGIES.size():
		var syn:Dictionary=SYNERGIES[i]
		if not allowed_for(int(syn.a),role) or not allowed_for(int(syn.b),role):continue
		if card not in [int(syn.a),int(syn.b)]:continue
		if linked(after,i) and not linked(r,i):evolution="Созвучие: "+str(syn.name)+". "+str(syn.effect)
		elif linked(after,i):evolution="Активна: "+str(syn.name)
		elif evolution.is_empty():
			var need:int=int(syn.need)
			var other:int=int(syn.b) if card==int(syn.a) else int(syn.a)
			evolution="Созвучие: %s (%s %d/%d)"%[str(syn.name),readable_name(other,role),mini(rnk(after,other),need),need]
	var affected:=ability_affected_text(card,role,p,r,after,level)
	var footer:=affected+("\n"+evolution if not evolution.is_empty() else "") if not affected.is_empty() else evolution
	return {"name":label,"flavor":title(card,role),"category":combat_category(card),"effect":effect,"delta":d,"rank":rank,"after_rank":next,"grant":amount,"cap":cap(card,role),"uncapped":cap(card,role)>=1000000,"evolution":footer,"synergy":evolution,"affected":affected}
# Player inventory/hover: effect currently owned at this rank, not a
# projection of the next rarity. Secondary values are real runtime units.
static func current_effect(card:int,role:int,rank:int,p:Dictionary={},level:int=1)->Dictionary:
	role=clampi(role,0,7)
	if card<0 or card>=COUNT:return {}
	var r:Array=p.get("ranks",[]).duplicate()
	while r.size()<COUNT:r.append(0)
	r[card]=maxi(0,rank)
	var actual:=p.duplicate(false)
	actual["role"]=role;actual["ranks"]=r
	var stats:=build_stats(actual,level)
	var power:=primary_power(level,r)
	var pace:=cadence(r)
	var rs:=radius_scale(r)
	var role_form:=int(p.get("form_mask",0))
	var label:=readable_name(card,role)
	var category: String=presentation(card,role,rank,0,p,level).category
	var summary: String=""
	match card:
		RADIUS_CARD:summary="Все круговые радиусы +%.0f%%."%(100.*(radius_scale(r)-1.))
		0:summary="Базовая сила +%.2f. Все ранги улучшений: +%.1f%% урона за попадание. Атака: %d %s."%[1.8*mini(7,rank)+.55*maxi(0,rank-7),float(stats.damage_bonus_rank_pct),int(stats.attack_count),str(stats.attack_count_label)]
		1:summary="Снаряды роя: %d. Базовый урон каждого: %.1f. Раз в %.2f с."%[mini(3,rank),power*.85+2.*rank,1.6/pace]
		2:summary="Радиус %.0f; %.1f урона; период %.2f с."%[(115.+minf(125.,9.*rank))*rs,power+2.*rank,3./pace]
		3,4:summary="Урон %.1f; период %.2f с."%[power+3.*rank,(2.4 if card==3 else 1.8)/pace]
		5:summary="Темп периодических модификаций ×%.2f."%pace
		6:summary="Скорость %.1f (+%.1f%%); радиус сбора %.0f."%[stats.speed,stats.speed_bonus_pct,stats.magnet]
		7:summary="Запас здоровья: %.0f. Лечение: %.3f здоровья в секунду. Каждый новый ранг сразу лечит на 17."%[stats.maxhp,stats.regen]
		8:summary="Шанс разряда: %.1f%%. Урон по соседней цели: ×%.2f. Радиус поиска: 95."%[(.18+.28*(1.-exp(-.15*rank)))*100.,.52+.08*rank]
		9:summary="Каждый 4-й выстрел даёт ещё один снаряд. Он пробивает врагов и наносит ×%.2f от базовой силы."%(1.35+.095*rank)
		10:summary="Попадание самонаводящимся снарядом лечит на %.2f. Не чаще раза в %.2f с."%[homing_heal(r),homing_heal_period(r)]
		11:summary="Твой интервал сбора: %.2f с. Для команды берётся кратчайший. Твой импульс: %.0f урона в радиусе 96."%[maxf(5.,14./(1.+rank*.17)),7.+3.*rank]
		12:summary="Получаемый урон снижен на %.1f%%."%(100.*damage_reduction(r))
		13:summary="Интервал основной атаки %.2f с; частота +%d%%."%[stats.signature_cd,7*rank]
		14,15:
			var metric:=personal_metric(role,card,rank,role_form,rnk(r,26)>0,int(p.get("weapon",0)))
			summary="%s: %s%s."%[str(metric[0]),str(snappedf(float(metric[1]),.01)),str(metric[2])]
		16:summary="Каждая %d-я атака: 3 дополнительных снаряда по %.1f%% силы."%[maxi(2,5-rank),58.]
		17:summary="Дальность шага: %.0f. Раз в %.1f с. Защита: %.2f с%s."%[50.+25.*rank,8.-.6*rank,.85," (1,15 с, если осталось меньше 35% здоровья)" if linked(r,5) else ""]
		18:summary="Клинки: %d. Урон: %.1f раз в 0,22 с. Радиус орбиты: %.0f. Радиус удара: %.0f."%[mini(3,rank),power*(.32+.08*rank),54.*rs,22.*rs]
		19:summary="Шанс крита: %.0f%%. Критический удар наносит ×1,7 урона."%(100.*minf(.35,.07*rank))
		20:summary="Добивание основной атакой или снарядом лечит на %.2f. Не чаще раза в 1,05 с."%kill_heal(rank)
		21:summary="Радиус волны: %.0f. Урон: ×%.2f от добивающего удара. Не чаще раза в 0,65 с."%[43.+5.*rank+(18. if linked(r,4) else 0.),.40+.10*rank]
		22:summary="Каждая %d-я атака даёт ещё один самонаводящийся снаряд: 78%% базовой силы."%maxi(3,6-rank)
		23:summary="Каждые 240 ед. пути: радиус %.0f; %.1f урона."%[(68.+5.*rank)*rs,power*(.55+.10*rank)]
		24:summary="При здоровье ниже 35%%: +%d%% к силе атаки. Сейчас: +%.0f%%."%[12*rank,float(stats.conditional_damage_bonus_pct)]
		25:summary="Радиус взрыва: %.0f. Урон: %.1f. Мина взрывается через 0,75 с; новая появляется раз в 3,6 с."%[(48.+4.*rank)*rs,power*(.65+.13*rank)]
		26:summary=description(card,role)
	if is_trait(card):summary=trait_summary(card,rank,actual,level)
	if rank<=0:summary="Ещё нет."
	var links:Array[String]=[]
	if is_trait(card):links.append("Нужно: "+readable_name(card-1,role) if (card-TRAIT_START)%2==1 else "Открывает: "+readable_name(card+1,role))
	for item in synergies(actual):
		if card not in [int(item.a),int(item.b)]:continue
		links.append(("Активна: "+str(item.name)+". "+str(item.effect)) if bool(item.active) else (str(item.name)+": "+str(item.requirements)))
	return {"name":label,"flavor":title(card,role),"category":category,"summary":summary,"total":summary,"effect":mechanic(card,role,rank,actual,level),"synergy":"; ".join(links),"rank":rank}

static func personal_metric(role:int,card:int,r:int,form_mask:int,_legend:bool=false,weapon:int=0)->Array:
	weapon=clampi(weapon,0,2)
	if card==14:
		match role:
			0:return ["Перезарядка защитного щита",guard_cycle_for_rank(r)," с",2]
			1:return ["Поиск цели",K.reach(role,weapon)+12.*r,"",0]
			2:return ["Радиус колодца",K.radius(role,weapon)+5.*r,"",0]
			3:return ["Скорость волны",float([450.,560.,390.][weapon])+35.*r,"",0]
			4:return ["Отбрасывание ауры",5.*r,"",0]
			5:return ["Радиус приманки",148.+9.*r,"",0]
			6:return ["Радиус/дальность",K.reach(role,weapon)*1.6+12.*r if form_mask&4 else K.radius(role,weapon)+8.*r,"",0]
			_:return ["Дальность луча",K.reach(role,weapon)+25.*r,"",0]
	match role:
		0:return ["Отбрасывание",(100. if weapon==1 else 58.)+10.*r,"",0]
		1:return ["Дальность скачка",minf(620.,K.radius(role,weapon)+9.*r),"",0]
		2:return ["Действие",K.duration(role,weapon)+.10*r," с",2]
		3:return ["Полуширина волны",K.radius(role,weapon)+3.*r,"",0]
		4:return ["Удержание аурой",.04*r," с",2]
		5:return ["Радиус взрыва",K.radius(role,weapon)+5.*r,"",0]
		6:return ["Полоса",17.+2.5*r if form_mask&4 else 19.+2.5*r,"",1]
		_:return ["Полоса луча",K.radius(role,weapon)+2.*r,"",0]
