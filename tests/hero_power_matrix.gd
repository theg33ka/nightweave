extends SceneTree

const Sim=preload("res://src/simulation.gd")
const Pow=preload("res://src/hero_power.gd")
const Roles=preload("res://src/heroes.gd")

var checks:=0
var bad:Array=[]
func check(ok:bool, tag:String)->void:
	checks+=1
	if not ok:
		bad.append(tag)
		push_error(tag)
func setup(role:int,mask:int,duo:bool=false):
	var s=Sim.new()
	s.add_player(1,role,0)
	if duo:
		s.add_player(2,(role+2)%7,1)
		s.players[2].p=Vector2(103,46)
	var p:Dictionary=s.players[1]
	p["form_mask"]=mask
	p.form=int(bool(mask&1))+int(bool(mask&2))+int(bool(mask&4))
	p.f=Vector2.RIGHT
	for loc in [Vector2(39,0),Vector2(73,5),Vector2(97,10),Vector2(116,23),Vector2(142,10),Vector2(168,9),Vector2(197,-11),Vector2(260,17)]:
		s.spawn(Vector2.ZERO,0)
		var m=s.mobs.values().back()
		m.p=loc
		m.max=1000.
		m.hp=1000.
		s.gems[-s.mobs.size()]={"p":loc,"v":1}
	return s

func exercise(role:int,mask:int,duo:bool)->void:
	var s=setup(role,mask,duo)
	var p:Dictionary=s.players[1]
	var h:Dictionary=p.hero
	var kinds:Dictionary={}
	var caps:Dictionary={}
	var maxw:=0
	var maxr:=0
	var third_leg:=false
	var transfer:=false
	var hold:=false
	var erased_hit:=false
	var charged_record:=false
	for step in range(210):
		s.t+=1./60.
		Pow.advance(s,p,1,1./60.,Vector2.RIGHT,{"m":Vector2.ZERO,"auto":true})
		if role==0 and step==60:
			var charged:bool=h.get("ward",false)
			if not (mask&1):check(charged,"Nema ward charged")
			if charged:check(Pow.absorb(s,p,1),"Nema intercepts actual hit")
		if role==3:
			maxw=maxi(maxw,h.get("waves",[]).size())
			for w in h.get("waves",[]):
				if int(w.leg)==1:third_leg=true
		if role==4 and step==70 and h.has("victim"):
			erased_hit=float(s.mobs[h.victim].hp)<999.9
			s.mobs.erase(h.victim)
		if role==4 and h.get("heir",true)==false:transfer=true
		if role==5 and float(h.get("stage",0.))>0.:
			maxr=maxi(maxr,h.copies.size())
			var m:Dictionary=s.mobs.values().front()
			hold=hold or Pow.lure(s,m,Vector2.ZERO)!=Vector2.ZERO
		if role==6 and not charged_record and step>=60:
			for mid in s.mobs.keys():
				var m:Dictionary=s.mobs[mid]
				if m.has("nw_record") and s.t<m.nw_record.until:
					var hp:float=m.hp
					Pow.on_hit(s,{} if not duo else s.players[2],{},m,mid)
					charged_record=not m.has("nw_record") and m.hp<hp
					break
		for e in s.hero_fx:
			kinds[e.kind]=true
			caps[e.kind]=int(caps.get(e.kind,0))+1
		s.hero_fx.clear()
	var label:="%s/%d/%s"%[Roles.HEROES[role].id,mask,"duo" if duo else "solo"]
	var A:=bool(mask&1)
	var B:=bool(mask&2)
	var C:=bool(mask&4)
	var lost:=0
	for m in s.mobs.values():
		if m.hp<999.9:lost+=1
	check(lost>0 or erased_hit,label+" signature deals damage")
	match role:
		0:
			check(h.has("counter")==A,label+" proximity trigger")
			check(h.has("reserve")==B,label+" second ward status")
			check(kinds.has("line")==C,label+" closing corridor")
		1:
			check(kinds.has("mirror")==A,label+" mirror replay")
			if B:check(int(caps.get("frost",0))>=4,label+" fork adds distinct targets")
			check(kinds.has("return")==C,label+" beam return")
		2:
			check(kinds.has("sat")==A,label+" orbit")
			check(kinds.has("burst")==B,label+" blast")
			check(h.wells.size()==(2 if C else 1),label+" gravity sites")
		3:
			check(maxw==(2 if A else 1),label+" splitting")
			var carried:=false
			for gem in s.gems.values():carried=carried or gem.get("rush",false)
			check(carried==B,label+" return catches XP")
			check(third_leg==C,label+" triangular path")
		4:
			check(kinds.has("vine")==(A or B),label+" pact lines")
			check(transfer==B,label+" actual victim transferred")
			check(kinds.has("burst")==C,label+" delayed thorn explosion")
		5:
			check(hold,label+" lure changes actual AI destination")
			var root:=false
			for m in s.mobs.values():root=root or m.has("nw_root_t")
			check(root==A,label+" root ordinary enemies")
			check(kinds.has("fox")==B,label+" fox fired")
			check(maxr==(2 if C else 1),label+" decoy count")
		6:
			check(charged_record==B,label+" projectile discharges recorded target")
			check(kinds.has("scan")==C and kinds.has("radio")!=C,label+" ring to beam replacement")
			check(int(caps.get("scan" if C else "radio",0))>(11 if C else 9) if A else true,label+" reply wave")

func _init()->void:
	check(Roles.HEROES.size()==8,"eight roles")
	for role in range(7):
		check(Roles.HEROES[role].forms.size()==3,"three powers each")
		for mask in range(8):
			for duo in [false,true]:exercise(role,mask,duo)
	print("Hero loadouts: 7 x 8 masks x 2 party shapes; assertions=",checks,"; failures=",bad.size())
	quit(0 if bad.is_empty() else 1)
