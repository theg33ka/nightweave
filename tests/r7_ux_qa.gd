extends SceneTree
# Controlled actual UI source fixture. Real simulation model/authoritative state,
# explicit fixture ranks only for coverage; not a whole gameplay playthrough.
const UI=preload("res://src/interface.gd")
const Sim=preload("res://src/simulation.gd")
const U=preload("res://src/upgrades.gd")
var fail:=0
var out:=""
var ui
var events:Array=[]
func _initialize()->void:call_deferred("_run")
func req(ok:bool,what:String)->void:
	if not ok:fail+=1;printerr("FAIL UX R7 "+what)
func capture(name:String)->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		req(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"PNG "+name)
func screen_contains(c:Control)->bool:
	return Rect2(0,0,1280,720).encloses(c.get_global_rect())
func label_all(l:Label,what:String)->void:
	if l.visible:
		req(l.get_visible_line_count()>=l.get_line_count(),what+" complete lines "+str(l.get_visible_line_count())+"/"+str(l.get_line_count()))
func tooltip_all(ins,what:String)->void:
	for l in [ins.tip_meta,ins.tip_title,ins.tip_total,ins.tip_effect,ins.tip_extra]:
		label_all(l,what)
	req(ins.tip_box.get_combined_minimum_size().y<=ins.tip.size.y-16.,what+" tooltip height")
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ux-out="):out=arg.trim_prefix("--ux-out=")
	if out.is_empty():quit(2);return
	ui=UI.new();root.add_child(ui);await process_frame
	ui.sound_action.connect(func(kind:String):events.append(kind))
	ui.enter()
	var sim=Sim.new();sim.add_player(1,6,0,0)
	var f:Dictionary=sim.frame()
	ui.render(f,1,true,"Соло");await capture("solo_initial")
	var ins=ui.inspector
	req(ins.strip_entries.size()==1,"only the owned base signature")
	req(ins.strip.size.y<=32. and ins.strip_buttons[0].size.x<=28. and ins.strip_buttons[0].size.y<=31.,"compact ribbon hit geometry")
	req(not ui.wants_pointer(),"normal auto HUD does not request pointer")
	req(ins.strip_buttons[0].mouse_filter==Control.MOUSE_FILTER_IGNORE,"strip ignores live aiming")
	ui.set_inspect(true)
	req(ui.wants_pointer() and ins.strip_buttons[0].mouse_filter==Control.MOUSE_FILTER_STOP,"Alt makes strip inspectable")
	ins._hover(ins.strip_buttons[0],ins.strip_entries[0],"strip");await capture("solo_signature_tooltip")
	req(ins.tip.visible and screen_contains(ins.tip),"tooltip safely positioned")
	req(ins.tip_total.text.contains("Сила") and ins.tip_total.text.contains("интервал"),"actual signature totals")
	ui.set_inspect(false);req(not ins.tip.visible and not ui.wants_pointer(),"Alt release hides tooltip")
	ui.toggle_inventory();await capture("inventory_solo")
	req(ui.inventory_open() and ui.wants_pointer() and ins.inv_panes.size()==1,"solo inventory, no fake teammate")
	req(events.count("open")==1,"one inventory open cue")
	var row:Control=ins.inv_rows[0];ins._hover(row,ins.inv_entries[0],"inventory");await capture("inventory_solo_tip")
	req(ins.tip.visible and screen_contains(ins.tip),"inventory tooltip")
	ui.close_inventory();req(not ui.inventory_open() and not ins.tip.visible,"inventory close")
	req(events.count("close")==1,"one close cue")
	# Controlled late build, actual scalar values via U.current_effect / build_stats.
	sim.add_player(2,7,1,1)
	for id in [1,2]:
		var p:Dictionary=sim.players[id]
		for i in U.available_cards(int(p.role)):p.ranks[i]=mini(7,U.cap(i,int(p.role)))
		p.form_mask=7;p.form=3;p.hp=25.;p.maxhp=140.
	sim.lv=24
	f=sim.frame();ui.render(f,1,false,"Кооп");await capture("hud_late_coop")
	req(ins.strip_entries.size()==U.available_cards(6).size()+4,"all allowed owned upgrades+3 forms+base")
	for e in ins.strip_entries:
		if str(e.kind)=="perk":req(U.allowed_for(int(e.card),6),"no locked class icon")
	req(screen_contains(ins.strip),"maximum owned strip fits")
	var actual_count:int=ins.strip_entries.size()
	print("R7 ribbon logical old ",8.+39.*actual_count,"x47 vs new ",ins.strip.size," tiles ",actual_count,"; 1152 0.9x, 1600 1.25x")
	for tile in ins.strip_buttons:req(tile.size.x<=28. and tile.size.y<=31.,"each compact tile")
	for b in ins.strip_buttons:req(screen_contains(b),"each tile inside")
	ui.set_inspect(true)
	for j in ins.strip_entries.size():
		if int(ins.strip_entries[j].card)==39 and str(ins.strip_entries[j].kind)=="perk":
			ins._hover(ins.strip_buttons[j],ins.strip_entries[j],"strip");await capture("hud_class_perk_tip")
	var last:int=ins.strip_buttons.size()-1;ins._hover(ins.strip_buttons[last],ins.strip_entries[last],"strip");await capture("hud_late_tip")
	req(screen_contains(ins.tip),"right-edge late tooltip clamped")
	req(not ins.tip_total.text.contains("→"),"owned tooltip total not prospective delta")
	tooltip_all(ins,"late owned")
	ui.toggle_inventory();await capture("inventory_coop_late")
	req(ins.inv_panes.size()==2,"actual two player panes")
	req(ins.inv_rows.size()==U.available_cards(6).size()+U.available_cards(7).size()+8,"all allowed owned abilities for both heroes")
	for pane in ins.inv_panes:
		for l in pane.fields:
			var actual:float=l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x
			req(actual<=l.size.x+1.,"inventory stat visible "+l.text)
	for pane in ins.inv_panes:
		req(screen_contains(pane.root) and screen_contains(pane.scroll),"inventory panes inside")
		pane.scroll.scroll_vertical=9999
	await capture("inventory_coop_scrolled")
	ui.close_inventory();ui.set_inspect(false)
	# Offer fixture drawn from real data; a pending own offer must not cover whole scene.
	f=sim.frame();var p:Dictionary=f.players[1]
	p.cards=[13,14,24];p.card_rarity=[1,3,2];p.pending=3;p.evolve=[]
	f.selection_pending=true;f.upgrade_waiting=false
	ui.render(f,1,true,"Кооп");await capture("offer_live")
	req(ui.own_offer_visible and ui.upgrade_overlay.visible and ui.slots[0].visible,"actual own offer shown")
	p.migration_credits=2;ui.render(f,1,true,"Кооп")
	req(ui.upgrade_info.text.contains("Старые очки: 2"),"migration points visible")
	p.migration_credits=0;ui.render(f,1,true,"Кооп")
	req(ui.slots[0].focus_mode==Control.FOCUS_NONE and ui.upgrade_overlay.mouse_filter==Control.MOUSE_FILTER_IGNORE,"nonmodal live rail")
	req(screen_contains(ui.offer_rail) and ui.offer_rail.size.y<=407. and ui.offer_rail.size.x<=302.,"compact right rail within canvas")
	req(ui.wants_pointer(),"offer supplies pointer")
	ui.set_inspect(true);ins.show_offer_hover(0);await capture("offer_alt_tooltip")
	req(ins.tip.visible and screen_contains(ins.tip) and ins.tip_total.text.contains("Сейчас:"),"offer tooltip actual current and preview")
	ui.toggle_inventory();req(ui.inventory_open() and not ui.upgrade_overlay.visible,"inventory hides choices, does not mutate them")
	ui.close_inventory();req(ui.upgrade_overlay.visible,"offer retained after inventory close")
	ui.set_inspect(false);req(not ins.tip.visible,"Alt released while offer pending")
	# Other player's offer alone never covers local play.
	p.pending=0;p.cards=[];f.players[2].pending=1;f.players[2].cards=[7,5,6]
	ui.render(f,1,true,"Кооп");await capture("other_player_offer")
	req(not ui.own_offer_visible and not ui.upgrade_overlay.visible,"no partner wait overlay")
	# Real explicit pause keeps separate path; inventory closes, no Alt lingering.
	ui.toggle_inventory();ui.set_inspect(true)
	ui.pause_view({"phase":"paused","local_manual":true})
	req(not ui.inventory_open() and not ui.inspect_held and ui.veil.visible,"real pause closes inspect state")
	ui.pause_view({"phase":"live"})
	# Every owned card/rank tooltip and all forms across 8 roles.
	var n:=0
	for role in range(8):
		var owned=Sim.new();owned.add_player(1,role,0,0);owned.lv=20
		for i in U.available_cards(role):owned.players[1].ranks[i]=mini(5,U.cap(i,role))
		owned.players[1].form_mask=7;owned.players[1].form=3
		var frame:Dictionary=owned.frame()
		# Defensive view test: a retired/off-class rank from an old snapshot must not leak as an icon.
		for invalid in U.COUNT:
			if not U.allowed_for(invalid,role):
				frame.players[1].ranks[invalid]=1;break
		ui.render(frame,1,true,"Соло");ui.set_inspect(true)
		req(ins.strip_entries.size()==U.available_cards(role).size()+4,"class-restricted ribbon "+str(role))
		for i in ins.strip_entries.size():
			ins._hover(ins.strip_buttons[i],ins.strip_entries[i],"strip")
			await process_frame
			req(screen_contains(ins.tip),"tooltip bounds role %d item %d"%[role,i])
			req(not ins.tip_total.text.is_empty(),"total role %d item %d"%[role,i])
			tooltip_all(ins,"owned role %d card %d"%[role,i])
			req(not ins.tip_total.text.contains("→"),"current total not prospective for role %d item %d"%[role,i])
			n+=1
		ui.set_inspect(false)
		ui.toggle_inventory();await process_frame
		for pane in ins.inv_panes:
			for l in pane.fields:
				var actual:float=l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x
				req(actual<=l.size.x+1.,"all-role inventory stat "+str(role)+" "+l.text)
		ui.close_inventory()
		# Every known offer card uses exactly the active simulation player's current values.
		var mine:Dictionary=frame.players[1]
		mine.evolve=[];mine.pending=1;mine.form_mask=3
		var available:Array=U.available_cards(role)
		for start in range(0,available.size(),3):
			mine.cards=[];mine.card_rarity=[]
			for at in range(start,mini(start+3,available.size())):
				var c:int=available[at]
				mine.cards.append(c);mine.card_rarity.append(c%4);mine.ranks[c]=mini(2,U.cap(c,role)-1)
			mine.offer_seq=start
			ui.render(frame,1,true,"Соло")
			await process_frame
			if int(mine.cards[-1])>=27:await capture("class_offer_"+str(role)+"_"+str(start))
			for i in mine.cards.size():
				var l:Label=ui.card_titles[i]
				req(l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x<=l.size.x+1.,"offer title "+str(role)+"/"+str(mine.cards[i]))
				req(ui.card_deltas[i].max_lines_visible==2 and ui.card_deltas[i].size.y<=41.,"compact two-line delta")
				req(not ui.card_deltas[i].text.is_empty(),"compact summary still visible")
				req(ui.card_deltas[i].get_visible_line_count()>=mini(2,ui.card_deltas[i].get_line_count()),"both glanceable lines visible")
				ui.set_inspect(true);ins.show_offer_hover(i);await process_frame
				tooltip_all(ins,"offer role %d card %d"%[role,int(mine.cards[i])])
				ui.set_inspect(false)
	# Overflow is a synthetic capacity stress only; real legal classes above tested unchanged.
	var many:Array=[]
	for i in 83:many.append(ins.strip_entries[i%ins.strip_entries.size()].duplicate())
	ins._rebuild_strip(many)
	req(ins.strip_entries.size()==83 and ins.strip_buttons.size()<83,"overflow keeps complete data; visible strip capped")
	req(ins.strip_visible_entries[-1].kind=="overflow" and screen_contains(ins.strip),"overflow tile fits")
	ui.set_inspect(true)
	ins._hover(ins.strip_buttons[-1],ins.strip_visible_entries[-1],"strip")
	await capture("overflow_capacity_fixture")
	tooltip_all(ins,"overflow tooltip")
	req(ins.tip_total.text.contains("Tab"),"overflow explains full inventory")
	print("NIGHTWEAVE R7 UX owned tooltips ",n,", legal offer matrix; failures ",fail)
	quit(0 if fail==0 else 7)
