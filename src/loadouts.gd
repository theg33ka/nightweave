extends RefCounted
# Three distinct starting playstyles per heroine. All use their own signature art.
# Name, short title, mode, reach, damage multiplier, beat, charges, recovery, projectile, description.
# Name, short title, signature family, reach, strength multiplier,
# base cooldown, duration, effect radius/width, auxiliary projectile skin, description.
const KITS:=[
	[
		["Бастион","Бастион","ward",115,1.05,1.48,0.,115,0,"Стабильный взрыв щита вокруг Нэмы; щит отдельно блокирует удар."],
		["Таран","Таран","ward",91,1.18,1.19,0.,91,0,"Узкая и частая ударная волна с усиленным отбрасыванием."],
		["Купол","Купол","ward",143,1.07,1.96,0.,143,0,"Широкий купол: больше площадь, длиннее восстановление."]
	],[
		["Ледяной маршрут","Маршрут","chain",350,1.00,1.14,0.,125,3,"Морозный разряд скачет по трём врагам."],
		["Перекрёсток","Перекрёсток","chain",285,1.15,.88,0.,100,3,"Два быстрых сильных скачка на небольшую дистанцию."],
		["Дальний маршрут","Дальний","chain",410,.86,1.47,0.,153,3,"Четыре скачка с большим расстоянием между целями."]
	],[
		["Орбита","Орбита","gravity",340,1.00,2.65,1.65,88,2,"Колодец тянет врагов и наносит последовательный урон."],
		["Сингулярность","Сжатие","gravity",300,1.20,2.16,1.32,67,2,"Компактный колодец быстро стягивает и сильнее жалит."],
		["Горизонт","Горизонт","gravity",390,.84,3.15,2.05,112,2,"Обширный и более долгий колодец для контроля толпы."]
	],[
		["Гребень","Гребень","tide",265,1.00,1.68,0.,31,0,"Возвращающийся гребень с обычной шириной."],
		["Прибой","Прибой","tide",335,.95,1.95,0.,23,0,"Узкая и быстрая волна с увеличенной дальностью."],
		["Широкий отлив","Отлив","tide",210,1.10,1.90,0.,44,0,"Медленный широкий гребень, легко захватывает толпу."]
	],[
		["Клятва","Клятва","curse",325,1.00,2.25,1.80,0,3,"Терновая метка наносит несколько последовательных ударов."],
		["Чернильная печать","Печать","curse",285,1.14,1.64,1.20,0,3,"Короткое, частое проклятие для быстрых добиваний."],
		["Договор","Договор","curse",390,.92,2.85,2.35,0,3,"Долгое проклятие: более редкие применения с дальних позиций."]
	],[
		["Театр теней","Театр","decoy",250,1.00,2.35,1.20,78,1,"Двойник отвлекает толпу, затем взрывается."],
		["Лисья маска","Маска","decoy",200,1.15,1.70,.78,65,1,"Быстрые короткие спектакли, сильный взрыв."],
		["Большая сцена","Сцена","decoy",300,.90,2.95,1.68,102,1,"Долгая приманка и увеличенная зона финального взрыва."]
	],[
		["Резонанс","Резонанс","pulse",180,1.00,1.55,.75,180,0,"Кольцо расширяется вокруг Люмы и задевает врагов."],
		["Короткая волна","Волна","pulse",140,1.14,1.13,.62,140,0,"Меньшая зона в обмен на более частые сильные импульсы."],
		["Дальний эфир","Эфир","pulse",225,.95,2.05,.94,225,0,"Кольцо расширяется дальше и живёт дольше."]
	],[
		["Полярная игла","Игла","line",670,1.00,1.70,.31,18,3,"Точная заряжаемая вспышка пробивает колонну врагов."],
		["Импульс","Импульс","line",540,.82,1.25,.21,15,3,"Короткая зарядка, более частые узкие вспышки."],
		["Комета","Комета","line",750,1.32,2.30,.45,24,3,"Долгая зарядка, широкий и мощный пронзающий луч."]
	]
]
static func profile(role:int,slot:int)->Array:
	return KITS[clampi(role,0,7)][clampi(slot,0,2)]
static func name_for(role:int,slot:int)->String:return str(profile(role,slot)[0])
static func short_name(role:int,slot:int)->String:return str(profile(role,slot)[1])
static func mode_for(role:int,slot:int)->String:return str(profile(role,slot)[2])
static func reach(role:int,slot:int)->float:return float(profile(role,slot)[3])
static func power(role:int,slot:int)->float:return float(profile(role,slot)[4])
static func interval(role:int,slot:int)->float:return float(profile(role,slot)[5])
static func clip(_role:int,_slot:int)->int:return 1
static func recovery(role:int,slot:int)->float:return interval(role,slot)
static func duration(role:int,slot:int)->float:return float(profile(role,slot)[6])
static func radius(role:int,slot:int)->float:return float(profile(role,slot)[7])
static func projectile(role:int,slot:int)->int:return int(profile(role,slot)[8])
static func desc(role:int,slot:int)->String:return str(profile(role,slot)[9])
static func stats(role:int,slot:int)->String:
	return "Сила ×%.2f · Цикл %.2f с · Дальность %.0f"%[power(role,slot),interval(role,slot),reach(role,slot)]
