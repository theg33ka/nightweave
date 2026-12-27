extends SceneTree
const S=preload("res://src/simulation.gd")
const K=preload("res://src/loadouts.gd")
const C=preload("res://src/kit_combat.gd")
const U=preload("res://src/upgrades.gd")
const W=preload("res://src/wire.gd")
const P=preload("res://src/hero_power.gd")
func _initialize():
	call_deferred("test")
func enemy(s,at:Vector2)->Dictionary:
	s.spawn(Vector2.ZERO,0)
	var m:Dictionary=s.mobs.values().back()
	m.p=at;m.hp=1000.;m.max=1000.
	return m
func test():
	var count:=0
	var modes:={}
	for role in 8:
		for slot in 3:
			var s=S.new()
			s.add_player(1,role,0,slot)
			var p:Dictionary=s.players[1]
			var m=enemy(s,Vector2(70,0))
			var m2=enemy(s,Vector2(90,18))
			var rear=enemy(s,Vector2(-55,0))
			var mode:=K.mode_for(role,slot)
			p.cd=0.
			s.set_input(1,Vector2.RIGHT,Vector2.RIGHT,false,true)
			s.update_player(1,1./60)
			if p.fired!=1 or p.clip!=K.clip(role,slot)-1:
				push_error("No attack "+str([role,slot]));quit(1);return
			if mode=="cone" and (m.hp>=1000. or rear.hp<1000.):quit(2);return
			if mode=="pulse" and (m.hp>=1000. or rear.hp>=1000.):quit(3);return
			if mode=="twin" and s.shots.size()!=2:quit(4);return
			if mode=="curse":
				if p.kit_curses.is_empty():quit(5);return
				C.tick(s,p,1,.6)
				if m.hp>=1000.:quit(6);return
			if mode=="decoy":
				if p.kit_decoys.is_empty():quit(7);return
				C.tick(s,p,1,1.2)
				if m.hp>=1000.:quit(8);return
			if mode in ["pierce","orb","mirror","satellites","supernova","twin"]:
				if s.shots.is_empty():quit(9);return
				for shot in s.shots.values():
					if shot.skin!=role:quit(10);return
			var view:=W.unpack(W.pack(s.frame(),1))
			if view.is_empty() or view.players[1].weapon!=slot:quit(11);return
			modes[mode]=true;count+=1
			# The rare transformation must execute for every kit without errors.
			p.ranks[26]=1;p.fired=3
			C.attack(s,p,1,Vector2.RIGHT,20.,1)
			C.tick(s,p,1,.6)
	# Secret transformation may only replace a legendary offer and is capped at one.
	var rng:=S.new()
	rng.rng.seed=123456
	rng.add_player(1,7)
	var r:Dictionary=rng.players[1]
	var found:=0
	for i in 2000:
		rng.offers(r)
		if r.cards.has(26):
			var idx:int=r.cards.find(26)
			if r.card_rarity[idx]!=3:quit(12);return
			found+=1
	if found<=0 or found>150:quit(13);return
	r.pending=1;r.cards=[26,0,1];r.card_rarity=[3,0,0]
	rng.choose(1,26)
	if r.ranks[26]!=1:quit(14);return
	for i in 100:
		rng.offers(r)
		if r.cards.has(26):quit(15);return
	var saved:=S.new()
	saved.load_checkpoint(rng.checkpoint());saved.add_player(1,0)
	if saved.players[1].ranks[26]!=1:quit(16);return
	print("KITS PASS ",count," hero styles, ",modes.size()," distinct mechanics, secret legendary rolls=",found,"/2000, save and wire")
	quit()
