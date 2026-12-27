extends Control
const Slot=preload("res://art/ability_slot.gd")
const H=preload("res://src/heroes.gd")
const U=preload("res://src/upgrades.gd")
const K=preload("res://src/loadouts.gd")
const Paint=preload("res://art/hero_effects.gd")
var opened:=false
var context:Dictionary={}
var level:=1
var container:Container
var scroll:ScrollContainer
var slots:Dictionary={}
var sig:=""
func _ready()->void:
	position=Vector2(12,245);size=Vector2(296,390);mouse_filter=Control.MOUSE_FILTER_IGNORE
func set_expanded(value:bool)->void:
	if opened==value:return
	opened=value;sig="";refresh(context,level)
func label(text:String,fs:int,col:Color)->Label:
	var l:=Label.new();l.text=text;l.add_theme_font_size_override("font_size",fs);l.add_theme_color_override("font_color",col);l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l
func info(id:int,p:Dictionary)->Array:
	var role:=int(p.role)
	var ranks:Array=p.ranks
	if id==-1:
		var st:=U.build_stats(p,level)
		var base:=U.signature_base(role,int(p.weapon),0)
		var parts:=PackedStringArray(["Урон %.1f %s (%+.0f%%) · цикл %.2f с (%+.0f%%)"%[st.attack_damage,st.attack_damage_label,st.damage_bonus_pct,st.signature_cd,100.*(st.signature_cd/base-1.)]])
		parts.append_array(st.signature_details)
		for j in 3:
			if int(p.form_mask)&(1<<j):parts.append("Форма: "+str(H.HEROES[role].forms[j].name))
		return [H.ability_name(role),"; ".join(parts),"I"]
	if id==-2:return ["Защитный щит","Впитывает один удар. Цикл %.1f с · частота +%d%%."%[5.8/U.signature_frequency(ranks),7*U.rnk(ranks,13)],"Щ"]
	var rank:=U.rnk(ranks,id)
	if id>=U.TRAIT_START:
		var n:=id-(U.TRAIT_START+2*role)
		return [U.title(id,role),("Ур. %d · автоматическое открытие"%[3,9][clampi(n,0,1)] if rank==0 else "Ранг %d · "%rank+U.trait_summary(id,rank,p,level)),["II","III"][clampi(n,0,1)]]
	return [U.readable_name(id,role),"Ранг %d · "%rank+str(U.current_effect(id,role,rank,p,level).summary),str(id)]
func refresh(p:Dictionary,lv:int)->void:
	if p.is_empty():return
	context=p;level=lv
	var timers:Dictionary=p.get("abilities",{})
	var key:=str([p.role,p.weapon,p.form_mask,p.ranks,lv,opened,timers.keys()])
	if sig!=key:
		sig=key
		for child in get_children():remove_child(child);child.queue_free()
		slots.clear()
		scroll=ScrollContainer.new();add_child(scroll);scroll.position=Vector2.ZERO;scroll.size=Vector2(296.,390.) if opened else Vector2(124.,390.)
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO if opened else ScrollContainer.SCROLL_MODE_DISABLED
		scroll.mouse_filter=Control.MOUSE_FILTER_STOP if opened else Control.MOUSE_FILTER_IGNORE
		if opened:
			container=VBoxContainer.new();container.add_theme_constant_override("separation",6)
			container.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			scroll.add_child(container)
			container.add_child(label("СПОСОБНОСТИ  ·  ALT",13,Color("#a8f4df")))
		else:
			var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",4);grid.add_theme_constant_override("v_separation",4)
			container=grid;scroll.add_child(grid)
		for id in timers:
			var card:=int(id)
			var values:=info(card,p)
			var icon:=Slot.new();icon.pigment=Paint.PIGMENT[int(p.role)];icon.badge=str(values[2])
			slots[id]=icon
			if opened:
				var box:=PanelContainer.new();container.add_child(box);box.mouse_filter=Control.MOUSE_FILTER_IGNORE
				var style:=StyleBoxFlat.new();style.bg_color=Color("#101a2be8");style.border_color=Color("#50617a");style.set_border_width_all(1);style.set_corner_radius_all(8)
				style.content_margin_left=6;style.content_margin_right=6;style.content_margin_top=3;style.content_margin_bottom=5
				box.add_theme_stylebox_override("panel",style)
				var v:=VBoxContainer.new();v.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.add_child(v)
				var row:=HBoxContainer.new();row.mouse_filter=Control.MOUSE_FILTER_IGNORE;v.add_child(row);row.add_child(icon)
				var name_label:=label(str(values[0]),15,Color("#eaf2ff"));name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(name_label)
				var detail:=label(str(values[1]),12,Color("#b2bed7"));v.add_child(detail)
			else:container.add_child(icon)
	for id in timers:
		if slots.has(id):slots[id].set_timer(timers[id])
func pointer_over()->bool:
	return opened and Rect2(global_position,size).has_point(get_global_mouse_position())
