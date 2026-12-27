extends SceneTree
const UI=preload("res://src/interface.gd")
const Keepsake=preload("res://src/watch_keepsake.gd")
const HeroData=preload("res://src/heroes.gd")
var checks:=0
var failures:=PackedStringArray()
var frames:Array=[]
var max_note:=0.
var unique:Dictionary={}
var ui
func _initialize()->void:
	call_deferred("_go")
func ok(value:bool,what:String)->void:
	checks+=1
	if not value:
		failures.append(what)
		printerr("FAIL: ",what)
func send_accept(down:bool)->void:
	var e:=InputEventAction.new();e.action=&"ui_accept";e.pressed=down
	root.push_input(e,true)
func line_width(l:Label,fs:int,t:String)->float:
	return l.get_theme_font("font").get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
func _go()->void:
	ui=UI.new();root.add_child(ui);ui.menu(false)
	await process_frame
	var plate=ui.hero_portrait.get_node_or_null("WatchKeepsake")
	ok(is_instance_valid(plate),"mounted at real large portrait")
	if not is_instance_valid(plate):quit(2);return
	var bounds:Rect2=ui.hero_portrait.get_global_rect()
	ok(bounds.encloses(plate.get_global_rect()),"fully inside portrait")
	ok(plate.size.y<=58.1 and plate.size.x>=210.,"58px bottom strip only")
	ok(plate.focus_mode==Control.FOCUS_ALL and plate.mouse_filter==Control.MOUSE_FILTER_STOP,"native click/focus")
	for role in 8:
		ui.pick_role(role);await process_frame
		ok(plate.hero_index==role and not plate.opened and plate.phase==0. and not plate.is_processing(),"rest on selection %d"%role)
		ok(ui.hero_portrait.get_child_count()==1,"one plate %d"%role)
		ok(plate._words.text==Keepsake.ITEMS[role][0],"correct item %d"%role)
		ok(line_width(plate._words,16,plate._words.text)<=plate._words.size.x,"item fits %d"%role)
		ok(line_width(plate._eyebrow,12,plate._eyebrow.text)<=plate._eyebrow.size.x,"caption fits %d"%role)
		if role==0:
			plate.grab_focus();send_accept(true);send_accept(false);await process_frame
		else:plate.emit_signal("pressed")
		ok(plate.opened,"turned via real Button %d"%role)
		plate._process(.56)
		ok(plate.phase==1. and not plate.is_processing(),"settled without idle processing %d"%role)
		var total_font_h:float=plate._words.get_theme_font("font").get_height(14)*2.-2.
		ok(total_font_h<=plate._words.size.y,"two lines fit in height %d"%role)
		for s:String in String(plate._words.text).split("\n"):
			ok(line_width(plate._words,14,s)<=plate._words.size.x,"note fits %d %s"%[role,s])
		ok(plate.accessibility_name.contains(HeroData.HEROES[role].name) and plate.accessibility_name.contains(Keepsake.ITEMS[role][0]),"reader name %d"%role)
		var poses:Array=[]
		for p:float in [0.,.5,1.]:
			var geo:Array=Keepsake.geometry(role,p)
			var output:Array=[]
			for shape:Array in geo:
				var points:Array=[]
				for v:Vector2 in shape[0]:
					ok(absf(v.x)<=17. and absf(v.y)<=17.,"path bounds %d"%role)
					points.append([snappedf(v.x,.01),snappedf(v.y,.01)])
				output.append({"points":points,"ink":shape[1],"width":shape[2]})
			poses.append(output)
		ok(poses[0]!=poses[2],"distinct poses %d"%role)
		unique[JSON.stringify(poses[0])]=true
		frames.append({"name":HeroData.HEROES[role].name,"item":Keepsake.ITEMS[role][0],"note":Keepsake.ITEMS[role][1],"accent":plate.ink.to_html(false),"poses":poses})
		plate.emit_signal("pressed");plate._process(.12);var mid:float=plate.phase
		plate.emit_signal("pressed");ok(is_equal_approx(plate.phase,mid),"rapid reversal continuity %d"%role)
		plate._process(2.);ok(plate.phase==1. and not plate.is_processing(),"rapid reversal settle %d"%role)
		for seconds:float in [299.9,300.,1199.9,1200.]:
			var f:={"t":seconds,"players":{1:{"role":role}}}
			var line:=Keepsake.postscript(f,role)
			ok(line.contains(HeroData.HEROES[role].name),"presence in solo signature %d"%role)
			var expected:String=Keepsake.EARLY[role] if seconds<300. else (Keepsake.DAWN[role] if seconds>=1200. else Keepsake.NIGHT[role])
			ok(line.contains(expected),"time branch %d"%role)
			var w:=line_width(plate._words,18,line);max_note=maxf(w,max_note);ok(w<=584.,"defeat note width %d"%role)
		for friend in 8:
			var team:={"t":750.,"players":{2:{"role":friend},1:{"role":role}}}
			var both:=Keepsake.postscript(team,role)
			ok(both.contains(HeroData.HEROES[friend].name) and both.ends_with(HeroData.HEROES[role].name),"co-op pairing %d/%d"%[role,friend])
			var w:=line_width(plate._words,18,both);max_note=maxf(w,max_note);ok(w<=584.,"co-op fits")
	ok(unique.size()==8,"all eight independent designs")
	ok(Keepsake.postscript({},-1)=="До следующей вахты.","absent snapshot")
	ok(Keepsake.postscript({"players":{4:{"role":-7}}},-1)=="До следующей вахты.","malformed role")
	# Enter actual HUD after keyboard activation: no surviving focus/input receiver or FX processing.
	ui.enter();await process_frame;await process_frame
	ok(root.find_children("WatchKeepsake","",true,false).is_empty(),"no in-run plate/focus/process")
	ui.hud_role=3;var final_frame:={"t":351.,"lv":3,"kills":154,"players":{1:{"role":3},2:{"role":4}}}
	ui.defeat(final_frame,"Сеть • 2",false);await process_frame
	var note_ok:=false;var save_error_ok:=false
	for l in ui.defeat_panel.find_children("*","Label",true,false):
		note_ok=note_ok or l.text==Keepsake.postscript(final_frame,3)
		save_error_ok=save_error_ok or String(l.text).contains("Не удалось сохранить результат забега")
	ok(note_ok and save_error_ok,"actual co-op results plus distinct save failure")
	var out:=OS.get_environment("WATCH_KEEPSAKE_GEOMETRY")
	if not out.is_empty():
		var file:=FileAccess.open(out,FileAccess.WRITE);file.store_string(JSON.stringify(frames));file.close()
	print("WATCH_KEEPSAKE_QA checks=",checks," failures=",failures.size()," unique=",unique.size()," all_pairs=64 max_note_px=",max_note,"/584")
	ui.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
