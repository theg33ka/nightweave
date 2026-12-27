extends Control
const Slot=preload("res://art/ability_slot.gd")
const Glyph=preload("res://art/upgrade_glyph.gd")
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
var popup:PanelContainer
var popup_text:Label
var tooltip_id:int=-999
func set_expanded(value:bool)->void:
	opened=value
	if not value and is_instance_valid(popup):popup.hide();tooltip_id=-999
func _process(_dt:float)->void:
	update_hover(get_global_mouse_position())
func update_hover(pointer:Vector2)->void:
	if not opened or not is_visible_in_tree() or context.is_empty():
		if is_instance_valid(popup):popup.hide();tooltip_id=-999
		return
	var hovered:=-999
	for id in slots:
		var item:Control=slots[id]
		if item.get_global_rect().has_point(pointer):
			hovered=int(id);break
	if hovered==-999:
		if is_instance_valid(popup):popup.hide();tooltip_id=-999
		return
	var values:=info(hovered,context)
	if not is_instance_valid(popup):
		popup=PanelContainer.new();add_child(popup);popup.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var style:=StyleBoxFlat.new();style.bg_color=Color("#101a2bf5");style.border_color=Color("#92b5c7");style.set_border_width_all(1);style.set_corner_radius_all(8)
		style.content_margin_left=12;style.content_margin_right=12;style.content_margin_top=9;style.content_margin_bottom=9
		popup.add_theme_stylebox_override("panel",style)
		popup_text=label("",15,Color("#edf5ff"));popup_text.custom_minimum_size=Vector2(314,0);popup.add_child(popup_text)
	popup_text.text=str(values[0])+"\n"+str(values[1])
	popup.position=Vector2(48,clampf(slots[hovered].global_position.y-global_position.y,0.,250.))
	popup.size=Vector2(338,0)
	popup.show();tooltip_id=hovered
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
		return ["Основная атака: "+H.ability_name(role),U.signature_description(p,level),"I"]
	if id==-2:return ["Доп. способность: Щит Нэмы","Автоматически блокирует один входящий удар и взрывается. Перезарядка %.2f с."%[U.guard_cycle(ranks)],"Щ"]
	var rank:=U.rnk(ranks,id)
	if U.is_trait(id):
		var n:=id-(U.TRAIT_START+2*role)
		return ["Доп. способность: "+U.title(id,role),("Откроется на уровне %d. "%[3,9][clampi(n,0,1)] if rank==0 else "Ранг %d. "%rank)+U.mechanic(id,role,rank,p,level),["II","III"][clampi(n,0,1)]]
	return [U.combat_category(id)+": "+U.readable_name(id,role),"Ранг %d. "%rank+U.mechanic(id,role,rank,p,level),str(id)]

func refresh(p:Dictionary,lv:int)->void:
	if p.is_empty():return
	context=p;level=lv
	var timers:Dictionary=p.get("abilities",{})
	var key:=str([p.role,p.weapon,p.form_mask,p.ranks,lv,timers.keys()])
	if sig!=key:
		sig=key
		for child in get_children():remove_child(child);child.queue_free()
		popup=null;popup_text=null;slots.clear()
		scroll=ScrollContainer.new();add_child(scroll);scroll.position=Vector2.ZERO;scroll.size=Vector2(48,405)
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.mouse_filter=Control.MOUSE_FILTER_IGNORE
		container=VBoxContainer.new();container.add_theme_constant_override("separation",1);scroll.add_child(container)
		for id in timers:
			var card:=int(id)
			var values:=info(card,p)
			var icon:=Slot.new();icon.pigment=Paint.PIGMENT[int(p.role)];icon.badge=str(values[2])
			slots[id]=icon
			var index:=-1
			var sheet:="skills"
			if card==-1:index=int(p.weapon)
			elif card==-2:index=0;sheet="guard"
			elif card==U.TRAIT_START+2*int(p.role):index=0;sheet="traits"
			elif card==U.TRAIT_START+2*int(p.role)+1:index=1;sheet="traits"
			var path:="res://assets/heroes/h%02d/%s.png"%[int(p.role)+1,sheet]
			if card>=0:icon.icon_texture=Glyph.icon_texture(card,int(p.role))
			if icon.icon_texture==null and index>=0 and ResourceLoader.exists(path):
				var atlas:=AtlasTexture.new();atlas.atlas=load(path) as Texture2D;atlas.region=Rect2(index*48,0,48,48);icon.icon_texture=atlas
			container.add_child(icon)
	for id in timers:
		if slots.has(id):slots[id].set_timer(timers[id])
func pointer_over()->bool:
	return opened and Rect2(global_position,Vector2(48,405)).has_point(get_global_mouse_position())
