extends RefCounted
# In-game weapon values shared by simulation and the selection preview.
const NAMES:=["Люмен","Рой","Солнце","Игла"]
const FULL_NAMES:=["Люмен-карабин","Рой тенекрылов","Падающее солнце","Игла эфира"]
const CLIP:=[6,5,3,4]
const RELOAD:=[.82,.58,1.05,.72]
const INTERVAL:=[.35,.49,.79,.53]
const DAMAGE:=[1.,.92,1.31,1.17]
const VELOCITY:=[470.,260.,225.,575.]
const LIFE:=[1.45,2.5,2.1,1.2]
const DESC:=[
	"Быстрые прямые выстрелы. Стабильный урон по одной цели.",
	"Самонаводящиеся снаряды. Удобно попадать на бегу.",
	"Взрыв при попадании: +75% урона по врагам в радиусе 92.",
	"Пробивает до трёх врагов. Хорошо против плотной группы."
]
static func stats(k:int)->String:
	var i:=clampi(k,0,3)
	return "%.1f урон  •  %.2f с / выстрел  •  %d зар.  •  %.2f с перезар."%[12.39*DAMAGE[i],INTERVAL[i],CLIP[i],RELOAD[i]]
