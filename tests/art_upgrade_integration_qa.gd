extends SceneTree
const U=preload("res://src/upgrades.gd")
const H=preload("res://src/heroes.gd")
const S=preload("res://src/simulation.gd")
const UI=preload("res://src/interface.gd")
const Glyph=preload("res://art/upgrade_glyph.gd")
const Motion=preload("res://assets/heroes/hero_motion.gd")
var fail:=0
func check(ok:bool,what:String)->void:
	if not ok:fail+=1;printerr("FAIL "+what)
func _initialize()->void:call_deferred("test")
func test()->void:
	var paths:Dictionary={}
	for role in 8:
		for card in U.COUNT:
			if U.is_trait(card) and int((card-U.TRAIT_START)/2)!=role:continue
			paths[Glyph.icon_path(card,role)]=true
		for form in 3:paths[Glyph.icon_path(26,role,form)]=true
		for sector in 8:
			var d:=Motion.sector_vector(sector)
			check(Motion.cast_sector({"cast_dir":d,"render_sector":(sector+3)%8})==sector,"cast uses committed direction")
			check(Motion.movement_region({"render_sector":sector,"run_distance":56.},0.)==Vector2i(2,[0,0,3,1,1,2,2,3][sector]),"run row")
		var s:=S.new();s.add_player(1,role);var p:Dictionary=s.players[1]
		p.ranks.fill(0)
		var row:=U.presentation(U.RADIUS_CARD,role,0,0,p,1)
		check(row.name=="Радиусы" and not str(row.evolution).is_empty(),"clear radius card "+str(role))
		if role==0:
			check(str(row.evolution).contains("115 → 121,9"),"normal radius numeric before/after")
			var rare:=U.presentation(U.RADIUS_CARD,role,0,1,p,1)
			check(str(rare.evolution).contains("115 → 128,8"),"rare two-rank radius numeric before/after")
		var targets:=U.radius_targets(role,p)
		check(targets.has(H.ability_name(role))==(role in [0,2,4,5,6]),"only actually affected base skill "+str(role))
		for i in U.available_cards(role):p.ranks[i]=1
		p.form_mask=7
		var later:=U.radius_targets(role,p)
		check(not later.has(H.ability_name(6)) if role==6 else true,"linear scan excluded")
		if role==7:check(later.has(str(H.HEROES[7].forms[0].name)+" (взрыв)"),"supernova explosion included")
		if role==0:check(later.has(U.title(27,0)) and later.has(U.title(28,0)),"bastion abilities included")
	check(paths.size()==89,"89 distinct graphic targets")
	if "--assets" in OS.get_cmdline_user_args():
		for path in paths:
			var tex:=load(path) as Texture2D if ResourceLoader.exists(path) else null
			check(tex!=null and tex.get_size()==Vector2(48,48),"icon "+path)
			if tex!=null:check(tex.get_image().get_used_rect().has_area(),"non-empty icon "+path)
		for role in 8:
			for atlas in ["run4","run_diag","attack8"]:
				var path:="res://assets/heroes/h%02d/%s.png"%[role+1,atlas]
				var tex:=load(path) as Texture2D if ResourceLoader.exists(path) else null
				var count:=8 if atlas=="attack8" else 4
				check(tex!=null and tex.get_size()==Vector2(384,96*count),"atlas "+path)
				if tex==null:continue
				var im:=tex.get_image()
				for row in count:
					for col in 4:
						check(im.get_region(Rect2i(col*96,row*96,96,96)).get_used_rect().has_area(),"non-empty frame "+str([role,atlas,row,col]))
	var ui=UI.new();root.add_child(ui);await process_frame;ui.enter()
	var s:=S.new();s.add_player(1,0);s.lv=12
	var p:Dictionary=s.players[1];p.pending=1;p.ranks[27]=1;p.ranks[28]=1;p.ranks[18]=1;p.ranks[21]=1;p.cards=[U.RADIUS_CARD,5,12,13];p.card_rarity=[1,1,1,1]
	ui.render(s.frame(),1,true,"Соло");await process_frame;await process_frame
	check(ui.card_evolutions[0].text.contains("Крепость щита") and ui.card_evolutions[0].text.contains("Лунные клинки"),"actual affected skills on card")
	check(ui.card_impacts[0].visible and ui.card_impacts[0].text==ui.card_evolutions[0].text and ui.card_impacts[0].scroll_active,"all rows visible or scrollable")
	check(ui.card_impacts[0].get_theme_color("default_color")==ui.MINT,"radius line highlighted")
	p.cards=[7,12,13,U.RADIUS_CARD];ui.render(s.frame(),1,true,"Соло");await process_frame;await process_frame
	check(ui.card_evolutions[0].visible and not ui.card_impacts[0].visible,"reused card reset footer")
	check(ui.card_impacts[3].visible and ui.card_impacts[3].get_theme_color("default_color")==ui.MINT,"radius highlight follows card")
	for role in 8:
		var all_owned:=S.new();all_owned.add_player(1,role);all_owned.lv=23
		var q:Dictionary=all_owned.players[1];q.pending=1;q.form_mask=7
		for id in U.available_cards(role):q.ranks[id]=1
		q.cards=[0,5,12,U.RADIUS_CARD];q.card_rarity=[1,1,1,1]
		ui.render(all_owned.frame(),1,true,"Соло");await process_frame;await process_frame
		for i in 4:
			var body:Label=ui.card_desc[i];var scope:Label=ui.card_evolutions[i]
			check(body.get_visible_line_count()>=body.get_line_count(),"modifier body fits "+str([role,i]))
			check(ui.card_impacts[i].visible and ui.card_impacts[i].text==scope.text and ui.card_impacts[i].scroll_active,"scrollable full modifier scope "+str([role,i]))
	print("ART UPGRADE QA ",fail," failures");quit(1 if fail else 0)
