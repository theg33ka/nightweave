extends Control
# R7 owned ability ribbon, live build inventory and cursor inspection.
# Pure presentation: no simulation gate, choice mutation, input/mouse mode or save writes.
const U=preload("res://src/upgrades.gd")
const H=preload("res://src/heroes.gd")
const K=preload("res://src/loadouts.gd")
const Glyph=preload("res://art/upgrade_glyph.gd")
const BASE:=Color("#0c1020")
const TEXT:=Color("#f1f3ff")
const DIM:=Color("#b2bed7")
const EDGE:=Color("#445674")
const COMMON:=Color("#a8e8d0")
const PERSONAL:=Color("#75d9fb")
const EVOLUTION:=Color("#e4b5ff")
const GOLD:=Color("#ffd78a")
const RADIUS_NAMES:={"pickup":"Сбор","primary":"Основной удар","primary_secondary":"Второй круг","signature":"Зона основной атаки","signature_secondary":"Вторая зона атаки","pulse":"Импульс","orb_burst":"Взрыв сферы","chain":"Цепной разряд","kill_burst":"Волна за убийство","movement_pulse":"Импульс на бегу","mine":"Взрыв мины","orbit_path":"Орбита клинков","orbit_hit":"Удар клинка","movement_link_pickup":"Притяжение осколков"}
var host
var held:=false
var opened:=false
var frame_cache:Dictionary={}
var myid:=1
var strip:Panel
var strip_buttons:Array=[]
var strip_entries:Array=[]
var strip_visible_entries:Array=[]
var strip_sig:=""
var inv:Control
var inv_panes:Array=[]
var inv_sig:=""
var inv_rows:Array=[]
var inv_entries:Array=[]
var offer_buttons:Array=[]
var offer_entries:Array=[]
var tip:Panel
var tip_box:VBoxContainer
var tip_meta:Label
var tip_title:Label
var tip_total:Label
var tip_effect:Label
var tip_extra:Label
var tip_anchor:Control
var tip_context:=""
var tip_serial:=0

func bind(ui)->void:
	host=ui
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip=host.panel(self,Rect2(12,648,32,32),Color.TRANSPARENT,Color.TRANSPARENT,0)
	strip.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	strip.hide()
	inv=host.layer_control(self)
	var shade:=ColorRect.new();inv.add_child(shade);shade.position=Vector2(-4096,-4096);shade.size=Vector2(9472,8912)
	shade.color=Color("#070a14d7");shade.mouse_filter=Control.MOUSE_FILTER_STOP
	host.panel(inv,Rect2(22,21,1236,678),Color("#111b2ef8"),Color("#6881a8"),22)
	host.txt(inv,"ИНВЕНТАРЬ  /  ТЕКУЩИЙ ЗАБЕГ",44,32,880,43,33,TEXT)
	host.txt(inv,"Бой приостановлен. Наведи курсор на значок, чтобы увидеть эффект. Tab закрывает инвентарь.",46,79,945,25,15,DIM)
	var close:Button=host.btn(inv,"Закрыть  ·  Tab",1056,42,174,42,func():close_inventory())
	close.focus_mode=Control.FOCUS_NONE
	inv.hide()
	tip=host.panel(self,Rect2(0,0,430,210),Color("#101a2efa"),Color("#8297b6"),15)
	tip.mouse_filter=Control.MOUSE_FILTER_IGNORE;tip_box=VBoxContainer.new()
	tip.add_child(tip_box);tip_box.position=Vector2(16,12);tip_box.size=Vector2(398,0)
	tip_box.mouse_filter=Control.MOUSE_FILTER_IGNORE;tip_box.add_theme_constant_override("separation",7)
	tip_meta=_tip_label(14,COMMON);tip_title=_tip_label(22,TEXT);tip_total=_tip_label(17,TEXT)
	tip_effect=_tip_label(15,DIM);tip_extra=_tip_label(14,COMMON)
	tip.hide()

func _tip_label(fs:int,col:Color)->Label:
	var l:=Label.new();tip_box.add_child(l);l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x=398.;l.add_theme_font_size_override("font_size",fs);l.add_theme_color_override("font_color",col)
	return l

func _class_for(card:int,role:int)->String:
	return "КЛАССОВОЕ" if U.class_tag(card,role)=="class" else ("ЛИЧНОЕ" if U.class_tag(card,role)=="personal" else "ОБЩЕЕ")
func _class_color(class_tag:String)->Color:
	return EVOLUTION if class_tag=="КЛАССОВОЕ" else (PERSONAL if class_tag=="ЛИЧНОЕ" else COMMON)
func _active_link_text(p:Dictionary,card:int)->String:
	var names:=PackedStringArray()
	for link in U.synergies(p):
		if bool(link.get("active",false)) and (card in [int(link.get("a",-1)),int(link.get("b",-1))]):
			names.append("Созвучие: "+str(link.get("name",""))+" · "+str(link.get("effect","")))
	return "\n".join(names)
func _radii_text(stats:Dictionary)->String:
	var values:Dictionary=stats.get("radii",{})
	var lines:=PackedStringArray()
	for k in values:
		var v:Variant=values[k]
		if v is float or v is int:
			if float(v)>0.:lines.append("%s %.0f"%[str(RADIUS_NAMES.get(k,k)),float(v)])
		elif v is String and not str(v).is_empty():lines.append("%s %s"%[str(RADIUS_NAMES.get(k,k)),str(v)])
	return "  ·  ".join(lines)
func _entries(p:Dictionary,level:int)->Array:
	var role:int=clampi(int(p.get("role",0)),0,7)
	var stats:Dictionary=U.build_stats(p,level)
	var result:Array=[]
	var details:=PackedStringArray()
	for d in stats.get("signature_details",[]):details.append(str(d))
	result.append({"kind":"signature","card":14,"form":-1,"role":role,"kit":int(p.get("weapon",0)),"class":"ЛИЧНОЕ","category":"Основная атака","rank":"Б","name":str(stats.get("ability_name",H.ability_name(role))),"total":"Урон %.1f  ·  интервал %.2f с\n%s"%[float(stats.attack_damage),float(stats.attack_interval),"  ·  ".join(details)],"effect":str(stats.get("ability_description",H.ability_description(role))),"extra":"","color":PERSONAL})
	for n in 3:
		if (int(p.get("form_mask",0))&(1<<n))!=0:
			var form:Dictionary=H.HEROES[role].forms[n]
			result.append({"kind":"form","card":U.TRANSFORM,"form":n,"role":role,"class":"КЛАССОВОЕ","category":"Форма","rank":"1","name":str(form.name),"total":"Форма активна · до конца забега","effect":str(form.description),"extra":"","color":EVOLUTION})
	var ranks:Array=p.get("ranks",[])
	# Group class-defining effects before personal tuning and then common passives.
	var ordered:Array=[]
	if U.TRANSFORM<ranks.size() and int(ranks[U.TRANSFORM])>0 and U.allowed_for(U.TRANSFORM,role):ordered.append(U.TRANSFORM)
	for tag in ["class","personal","common"]:
		for i in mini(U.COUNT,ranks.size()):
			if int(ranks[i])>0 and i not in ordered and U.allowed_for(i,role) and U.class_tag(i,role)==tag:ordered.append(i)
	for i in ordered:
		var rank:=int(ranks[i]);var view:Dictionary=U.current_effect(int(i),role,rank,p,level)
		var class_tag:=_class_for(int(i),role)
		var active:=_active_link_text(p,int(i))
		result.append({"kind":"perk","card":int(i),"form":-1,"role":role,"class":class_tag,"category":U.combat_category(i),"rank":str(rank),"name":str(view.get("name",U.title(i,role))),"total":str(view.get("total",view.get("summary",""))),"effect":str(view.get("effect",U.description(i,role))),"extra":active,"color":_class_color(class_tag)})
	return result

func refresh(frame:Dictionary,local:int)->void:
	frame_cache=frame;myid=local
	if not frame.get("players",{}).has(local):return
	var p:Dictionary=frame.players[local]
	var key:=str([p.role,p.ranks,p.get("form_mask",0),p.get("weapon",0),frame.lv])
	if strip_sig!=key:
		strip_sig=key
		var entries:=_entries(p,int(frame.lv))
		var timers:Dictionary=p.get("abilities",{})
		_rebuild_strip(entries.filter(func(e):return e.kind!="signature" and not timers.has(int(e.card))))
	if opened:_refresh_inventory()

func _clear_children(parent:Node)->void:
	for child in parent.get_children():
		parent.remove_child(child);child.queue_free()
func _glyph(parent:Control,e:Dictionary,x:float,y:float,scale_amount:float,compact_mode:bool=false)->Control:
	var g:=Glyph.new();parent.add_child(g);g.position=Vector2(x,y);g.size=Vector2(74,70);g.scale=Vector2(scale_amount,scale_amount)
	g.set_compact(compact_mode)
	if str(e.kind)=="form":g.apply_form(int(e.role),int(e.form),e.color)
	elif str(e.kind)=="signature":g.apply_signature(int(e.role),int(e.get("kit",0)),e.color)
	else:g.apply(int(e.card),int(e.role),e.color)
	return g
func _tile(parent:Control,e:Dictionary,x:float,y:float,w:float,h:float,ctx:String)->Button:
	var b:=Button.new();parent.add_child(b);b.position=Vector2(x,y);b.size=Vector2(w,h)
	b.focus_mode=Control.FOCUS_NONE;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var col:Color=e.color
	var st:StyleBoxFlat=host.tone(Color("#0c142335") if ctx=="strip" else Color("#1b2942"),Color.TRANSPARENT if ctx=="strip" else Color(col,.74),6 if ctx=="strip" else 8);st.set_border_width_all(0 if ctx=="strip" else 1)
	b.add_theme_stylebox_override("normal",st)
	b.add_theme_stylebox_override("hover",host.tone(Color("#20344ce8") if ctx=="strip" else Color("#3a4964"),col,6 if ctx=="strip" else 8))
	b.add_theme_stylebox_override("pressed",host.tone(Color("#465773"),col,8))
	b.mouse_entered.connect(func():_hover(b,e,ctx))
	b.mouse_exited.connect(func():_exit_hover(b))
	return b
func _rebuild_strip(entries:Array)->void:
	if tip_context=="strip":hide_tip()
	_clear_children(strip);strip_buttons.clear();strip_entries=entries;strip_visible_entries.clear()
	# Owner-requested lightweight ribbon: 28x31 logical hit tiles, no shared
	# background, no border grid, no nested rank capsules. Five pixels of air
	# between marks. The full inventory remains available for every owned skill.
	var tile_w:=28.
	var tile_h:=31.
	var gap:=5.5
	var limit:=maxi(1,floori((1256.+gap)/(tile_w+gap)))
	if entries.size()<=limit:
		strip_visible_entries=entries.duplicate()
	else:
		for i in limit-1:strip_visible_entries.append(entries[i])
		var more:=entries.size()-limit+1
		var hidden:=PackedStringArray()
		for i in range(limit-1,mini(entries.size(),limit+5)):
			hidden.append(str(entries[i].name)+" · ранг "+str(entries[i].rank))
		var tail:=" · ещё %d"%(more-hidden.size()) if more>hidden.size() else ""
		strip_visible_entries.append({"kind":"overflow","name":"Ещё %d навыков"%more,"class":"ИНВЕНТАРЬ","rank":"","total":"Tab — полный список всех взятых навыков","effect":"; ".join(hidden)+tail,"extra":"","color":DIM,"count":more})
	strip.size=Vector2(minf(1256.,maxf(tile_w,float(strip_visible_entries.size())*(tile_w+gap)-gap+2.)),32.)
	strip.visible=not entries.is_empty()
	for i in strip_visible_entries.size():
		var e:Dictionary=strip_visible_entries[i];var col:Color=e.color
		var b:=_tile(strip,e,1.+float(i)*(tile_w+gap),0.,tile_w,tile_h,"strip")
		if e.kind=="overflow":
			var more_label:Label=host.txt(b,"+"+str(e.count),0,1,tile_w,tile_h-2.,12,TEXT);host.center(more_label)
			more_label.add_theme_constant_override("outline_size",2);more_label.add_theme_color_override("font_outline_color",BASE)
		else:
			# Actual motif occupies ~21 logical px; decorative disc/arc removed in compact mode.
			_glyph(b,e,(tile_w-74.*.40)*.5,-2.,.40,true)
			var cls:Label=host.txt(b,("К" if e["class"]=="КЛАССОВОЕ" else ("Л" if e["class"]=="ЛИЧНОЕ" else "О")),1,0,10,12,8,col)
			cls.add_theme_constant_override("outline_size",2);cls.add_theme_color_override("font_outline_color",BASE)
			var rank:Label=host.txt(b,str(e.rank),1,19,tile_w-2.,13,11,TEXT)
			rank.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			rank.add_theme_constant_override("outline_size",3);rank.add_theme_color_override("font_outline_color",BASE)
			var fs:=11;var f:Font=rank.get_theme_font("font")
			while fs>8 and f.get_string_size(rank.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>tile_w-3.:fs-=1
			rank.add_theme_font_size_override("font_size",fs)
		b.mouse_filter=Control.MOUSE_FILTER_STOP if held and not opened else Control.MOUSE_FILTER_IGNORE
		strip_buttons.append(b)

func set_inspect(value:bool)->void:
	if held==value:return
	held=value
	for b in strip_buttons:
		if is_instance_valid(b):b.mouse_filter=Control.MOUSE_FILTER_STOP if held and not opened else Control.MOUSE_FILTER_IGNORE
	if not held and tip_context in ["strip","offer"]:hide_tip()
	if held and not opened:_hover_current()
func set_offers(buttons:Array,data:Array)->void:
	offer_buttons=buttons;offer_entries=data
	if tip_context=="offer":hide_tip()
	if held and not opened:_hover_current()
func show_offer_hover(i:int)->void:
	if i<0 or i>=offer_buttons.size() or i>=offer_entries.size():return
	_hover(offer_buttons[i],offer_entries[i],"offer")
func offer_exited(i:int)->void:
	if i>=0 and i<offer_buttons.size():_exit_hover(offer_buttons[i])
func _hover_current()->void:
	var pos:=get_global_mouse_position()
	for i in strip_buttons.size():
		var b:Control=strip_buttons[i]
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):_hover(b,strip_visible_entries[i],"strip");return
	for i in offer_buttons.size():
		if i>=offer_entries.size():continue
		var b:Control=offer_buttons[i]
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):_hover(b,offer_entries[i],"offer");return
func _hover(b:Control,e:Dictionary,ctx:String)->void:
	if not is_instance_valid(b) or not b.is_visible_in_tree() or e.is_empty():return
	if ctx in ["strip","offer"] and (not held or opened):return
	if ctx=="inventory" and not opened:return
	if tip_anchor==b and tip.visible:return
	tip_anchor=b;tip_context=ctx;tip_serial+=1
	var serial:=tip_serial
	var col:Color=e.get("color",COMMON)
	tip.add_theme_stylebox_override("panel",host.glass(Color("#101a2efa"),col,15,8))
	tip_meta.text="ИНВЕНТАРЬ · ПОЛНЫЙ СПИСОК" if str(e.get("kind",""))=="overflow" else str(e.get("category",e.get("class","ОБЩЕЕ")))+"  ·  "+("Базовая атака" if str(e.get("rank",""))=="Б" else "Ранг "+str(e.get("rank","")))
	tip_meta.add_theme_color_override("font_color",col)
	tip_title.text=str(e.get("name",""))
	tip_total.text=str(e.get("total",""));tip_total.visible=not tip_total.text.is_empty()
	tip_effect.text=str(e.get("effect",""));tip_effect.visible=not tip_effect.text.is_empty()
	tip_extra.text=str(e.get("extra",""));tip_extra.visible=not tip_extra.text.is_empty()
	tip_extra.add_theme_color_override("font_color",col)
	tip.visible=true
	host.sound_action.emit("hover")
	call_deferred("_place_tip",serial)
func _place_tip(serial:int)->void:
	if serial!=tip_serial or not tip.visible or not is_instance_valid(tip_anchor):return
	tip_box.size=Vector2(398,0)
	var h:=maxf(100.,tip_box.get_combined_minimum_size().y+24.)
	tip.size=Vector2(430,h)
	var a:=tip_anchor.get_global_rect()
	var x:=a.position.x if a.position.x<640. else a.end.x-430.
	var y:=a.position.y-h-8.
	if y<8.:y=a.end.y+8.
	# The tooltip stays inside the logical 16:9 canvas, even over last/max-rank tile.
	tip.position=Vector2(clampf(x,8.,842.),clampf(y,8.,maxf(8.,712.-h)))
func _exit_hover(b:Control)->void:
	if tip_anchor==b:hide_tip()
func hide_tip()->void:
	tip_serial+=1;tip_anchor=null;tip_context=""
	if is_instance_valid(tip):tip.hide()

func toggle_inventory()->void:
	if opened:close_inventory();return
	if frame_cache.is_empty():return
	opened=true;inv.visible=true;hide_tip();inv_sig=""
	for b in strip_buttons:
		if is_instance_valid(b):b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_refresh_inventory();host.sound_action.emit("open");host.action.emit("inventory_state",true);host._sync_offer_visibility()
func close_inventory()->void:
	if not opened:return
	opened=false;inv.hide();hide_tip()
	for b in strip_buttons:
		if is_instance_valid(b):b.mouse_filter=Control.MOUSE_FILTER_STOP if held else Control.MOUSE_FILTER_IGNORE
	host.sound_action.emit("close");host.action.emit("inventory_state",false);host._sync_offer_visibility()
func pointer_over()->bool:
	return opened or (held and is_instance_valid(strip) and strip.visible and strip.get_global_rect().has_point(get_global_mouse_position()))

func _refresh_inventory()->void:
	if not opened or not frame_cache.get("players",{}).has(myid):return
	var roster:Array=[myid]
	for id in frame_cache.players:
		if int(id)!=myid:roster.append(id)
	var sig_parts:Array=[frame_cache.lv]
	for id in roster:
		var p:Dictionary=frame_cache.players[id]
		sig_parts.append([id,p.role,p.ranks,p.get("form_mask",0),p.get("weapon",0)])
	var key:=str(sig_parts)
	if inv_sig!=key:
		inv_sig=key;_rebuild_inventory(roster)
	for pane in inv_panes:
		var id:int=int(pane.id)
		if frame_cache.players.has(id):_update_stats(pane,frame_cache.players[id],int(frame_cache.lv))
func _rebuild_inventory(roster:Array)->void:
	if tip_context=="inventory":hide_tip()
	var saved_scroll:Dictionary={}
	for pane in inv_panes:
		if is_instance_valid(pane.scroll):saved_scroll[pane.id]=pane.scroll.scroll_vertical
		if is_instance_valid(pane.root):inv.remove_child(pane.root);pane.root.queue_free()
	inv_panes.clear();inv_rows.clear();inv_entries.clear()
	for i in roster.size():
		var id:int=int(roster[i]);var p:Dictionary=frame_cache.players[roster[i]]
		var single:=roster.size()==1
		var w:=900. if single else 594.
		var x:=190. if single else 38.+float(i)*610.
		var pane:=_make_pane(id,p,int(frame_cache.lv),Rect2(x,111,w,570))
		inv_panes.append(pane)
		if saved_scroll.has(id):pane.scroll.set_deferred("scroll_vertical",int(saved_scroll[id]))
func _make_pane(id:int,p:Dictionary,level:int,rect:Rect2)->Dictionary:
	var w:=rect.size.x;var role:int=int(p.role);var stats:Dictionary=U.build_stats(p,level)
	var root_panel:Panel=host.panel(inv,rect,Color("#162237"),Color("#526989"),17)
	host.picture(root_panel,host.portrait_thumbnail(role),12,12,70,70,true)
	host.txt(root_panel,str(H.HEROES[role].name)+"  ·  "+("ТЫ" if id==myid else "НАПАРНИК"),93,10,w-105,33,25,TEXT)
	host.txt(root_panel,str(stats.get("weapon_name",K.name_for(role,int(p.get("weapon",0)))))+"  ·  "+str(stats.get("ability_name",H.ability_name(role))),94,44,w-106,24,14,DIM)
	var hp_label:Label=host.txt(root_panel,"",94,70,w-116,19,13,TEXT)
	var hp:ProgressBar=host.bar(root_panel,94,91,w-107,6,Color("#ff95aa"))
	host.panel(root_panel,Rect2(11,107,w-22,161),Color("#0f192a"),Color("#3b4e6d"),12)
	var fields:Array=[]
	var col_w:float=(w-42.)*.5
	for i in 10:
		var lx:=21.+float(i%2)*col_w;var ly:=111.+float(floori(float(i)/2.))*26.
		var l:Label=host.txt(root_panel,"",lx,ly,col_w-8,25,14,TEXT)
		fields.append(l)
	host.txt(root_panel,"* Сравнение с ур. 1. Урон зависит от числа задетых врагов.",20,243,w-40,20,12,DIM)
	var entries:=_entries(p,level)
	host.txt(root_panel,("ВЗЯТЫЕ НАВЫКИ  ·  %d"%entries.size())+("  ·  Старые очки: %d"%int(p.get("migration_credits",0)) if int(p.get("migration_credits",0))>0 else "  ·  прокрутка"),14,273,w-28,25,15,COMMON)
	var scroll:=ScrollContainer.new();root_panel.add_child(scroll);scroll.position=Vector2(12,302);scroll.size=Vector2(w-24,252)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter=Control.MOUSE_FILTER_STOP;scroll.focus_mode=Control.FOCUS_NONE
	var list:=VBoxContainer.new();scroll.add_child(list);list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",6);list.mouse_filter=Control.MOUSE_FILTER_PASS
	var radius_text:=_radii_text(stats)
	var main_count:String=str(stats.get("attack_count_label",""))
	var event_labels:Dictionary={"pierce":"Снаряды","orb":"Снаряды","satellites":"Спутники","mirror":"Снаряды","twin":"Снаряды","supernova":"Сгустки","curse":"Цели","duet":"Импульсы","chain":"Цепи","root_chain":"Цепи","decoy":"Приманки","cone":"Удары","pulse":"Удары","whirlpool":"Зоны","line":"Удары","gravity":"Импульсы"}
	var secondary:float=float(stats.get("secondary_damage",0.))
	if not main_count.is_empty() or secondary>0.:
		var extra_label:=Label.new();list.add_child(extra_label);extra_label.text="ОСНОВНАЯ АТАКА  ·  "+str(event_labels.get(str(stats.get("attack_mode","")),main_count.capitalize()))+": "+str(int(stats.get("attack_count",1)))+((" · второй импульс %.1f"%secondary) if secondary>0. else "")
		extra_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;extra_label.add_theme_font_size_override("font_size",13);extra_label.add_theme_color_override("font_color",DIM);extra_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if not radius_text.is_empty():
		var radius_label:=Label.new();list.add_child(radius_label);radius_label.text="РАДИУСЫ: "+radius_text
		radius_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		radius_label.add_theme_font_size_override("font_size",13);radius_label.add_theme_color_override("font_color",DIM)
		radius_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for e in entries:
		var row:=_tile(list,e,0,0,w-48,54,"inventory")
		row.custom_minimum_size=Vector2(w-48,54);row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_glyph(row,e,3,6,.55)
		var title:Label=host.txt(row,str(e.name),52,3,w-173,25,16,TEXT)
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var one_line:=str(e.total).replace("\r", "").replace("\n", " · ")
		var total:Label=host.txt(row,one_line,52,28,w-173,22,13,DIM)
		total.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var class_text:Label=host.txt(row,U.category_short(-1 if e.kind=="signature" else int(e.card)),w-115,3,77,22,9,e.color);host.center(class_text)
		var rank:Label=host.txt(row,("БАЗА" if str(e.rank)=="Б" else "РАНГ "+str(e.rank)),w-115,27,77,23,13,e.color);host.center(rank)
		inv_rows.append(row);inv_entries.append(e)
	return {"id":id,"root":root_panel,"hp":hp,"hp_text":hp_label,"fields":fields,"scroll":scroll}
func _update_stats(pane:Dictionary,p:Dictionary,level:int)->void:
	var st:Dictionary=U.build_stats(p,level)
	pane.hp.max_value=float(p.maxhp);pane.hp.value=maxf(0.,float(p.hp))
	pane.hp_text.text="Здоровье %.0f / %.0f"%[maxf(0.,float(p.hp)),float(p.maxhp)]
	var conditional:=float(st.get("conditional_damage_bonus_pct",0.))
	var entries:Array=[
		"%.1f %s  (%+.0f%%*)"%[float(st.attack_damage),str(st.get("attack_damage_label","за удар")),float(st.get("damage_bonus_pct",0.))],
		"Удар %.1f  (%+.0f%%*)"%[float(st.get("attack_nominal_total",st.attack_damage)),float(st.get("damage_total_bonus_pct",st.get("damage_bonus_pct",0.)))],
		"Интервал основной атаки %.2f с"%float(st.attack_interval),
		"Скорость %.0f  (%+.0f%%*)"%[float(st.speed),float(st.get("speed_bonus_pct",0.))],
		"Сбор %.0f  ·  Дальность %.0f%s"%[float(st.magnet),float(st.reach),(" / %.0f"%float(st.effect_reach)) if absf(float(st.get("effect_reach",st.reach))-float(st.reach))>.01 else ""],
		"Крит %.0f%%  ·  ×%.1f"%[float(st.crit)*100.,float(st.crit_multiplier)],
		"Снижение получаемого урона %.1f%%"%(100.*float(st.damage_reduction)),
		"Темп модификаций ×%.2f"%U.cadence(p.ranks),
		"Здоровье +%.2f/с  ·  Ниже 35%%: урон +%.0f%%"%[float(st.regen),conditional],
		"Радиусы указаны под характеристиками"
	]
	for i in 10:
		var l:Label=pane.fields[i]
		l.text=entries[i]
		var fs:=15;var f:Font=l.get_theme_font("font")
		while fs>12 and f.get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>l.size.x-1.:fs-=1
		l.add_theme_font_size_override("font_size",fs)

