extends CanvasLayer
signal action(cmd:String,value:Variant)
signal sound_action(kind:String)
const HeroData=preload("res://src/heroes.gd")
const Sim=preload("res://src/simulation.gd")
const Weapons=preload("res://src/weapons.gd")
const Kits=preload("res://src/loadouts.gd")
const Upgrades=preload("res://src/upgrades.gd")
const Glyph=preload("res://art/upgrade_glyph.gd")
const HeroFX=preload("res://art/hero_effects.gd")
const Keepsake=preload("res://src/watch_keepsake.gd")
const MenuPaint=preload("res://src/menu_paint.gd")
const InspectUI=preload("res://src/inspect_ui.gd")
const AbilityRail=preload("res://src/ability_rail.gd")
const Sound=preload("res://src/sfx.gd")
const CLASS_COMMON:=Color("#a8e8d0")
const CLASS_PERSONAL:=Color("#75d9fb")
const CLASS_EVOLUTION:=Color("#e4b5ff")
const BG:=Color("#0c1020")
const PANEL:=Color("#161d30")
const LINE:=Color("#3a4664")
const INK:=Color("#f1f3ff")
const DIM:=Color("#b2bed7")
const MINT:=Color("#a8f4df")
const CORAL:=Color("#ff95aa")
const FORM_SUMMARIES:=[
	["Удар по приблизившемуся врагу","Второй импульс и щит для друга","Полоса света между двумя щитами"],
	["Повторный разряд из прежней позиции","Две новые цели в конце цепи","Разряд бьёт врагов на обратном пути"],
	["Спутник бьёт врагов на орбите буя","Буй исчезает, отбрасывая врагов","Два буя и действующее поле между ними"],
	["Два возвращающихся гребня","Обратная волна собирает опыт","Волна делает крюк к другу или врагам"],
	["Внешнее кольцо на 52% силы","Убитые аурой враги взрываются","Каждый третий импульс взрывается"],
	["Двойник останавливает врагов","Теневая лиса проносится по врагам","Два двойника замыкают ловушку"],
	["Вторая волна от друга или цели","Удар любой героини активирует метку","Кольцо превращается в длинный луч"],
	["Звезда взрывается в точке прицела","Дополнительный слабый луч","Цикл луча короче на 28%"]
]
var display_font:FontVariation
var hero_ability_title:Label
var hero_ability_desc:Label
var hero_markers:Array=[]
var hero_stats:Array=[]
var form_names:Array=[]
var card_categories:Array=[]
var card_accents:Array=[]
var upgrade_footer:Label
var card_deltas:Array=[]
var card_evolutions:Array=[]
var card_impacts:Array=[]
var card_flavors:Array=[]
var card_action_notes:Array=[]
var wait_panel:Control
var wait_note:Label
var waiting_prev:=false
var focused_offer:=false
var build_stats_signature:=""
var ability_hud:Label
var build_stats_label:Label
var partner_panel:Control
var partner_bar:ProgressBar
var menu_saved:=false
var settings_focus:Dictionary={}
var settings_previous:Control
var inspector:Control
var ability_rail:Control
var upgrade_phase:=false
var upgrade_pending:=false
var wait_status:Label
var inventory_wait:Label
var last_pause_status:Dictionary={}
var offer_rail:Control
var offer_tip_data:Array=[]
var own_offer_visible:=false
var inspect_held:=false
var base:Control
var sheet:Control
var hud:Control
var veil:Control
var role:=0
var role_buttons:Array=[]
var hero_portrait:TextureRect
var hero_title:Label
var hero_caption:Label
var hero_desc:Label
var form_labels:Array=[]
var card_desc:Array=[]
var card_titles:Array=[]
var card_tiers:Array=[]
var card_ranks:Array=[]
var card_glyphs:Array=[]
var upgrade_overlay:Control
var upgrade_info:Label
var upgrade_portrait:TextureRect
var upgrade_last_signature:=""
var menu_art:Control
var branch_title:Label
var branch_body:Label
var branch_panel:Control
var hero_cache:Dictionary={}
var ip:LineEdit
var lan_select:OptionButton
var lan_rows:Array=[]
var lan_address:=""
var lan_port:=0
var message:Label
var mode:Label
var hpbar:ProgressBar
var xpbar:ProgressBar
var health:Label
var score:Label
var state_label:Label
var hint:Label
var level_label:Label
var slots:Array=[]
var cards:Control
var veil_head:Label
var veil_note:Label
var veil_count:Label
var veil_ready:Button
var ready_self:Label
var ready_peer:Label
var ready_players:Dictionary={}
var ready_myid:=1

func readiness(status:Dictionary)->Array:
	var own:=true
	var friend:=true
	var phase:=String(status.get("phase","live"))
	for id in ready_players:
		var row:Dictionary=ready_players[id]
		var ready:bool=bool(row.autoup) or (int(row.pending)<=0 and row.evolve.is_empty()) if phase=="upgrade" else true
		for blocker in status.get("blockers",[]):
			if int(blocker.peer)==int(id):ready=false
		if int(id)==ready_myid:own=ready
		else:friend=ready
	return [own,friend]

func readiness_text(status:Dictionary)->String:
	var flags:=readiness(status)
	return "Вы: "+("✓ готовы" if flags[0] else "○ не готовы")+("    ·    Друг: "+("✓ готов" if flags[1] else "○ не готов") if ready_players.size()>1 else "")

func _refresh_readiness()->void:
	if not playing or not is_instance_valid(ready_self):return
	var flags:=readiness(last_pause_status)
	ready_self.text="✓ ВЫ ГОТОВЫ" if flags[0] else "○ ВЫ НЕ ГОТОВЫ"
	ready_self.add_theme_color_override("font_color",MINT if flags[0] else CORAL)
	ready_peer.visible=ready_players.size()>1
	ready_peer.text="✓ ДРУГ ГОТОВ" if flags[1] else "○ ДРУГ НЕ ГОТОВ"
	ready_peer.add_theme_color_override("font_color",MINT if flags[1] else CORAL)
	inventory_wait.text=readiness_text(last_pause_status)+"  ·  ЛКМ — напомнить"
var armory:=0
var gear_buttons:Array=[]
var gear_desc:Label
var gear_stats:Label
var hud_portrait:TextureRect
var hud_role:=-1
var milestone:Label
var partner:Label
var defeat_panel:Control
var gear_hud:Label
var build_summary:Label
var shortcuts:Control
var audio_muted:=false
var audio_levels:Dictionary=Sound.DEFAULT_LEVELS.duplicate()
var settings_mute:Button
var settings_wide:Button
var audio_sliders:Dictionary={}
var audio_value_labels:Dictionary={}

func settings_open()->bool:return is_instance_valid(shortcuts)

func set_audio_settings(muted:bool,values:Dictionary,wide:bool)->void:
	audio_muted=muted;audio_levels=Sound.normalize_levels(values);fullscreen=wide
	if is_instance_valid(settings_mute):settings_mute.text="ЗВУК · "+("ВЫКЛ" if muted else "ВКЛ")
	if is_instance_valid(settings_wide):settings_wide.text="ПОЛНЫЙ ЭКРАН · "+("ВКЛ" if wide else "ВЫКЛ")
	for key in audio_sliders:
		if not is_instance_valid(audio_sliders[key]):continue
		audio_sliders[key].set_value_no_signal(float(audio_levels[key])*100.)
		audio_value_labels[key].text="%d%%"%roundi(float(audio_levels[key])*100.)
var fullscreen:=false
var playing:=false
var last_status:Dictionary={}
var cycle_names:=["Тихий час","Шорох крыльев","Густая тьма","Передышка"]
func _ready()->void:
	display_font=FontVariation.new()
	display_font.base_font=ThemeDB.fallback_font
	display_font.variation_embolden=0.0
	base=Control.new()
	add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	base.offset_left=-640.;base.offset_right=640.;base.offset_top=-360.;base.offset_bottom=360.
	get_viewport().size_changed.connect(_layout_edges)
	base.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _layout_edges()->void:
	if not playing or not is_instance_valid(hud):return
	var extra:Vector2=(get_viewport().get_visible_rect().size-Vector2(1280,720))*.5
	var player:=hud.get_node_or_null("PlayerHUD") as Control
	if player:player.position=Vector2(12,12)-extra
	if is_instance_valid(partner_panel):partner_panel.position=Vector2(970,12)+Vector2(extra.x,-extra.y)
	var timer:=hud.get_node_or_null("TimerHUD") as Control
	if timer:timer.position=Vector2(516,12)-Vector2(0,extra.y)
	branch_panel.position=Vector2(12,133)-extra
	ability_hud.position=Vector2(16,126)-extra
	hint.position=Vector2(15,685)+Vector2(-extra.x,extra.y)
	if is_instance_valid(ability_rail):ability_rail.position=Vector2(12,245)-extra

func tone(fill:Color,edge:Color,radius:int=10)->StyleBoxFlat:
	var st:=StyleBoxFlat.new()
	st.bg_color=fill
	st.border_color=edge
	st.set_border_width_all(1)
	st.set_corner_radius_all(radius)
	st.corner_detail=10
	st.anti_aliasing=true
	st.anti_aliasing_size=1.
	st.content_margin_left=12.;st.content_margin_right=12.;st.content_margin_top=3.;st.content_margin_bottom=3.
	return st
func glass(fill:Color,edge:Color,radius:int=16,shadow:int=8)->StyleBoxFlat:
	var st:=tone(fill,edge,radius)
	st.shadow_color=Color("#00000055")
	st.shadow_size=shadow
	st.shadow_offset=Vector2(0,4)
	return st
func panel(parent:Control,rect:Rect2,fill:Color=PANEL,edge:Color=LINE,r:int=16)->Panel:
	var p:=Panel.new()
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(p);p.position=rect.position;p.size=rect.size
	p.add_theme_stylebox_override("panel",glass(fill,edge,r,6) if r>=10 else tone(fill,edge,r))
	return p
func txt(parent:Control,s:String,x:float,y:float,w:float,h:float,fs:int,col:Color=INK)->Label:
	var l:=Label.new()
	l.text=s;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.clip_text=true
	parent.add_child(l);l.position=Vector2(x,y);l.size=Vector2(w,h)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",col)
	return l
func _wrap_label(l:Label,top:bool=true)->void:
	l.clip_text=false
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if top:l.vertical_alignment=VERTICAL_ALIGNMENT_TOP
func fit_link_context(l:Label)->void:
	# Active links sometimes include both their threshold and a full effect
	# description. Give three full lines before the footer and shrink only
	# exceptional longer strings to a measured 12px; no clipping or ellipsis.
	var font:=l.get_theme_font("font")
	var fs:=13
	while fs>12 and font.get_multiline_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,318.,fs).y>56.:
		fs-=1
	l.add_theme_font_size_override("font_size",fs)

func fit_title(l:Label)->void:
	# Two ways to keep actual semantic names intact: use the native 23px
	# single line when it fits, then reduce only the exceptional long name.
	# No clipping, no replacement of the actual name with ellipsis.
	var f:Font=l.get_theme_font("font")
	var fs:=23
	while fs>17 and f.get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>330.:
		fs-=1
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.clip_text=true
	l.add_theme_font_size_override("font_size",fs)
	l.size=Vector2(334,48)
func center(l:Label)->void:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
func btn(parent:Control,s:String,x:float,y:float,w:float,h:float,fn:Callable,primary:bool=false,with_sound:bool=true)->Button:
	var b:=Button.new()
	b.text=s;b.focus_mode=Control.FOCUS_ALL;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	parent.add_child(b);b.position=Vector2(x,y);b.size=Vector2(w,h)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color",BG if primary else INK)
	b.add_theme_color_override("font_hover_color",BG if primary else MINT)
	b.add_theme_color_override("font_focus_color",BG if primary else INK)
	b.add_theme_color_override("font_pressed_color",BG if primary else INK)
	b.add_theme_color_override("font_disabled_color",Color("#838eaa"))
	var normal:=glass(MINT if primary else Color("#242d44"),Color("#c1fae9") if primary else LINE,13,4)
	if primary:normal.set_border_width_all(2)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",glass(Color("#c5ffe9") if primary else Color("#34425b"),MINT,13,5))
	b.add_theme_stylebox_override("pressed",tone(Color("#86cdbb") if primary else Color("#445372"),MINT,13))
	b.add_theme_stylebox_override("disabled",tone(Color("#151c2d"),Color("#2b354d"),13))
	var focus:=tone(Color.TRANSPARENT,Color("#ffffff"),13)
	focus.set_border_width_all(2);focus.draw_center=false
	b.add_theme_stylebox_override("focus",focus)
	if with_sound:
		b.mouse_entered.connect(func():sound_action.emit("hover"))
		b.pressed.connect(func():sound_action.emit("select"))
	b.pressed.connect(fn)
	return b
func focus_row(items:Array)->void:
	for i in items.size():
		var b:Control=items[i]
		if i>0:b.focus_neighbor_left=b.get_path_to(items[i-1])
		if i+1<items.size():b.focus_neighbor_right=b.get_path_to(items[i+1])
func section_label(parent:Control,text:String,x:float,y:float,w:float)->Label:
	return txt(parent,text,x,y,w,23,14,MINT)
func pill(parent:Control,text:String,x:float,y:float,w:float,h:float,c:Color=MINT)->Label:
	panel(parent,Rect2(x,y,w,h),Color(c,.105),Color(c,.44),int(h/2.))
	var l:=txt(parent,text,x+4,y,w-8,h,13,c);center(l)
	return l

func bar(parent:Control,x:float,y:float,w:float,h:float,col:Color)->ProgressBar:
	var b:=ProgressBar.new()
	b.show_percentage=false;b.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(b)
	b.position=Vector2(x,y);b.size=Vector2(w,h)
	var track:=tone(Color("#30384d"),Color("#30384d"),int(h/2.))
	var filled:=tone(col,col,int(h/2.))
	for st in [track,filled]:
		st.set_border_width_all(0);st.content_margin_left=0.;st.content_margin_right=0.;st.content_margin_top=0.;st.content_margin_bottom=0.
	b.add_theme_stylebox_override("background",track)
	b.add_theme_stylebox_override("fill",filled)
	return b

func layer_control(parent:Control)->Control:
	var n:=Control.new()
	parent.add_child(n);n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return n
func clear()->void:
	for child in base.get_children():base.remove_child(child);child.queue_free()
	sheet=null;hud=null;veil=null;defeat_panel=null;playing=false;lan_select=null;lan_rows.clear();lan_address="";lan_port=0;role_buttons.clear();gear_buttons.clear();hud_role=-1;slots.clear();last_status.clear();form_labels.clear();card_desc.clear();card_titles.clear();card_tiers.clear();card_ranks.clear();card_glyphs.clear();upgrade_last_signature=""
	hero_markers.clear();hero_stats.clear();form_names.clear();card_categories.clear();card_accents.clear();card_deltas.clear();card_evolutions.clear();card_impacts.clear();card_flavors.clear();card_action_notes.clear();settings_focus.clear();settings_previous=null;shortcuts=null;settings_mute=null;settings_wide=null;audio_sliders.clear();audio_value_labels.clear();waiting_prev=false;focused_offer=false;build_stats_signature=""
	inspector=null;offer_rail=null;own_offer_visible=false;inspect_held=false;offer_tip_data.clear()

func portrait(index:int)->Texture2D:
	if hero_cache.has(index):return hero_cache[index]
	var path:="res://assets/heroes/h%02d/portrait.png"%(index+1)
	var tex:Texture2D=load(path) if ResourceLoader.exists(path) else null
	hero_cache[index]=tex
	return tex
func portrait_thumbnail(index:int)->Texture2D:
	var texture:Texture2D=portrait(index)
	if texture==null:return null
	var top:=AtlasTexture.new()
	top.atlas=texture
	var side:=float(texture.get_width())
	top.region=Rect2(0,0,side,minf(side,float(texture.get_height())))
	return top
func picture(parent:Control,tex:Texture2D,x:float,y:float,w:float,h:float,covered:bool=false)->TextureRect:
	var img:=TextureRect.new()
	parent.add_child(img);img.position=Vector2(x,y);img.size=Vector2(w,h)
	img.texture=tex;img.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if covered else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return img
func menu(saved:bool,note:String="",address:String="",muted:bool=false,wide:bool=false)->void:
	fullscreen=wide;menu_saved=saved;audio_muted=muted
	clear()
	sheet=layer_control(base)
	var paint:=MenuPaint.new();sheet.add_child(paint);paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);menu_art=paint
	txt(sheet,"NIGHTWEAVE",82,20,550,44,37)
	txt(sheet,"НОЧНАЯ ВАХТА    /    БЕСКОНЕЧНЫЙ ЗАБЕГ",84,59,700,25,15,DIM)
	pill(sheet,"1–2 ИГРОКА  ·  СОЛО / КООП",944,31,306,35,MINT)
	# Fixed 1280x720 logical canvas, existing stretch keep preserves the safe edges.
	panel(sheet,Rect2(27,104,810,589),Color("#121a2bf2"),Color("#455270"),22)
	section_label(sheet,"01   /   ВЫБЕРИ ГЕРОИНЮ",48,115,739)
	for n in range(8):
		var h:int=n
		var b:=btn(sheet,"",48+h*96,145,91,112,func():pick_role(h))
		b.tooltip_text=HeroData.HEROES[h].text+"\n"+HeroData.ability_name(h)+" — "+HeroData.ability_description(h)
		picture(b,portrait_thumbnail(h),5,5,81,78,true)
		var l:=txt(b,HeroData.HEROES[h].name,4,83,83,24,17)
		center(l)
		var mark:=panel(b,Rect2(67,5,19,19),Color("#183f39"),MINT,9)
		var check:=txt(mark,"✓",0,0,19,19,15,MINT);center(check)
		mark.hide();hero_markers.append(mark)
		role_buttons.append(b)
	focus_row(role_buttons)
	# The selected heroine has a large original portrait, plain-language power and clear evolution path.
	panel(sheet,Rect2(48,271,768,352),Color("#0d1426"),Color("#465373"),17)
	panel(sheet,Rect2(60,283,244,326),Color("#1b2541"),Color("#465373"),15)
	hero_portrait=picture(sheet,portrait(role),66,288,232,316,true)
	hero_title=txt(sheet,"",323,281,475,42,38)
	hero_caption=txt(sheet,"",325,325,470,25,16,MINT)
	hero_desc=txt(sheet,"",325,352,468,49,15,DIM);hero_desc.hide()
	section_label(sheet,"ОСНОВНАЯ АТАКА  ·  ЛИЧНАЯ СПОСОБНОСТЬ",325,351,466)
	hero_ability_title=txt(sheet,"",325,373,466,28,21,INK)
	hero_ability_desc=txt(sheet,"",325,403,466,67,15,DIM);_wrap_label(hero_ability_desc)
	for n in 3:
		var y:=472+n*47
		var l:=pill(sheet,["1","2","3"][n],324,y+4,38,34,MINT)
		l.add_theme_font_size_override("font_size",14)
		form_names.append(txt(sheet,"",370,y,426,21,14,MINT))
		var line:=txt(sheet,"",370,y+21,426,27,14,INK)
		form_labels.append(line)
	mode=txt(sheet,"",51,636,759,39,16,DIM);mode.hide()
	for i in 3:
		var x:=48+i*255
		panel(sheet,Rect2(x,636,246,43),Color("#1e2840"),Color("#3b4967"),13)
		var st:=txt(sheet,"",x+12,637,222,41,17,INK);center(st);hero_stats.append(st)
	# Right: preparation, one clear action, then distinct cooperative and saved paths.
	panel(sheet,Rect2(853,104,400,589),Color("#121a2bf5"),Color("#455270"),22)
	section_label(sheet,"02   /   ПОДГОТОВКА",875,116,355)
	txt(sheet,"Выйти в ночь",874,145,356,42,33)
	txt(sheet,"Вариант личной способности",875,190,355,25,16,DIM)
	for n in range(3):
		var k:=n
		var b:=btn(sheet,"",874+n*119,217,115,40,func():pick_gear(k))
		b.add_theme_font_size_override("font_size",14);gear_buttons.append(b)
	focus_row(gear_buttons)
	gear_desc=txt(sheet,"",876,263,350,64,14,INK);_wrap_label(gear_desc)
	gear_stats=txt(sheet,"",876,330,350,23,13,MINT)
	pick_role(clampi(role,0,7))
	var solo:=btn(sheet,"Играть соло",874,353,356,52,func():action.emit("solo",role),true)
	solo.name="PlaySolo"
	var host:=btn(sheet,"Создать кооп",874,415,174,43,func():action.emit("host",role));host.name="HostCoop"
	var cont:=btn(sheet,"Продолжить",1056,415,174,43,func():action.emit("continue",role));cont.name="Continue"
	cont.disabled=not saved
	txt(sheet,"Есть сохранённый забег" if saved else "Нет сохранённого забега",876,463,352,21,13,MINT if saved else DIM)
	panel(sheet,Rect2(875,492,354,1),LINE,LINE,0)
	section_label(sheet,"ПРИСОЕДИНИТЬСЯ К ДРУГУ",875,500,355)
	ip=LineEdit.new();sheet.add_child(ip);ip.position=Vector2(874,529);ip.size=Vector2(232,40)
	ip.placeholder_text="IP / имя хоста";ip.text=address;ip.add_theme_font_size_override("font_size",17)
	ip.add_theme_stylebox_override("normal",tone(BG,LINE,11));ip.add_theme_stylebox_override("focus",tone(BG,MINT,11))
	ip.text_submitted.connect(_join_requested)
	var join_btn:=btn(sheet,"Войти",1114,529,116,40,func():_join_requested(ip.text));join_btn.name="JoinCoop"
	lan_select=OptionButton.new();sheet.add_child(lan_select)
	lan_select.position=Vector2(874,576);lan_select.size=Vector2(356,38)
	lan_select.add_theme_font_size_override("font_size",15)
	lan_select.add_theme_stylebox_override("normal",tone(BG,LINE,11))
	lan_select.add_theme_stylebox_override("hover",tone(PANEL,MINT,11))
	lan_select.add_theme_stylebox_override("disabled",tone(BG,LINE,11))
	lan_select.add_item("LAN / Radmin · поиск комнат…")
	lan_select.disabled=true
	lan_select.item_selected.connect(_lan_selected)
	message=txt(sheet,note,876,617,352,34,13,CORAL);_wrap_label(message)
	if note.is_empty():
		message.text="Для игры вдвоём нужна общая сеть или Radmin VPN."
		message.add_theme_color_override("font_color",DIM)
	btn(sheet,"Настройки",874,653,174,30,func():settings(audio_muted))
	btn(sheet,"Выйти",1056,653,174,30,func():action.emit("quit",null))
	# Parent retains the same action signal, so old network/save logic is unchanged.
	role_buttons[role].focus_neighbor_bottom=solo.get_path()
	solo.focus_neighbor_left=role_buttons[role].get_path()
	solo.grab_focus()

func _join_requested(value:String)->void:
	var a:=value.strip_edges()
	action.emit("join",[a,role,lan_port if a==lan_address else 0])

func _lan_selected(index:int)->void:
	if index<=0 or index>lan_rows.size():return
	var room:Dictionary=lan_rows[index-1]
	lan_address=room.ip
	lan_port=int(room.port)
	ip.text=lan_address

func set_lan_rooms(rooms:Array)->void:
	if not is_instance_valid(lan_select) or rooms==lan_rows:return
	lan_rows=rooms.duplicate(true)
	lan_select.clear()
	lan_select.add_item("Найдено комнат: %d"%rooms.size() if not rooms.is_empty() else "Ищем комнаты в локальной сети…")
	lan_select.set_item_disabled(0,true)
	var selected:=0
	for i in rooms.size():
		var r:Dictionary=rooms[i]
		var name:String=HeroData.HEROES[int(r.role)].name
		lan_select.add_item("%s  |  %s  (1/2)"%[name,r.ip])
		if str(r.ip)==lan_address and int(r.port)==lan_port:selected=i+1
	lan_select.select(selected)
	lan_select.disabled=rooms.is_empty()

func pick_gear(n:int)->void:
	armory=clampi(n,0,2)
	for i in gear_buttons.size():
		var selected:bool=i==armory
		var b:Button=gear_buttons[i]
		var accent:Color=HeroFX.PIGMENT[role]
		b.text=Kits.short_name(role,i)
		b.tooltip_text=Kits.name_for(role,i)+" | "+Kits.desc(role,i)+" | "+Kits.stats(role,i)+" | Восстановление %.2f с"%Kits.recovery(role,i)
		b.add_theme_stylebox_override("normal",tone(Color("#41536d") if selected else Color("#202b3c"),accent if selected else LINE,11))
		b.add_theme_color_override("font_color",accent.lightened(.16) if selected else INK)
	if is_instance_valid(gear_desc):gear_desc.text=Kits.desc(role,armory)
	if is_instance_valid(gear_stats):gear_stats.text=Kits.stats(role,armory)
func close_settings()->void:
	if is_instance_valid(shortcuts):
		sound_action.emit("close")
		shortcuts.queue_free();shortcuts=null
		settings_mute=null;settings_wide=null;audio_sliders.clear();audio_value_labels.clear()
		action.emit("audio_settings_closed",null)
	for c in settings_focus:
		if is_instance_valid(c):c.focus_mode=settings_focus[c]
	settings_focus.clear()
	if is_instance_valid(settings_previous):settings_previous.grab_focus()

func _volume_row(key:String,title:String,y:float)->void:
	txt(shortcuts,title,292,y,240,30,17,INK)
	var slider:=HSlider.new()
	slider.name="Audio_"+key;slider.min_value=0.;slider.max_value=100.;slider.step=1.
	shortcuts.add_child(slider);slider.position=Vector2(520,y+3);slider.size=Vector2(407,28)
	slider.add_theme_stylebox_override("slider",tone(Color("#0c1424"),LINE,8))
	slider.add_theme_stylebox_override("grabber_area",tone(Color("#68b9a2"),Color.TRANSPARENT,8))
	slider.add_theme_stylebox_override("grabber_area_highlight",tone(MINT,Color.TRANSPARENT,8))
	slider.tooltip_text=title+"  ·  0–100%"
	slider.set_value_no_signal(float(audio_levels[key])*100.)
	var pct:=txt(shortcuts,"%d%%"%roundi(slider.value),935,y,57,30,16,MINT);center(pct)
	audio_sliders[key]=slider;audio_value_labels[key]=pct
	slider.value_changed.connect(func(value:float):
		audio_levels[key]=value/100.;pct.text="%d%%"%roundi(value)
		action.emit("audio_level",[key,value/100.]))

func settings(muted:bool)->void:
	if is_instance_valid(shortcuts):return
	audio_muted=muted
	action.emit("audio_settings_opened",null)
	sound_action.emit("open")
	settings_previous=get_viewport().gui_get_focus_owner()
	for found in base.find_children("*","Control",true,false):
		var c:Control=found
		if c.focus_mode!=Control.FOCUS_NONE:
			settings_focus[c]=c.focus_mode;c.focus_mode=Control.FOCUS_NONE
	shortcuts=layer_control(base);shortcuts.z_index=100
	var shade:=ColorRect.new();shortcuts.add_child(shade);shade.position=Vector2(-4096,-4096);shade.size=Vector2(9472,8912);shade.color=Color("#070a14db");shade.mouse_filter=Control.MOUSE_FILTER_STOP
	panel(shortcuts,Rect2(262,38,756,644),Color("#151d31"),Color("#617394"),24)
	section_label(shortcuts,"NIGHTWEAVE  /  ПРЕДПОЧТЕНИЯ",292,62,696)
	txt(shortcuts,"Настройки",290,88,696,44,33,INK)
	txt(shortcuts,"Громкость меняется сразу и сохраняется.",292,137,694,25,16,DIM)
	settings_mute=btn(shortcuts,"ЗВУК · "+("ВЫКЛ" if muted else "ВКЛ"),292,173,339,41,func():action.emit("mute",null))
	settings_wide=btn(shortcuts,"ПОЛНЫЙ ЭКРАН · "+("ВКЛ" if fullscreen else "ВЫКЛ"),647,173,339,41,func():action.emit("wide",null))
	panel(shortcuts,Rect2(282,228,716,284),Color("#0d1425"),LINE,13)
	_volume_row("master","Общая громкость",244)
	_volume_row("sfx","Эффекты / интерфейс",295)
	_volume_row("voices","Голоса героев и врагов",346)
	_volume_row("ambience","Окружение",397)
	_volume_row("music","Музыка",448)
	txt(shortcuts,"WASD — движение  ·  мышь — прицел  ·  F — автоатака",292,530,694,24,14,DIM)
	txt(shortcuts,"K — автоулучшения  ·  1–4 — выбор  ·  Esc — назад",292,557,694,24,14,DIM)
	btn(shortcuts,"Назад",292,602,694,46,close_settings,true)
	settings_mute.grab_focus()

func pick_role(which:int)->void:
	role=clampi(which,0,7)
	if role_buttons.size()!=8:return
	var hero:Dictionary=HeroData.HEROES[role]
	var accent:Color=HeroFX.PIGMENT[role]
	if is_instance_valid(menu_art) and menu_art.has_method("set_accent"):menu_art.set_accent(accent)
	for k in range(8):
		var selected:bool=k==role
		var st:=glass(Color("#35415f") if selected else Color("#1b253b"),accent if selected else Color("#3d4968"),11,4)
		st.set_border_width_all(2 if selected else 1)
		role_buttons[k].add_theme_stylebox_override("normal",st)
		# The chosen mark and stronger edge make the state independent of color.
		if k<hero_markers.size():hero_markers[k].visible=selected
	hero_portrait.texture=portrait(role)
	Keepsake.mount_on(hero_portrait,role,accent)
	hero_title.text=hero.name
	hero_caption.text=hero.subtitle
	hero_caption.add_theme_color_override("font_color",accent.lightened(.18))
	hero_desc.text=hero.text
	hero_ability_title.text=HeroData.ability_name(role)
	hero_ability_desc.text=HeroData.ability_description(role)+"\nНавыки: ур. 3/9 · Модификация: 1 из 3 на ур. 5."
	for n in range(3):
		form_names[n].text=hero.forms[n].name
		form_labels[n].text=FORM_SUMMARIES[role][n]
		form_labels[n].tooltip_text=hero.forms[n].description
	mode.text="Здоровье %d    ·    Скорость %d    ·    Сбор %d    ·    Одна форма: ур. 5"%[hero.hp,hero.speed,hero.magnet]
	if hero_stats.size()==3:
		hero_stats[0].text="Здоровье   %d"%hero.hp
		hero_stats[1].text="Скорость   %d"%hero.speed
		hero_stats[2].text="Радиус сбора   %d"%hero.magnet
	pick_gear(hero.weapon)

func lobby(is_host:bool,note:String)->void:
	clear();sheet=layer_control(base)
	var paint:=MenuPaint.new();sheet.add_child(paint);paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	txt(sheet,"NIGHTWEAVE",82,20,550,44,37)
	txt(sheet,"НОЧНАЯ ВАХТА   /   КООП",84,59,700,25,15,DIM)
	panel(sheet,Rect2(366,144,548,438),Color("#141d31"),Color("#5a7291"),26)
	pill(sheet,"СВЯЗЬ  ·  ЛОКАЛЬНАЯ СЕТЬ",397,162,200,30,MINT)
	txt(sheet,"Открыта комната" if is_host else "Подключаемся",397,198,480,53,35)
	txt(sheet,"Забег начнётся, когда оба игрока будут в комнате.",399,252,480,33,16,DIM)
	panel(sheet,Rect2(396,306,488,153),Color("#0e1426"),LINE,16)
	message=txt(sheet,note,410,323,460,122,19,INK);_wrap_label(message)
	var status:=txt(sheet,"Вы: в комнате" if is_host else "Вы: подключение",402,463,200,23,14,MINT);center(status)
	var other:=txt(sheet,"Друг: не подключён",606,463,275,23,14,CORAL);center(other)
	var back:=btn(sheet,"Назад в меню",396,491,488,54,func():action.emit("exit",null),true)
	back.grab_focus()

func selection_lobby(entries:Dictionary,my_id:int,note:String)->void:
	clear();sheet=layer_control(base)
	var paint:=MenuPaint.new();sheet.add_child(paint);paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	txt(sheet,"NIGHTWEAVE",48,19,700,48,37)
	pill(sheet,"КООП • ОБЩИЙ ВЫБОР",941,30,287,36,MINT)
	var mine:Dictionary=entries.get(my_id,{"role":-1,"arm":0,"ready":false,"locked":false})
	var other:Dictionary={}
	for key in entries:
		if int(key)!=my_id:other=entries[key]
	panel(sheet,Rect2(34,90,1212,588),Color("#141d31"),Color("#5a7291"),22)
	txt(sheet,"Героини",57,108,500,40,29)
	txt(sheet,note,578,109,640,35,16,DIM)
	for h in range(8):
		var taken:bool=int(other.get("role",-1))==h
		var selected:bool=int(mine.role)==h
		var button:=btn(sheet,"",57+h*146,160,137,190,func():action.emit("lobby_pick",[h,int(mine.arm)]),selected)
		button.name="LobbyHero%d"%h
		button.disabled=taken or bool(mine.locked)
		picture(button,portrait_thumbnail(h),7,8,123,128,true)
		var title:=txt(button,HeroData.HEROES[h].name,5,141,127,25,18,BG if selected else INK);center(title)
		var tag:=txt(button,"ДРУГ" if taken else ("ТЫ" if selected else "СВОБОДНА"),5,166,127,20,13,CORAL if taken else (BG if selected else MINT));center(tag)
		button.tooltip_text=HeroData.ability_name(h)+" — "+HeroData.ability_description(h)
	var chosen:=int(mine.role)
	panel(sheet,Rect2(57,367,697,223),Color("#0e1426"),LINE,15)
	txt(sheet,"ТВОЯ ГЕРОИНЯ" if chosen>=0 else "ВЫБЕРИ СВОБОДНУЮ ГЕРОИНЮ",74,377,660,29,17,MINT)
	if chosen>=0:
		txt(sheet,HeroData.ability_name(chosen),74,408,660,31,23)
		var desc:=txt(sheet,HeroData.ability_description(chosen),74,440,650,44,15,DIM);_wrap_label(desc)
		for slot in 3:
			var b:=btn(sheet,Kits.short_name(chosen,slot),74+slot*216,492,208,40,func():action.emit("lobby_pick",[chosen,slot]),int(mine.arm)==slot)
			b.disabled=bool(mine.locked);b.tooltip_text=Kits.desc(chosen,slot)
		txt(sheet,Kits.desc(chosen,int(mine.arm)),74,540,650,34,14,DIM)
	else:
		txt(sheet,"Один герой — один игрок. Выбор друга отмечен на карточке.",74,422,650,55,18,DIM)
	panel(sheet,Rect2(771,367,451,223),Color("#0e1426"),LINE,15)
	txt(sheet,"✓ НАПАРНИК ГОТОВ" if other.get("ready",false) else "○ НАПАРНИК НЕ ГОТОВ",790,377,412,29,17,MINT if other.get("ready",false) else CORAL)
	var other_role:=int(other.get("role",-1))
	if other_role>=0:
		picture(sheet,portrait_thumbnail(other_role),790,420,112,112,true)
		txt(sheet,HeroData.HEROES[other_role].name,915,418,290,38,28)
		txt(sheet,Kits.short_name(other_role,int(other.arm)),915,459,290,30,17,DIM)
	elif other.is_empty():txt(sheet,"Ждём подключения друга…",790,428,412,54,21,DIM)
	else:txt(sheet,"Друг выбирает героиню…",790,428,412,54,21,DIM)
	var back:=btn(sheet,"Назад",57,608,223,46,func():action.emit("exit",null))
	var ready:=btn(sheet,"Отменить готовность" if mine.ready else "Готова",771,608,451,46,func():action.emit("lobby_ready",not bool(mine.ready)),true)
	ready.name="LobbyReady";ready.disabled=chosen<0
	txt(sheet,"✓ ВЫ ГОТОВЫ · ЛКМ — напомнить" if mine.ready else "○ ВЫ НЕ ГОТОВЫ · выберите героиню",298,614,450,35,16,MINT if mine.ready else CORAL)

func notice(s:String)->void:
	if is_instance_valid(message):
		message.text=s
		message.add_theme_color_override("font_color",CORAL if not s.is_empty() else DIM)

func set_inspect(held:bool)->void:
	inspect_held=held
	if is_instance_valid(inspector):inspector.set_inspect(held)
	if is_instance_valid(ability_rail):ability_rail.set_expanded(held)
func inventory_open()->bool:
	return is_instance_valid(inspector) and inspector.opened
func toggle_inventory()->void:
	if not playing or not is_instance_valid(inspector):return
	inspector.toggle_inventory()
	_sync_offer_visibility()
func close_inventory()->void:
	if is_instance_valid(inspector):inspector.close_inventory()
	_sync_offer_visibility()
func wants_pointer()->bool:
	return not playing or inspect_held or inventory_open() or own_offer_visible or (is_instance_valid(veil) and veil.visible)
func pointer_over_game_ui()->bool:
	if not playing:return true
	if is_instance_valid(inspector) and inspector.pointer_over():return true
	if is_instance_valid(ability_rail) and ability_rail.pointer_over():return true
	return is_instance_valid(offer_rail) and offer_rail.is_visible_in_tree() and offer_rail.get_global_rect().has_point(offer_rail.get_global_mouse_position())
func _sync_offer_visibility()->void:
	if not is_instance_valid(upgrade_overlay):return
	upgrade_overlay.visible=(own_offer_visible or upgrade_pending or upgrade_phase) and not inventory_open() and not (is_instance_valid(veil) and veil.visible)
	if is_instance_valid(wait_panel):wait_panel.visible=upgrade_overlay.visible and not own_offer_visible
	if is_instance_valid(ability_rail):ability_rail.visible=not inventory_open() and not upgrade_overlay.visible
	if not upgrade_overlay.visible and is_instance_valid(inspector) and inspector.tip_context=="offer":inspector.hide_tip()
func _choose_rail(i:int)->void:
	if not own_offer_visible or inventory_open():return
	sound_action.emit("select")
	action.emit("upgrade",i)
func _offer_hover(i:int)->void:
	if is_instance_valid(inspector):inspector.show_offer_hover(i)
func _offer_exit(i:int)->void:
	if is_instance_valid(inspector):inspector.offer_exited(i)
func _fit_rail_text(l:Label,max_size:int,min_size:int,width:float)->void:
	var f:Font=l.get_theme_font("font");var fs:=max_size
	while fs>min_size and f.get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:fs-=1
	l.add_theme_font_size_override("font_size",fs)
func _fit_card_body(l:Label,maximum:int,minimum:int)->void:
	var font:Font=l.get_theme_font("font")
	var fs:=maximum
	while fs>minimum and font.get_multiline_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,l.size.x,fs).y>l.size.y-4.:fs-=1
	l.add_theme_font_size_override("font_size",fs)
func _fit_rail_delta(l:Label)->void:
	l.add_theme_font_size_override("font_size",13)
	l.clip_text=true;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible=2;l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;l.size=Vector2(264,41)
	var f:Font=l.get_theme_font("font");var fs:=13
	while fs>12 and f.get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>500.:fs-=1
	l.add_theme_font_size_override("font_size",fs)

func enter()->void:
	clear();playing=true;hud=layer_control(base)
	# Essential combat facts remain in a compact safe zone, not over the heroine.
	var player_panel:=panel(hud,Rect2(12,12,290,111),Color("#10182ae8"),Color("#526581"),15)
	player_panel.name="PlayerHUD"
	hud_portrait=picture(player_panel,null,8,8,58,58,true)
	panel(player_panel,Rect2(74,9,2,57),MINT,MINT,1)
	health=txt(player_panel,"",84,7,197,27,17,INK)
	hpbar=bar(player_panel,84,38,195,9,CORAL)
	xpbar=bar(player_panel,84,55,195,5,MINT)
	milestone=txt(player_panel,"",83,63,200,19,12,DIM)
	gear_hud=txt(player_panel,"",8,82,272,24,15,INK)
	var timer_panel:=panel(hud,Rect2(516,12,248,62),Color("#10182ae8"),Color("#435b78"),17)
	timer_panel.name="TimerHUD"
	state_label=txt(timer_panel,"",0,5,248,30,20,MINT);center(state_label)
	score=txt(timer_panel,"",0,33,248,22,14,DIM);center(score)
	partner_panel=panel(hud,Rect2(970,12,298,58),Color("#10182ae8"),Color("#526581"),15)
	partner=txt(partner_panel,"",14,5,270,27,15,INK);partner.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	partner_bar=bar(partner_panel,14,39,270,7,CORAL)
	partner_panel.hide()
	branch_panel=panel(hud,Rect2(12,133,290,108),Color("#10182ae8"),Color("#62718e"),14)
	branch_title=txt(branch_panel,"",11,7,268,26,15,MINT)
	branch_body=txt(branch_panel,"",11,35,268,66,14,INK);_wrap_label(branch_body)
	branch_panel.visible=false
	ability_hud=txt(hud,"",16,126,287,25,13,MINT)
	ability_hud.add_theme_constant_override("outline_size",4);ability_hud.add_theme_color_override("font_outline_color",BG)
	hint=txt(hud,"",15,685,1250,25,14,DIM)
	hint.add_theme_constant_override("outline_size",4);hint.add_theme_color_override("font_outline_color",BG)
	# R7: compact live right rail, no fullscreen shade, no focus stealing.
	upgrade_overlay=layer_control(hud)
	var shade:=ColorRect.new();upgrade_overlay.add_child(shade);shade.position=Vector2(-4096,-4096);shade.size=Vector2(9472,8912);shade.color=Color("#070a14db");shade.mouse_filter=Control.MOUSE_FILTER_STOP
	offer_rail=panel(upgrade_overlay,Rect2(34,89,1212,560),Color("#121a2cf8"),Color("#657897"),18)
	upgrade_portrait=picture(upgrade_overlay,null,52,115,42,42,true)
	level_label=txt(upgrade_overlay,"",114,114,1060,36,28,MINT)
	upgrade_info=txt(upgrade_overlay,"",114,152,1060,28,17,DIM)
	cards=layer_control(upgrade_overlay)
	for n in range(4):
		var i:=n
		var b:=btn(cards,"",52+n*296,183,288,448,func():_choose_rail(i),false,false)
		b.focus_mode=Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal",glass(Color("#1a2540"),MINT,12,4));slots.append(b)
		var accent_plate:=panel(b,Rect2(8,8,272,99),Color("#22304a55"),Color.TRANSPARENT,9)
		card_accents.append(accent_plate)
		var glyph:=Glyph.new();b.add_child(glyph);glyph.position=Vector2(18,19);glyph.size=Vector2(74,70);glyph.scale=Vector2.ONE;glyph.set_compact(true);card_glyphs.append(glyph)
		var tier:=txt(b,"",100,13,170,23,13,MINT);card_tiers.append(tier)
		var key:=pill(b,str(i+1),244,72,30,26,MINT);key.add_theme_font_size_override("font_size",16)
		var title:=txt(b,"",100,38,172,54,18,INK);title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;card_titles.append(title)
		var category:=txt(b,"",15,111,258,23,13,DIM);card_categories.append(category)
		var ranks:=txt(b,"",15,136,258,32,14,MINT);ranks.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;card_ranks.append(ranks)
		var delta:=txt(b,"",15,170,258,60,16,MINT);delta.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;card_deltas.append(delta)
		var desc:=txt(b,"",15,233,258,141,15,INK);desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;desc.vertical_alignment=VERTICAL_ALIGNMENT_TOP;card_desc.append(desc)
		var evo:=txt(b,"",15,377,258,64,13,DIM);evo.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;evo.vertical_alignment=VERTICAL_ALIGNMENT_TOP;card_evolutions.append(evo)
		# Large builds can affect more effects than fit in the card: the footer
		# scrolls, while the same complete list is also in the Alt tooltip.
		var impact:=RichTextLabel.new();b.add_child(impact)
		impact.position=Vector2(15,316);impact.size=Vector2(258,125)
		impact.bbcode_enabled=false;impact.scroll_active=true;impact.scroll_following=false
		impact.selection_enabled=false;impact.mouse_filter=Control.MOUSE_FILTER_PASS;impact.focus_mode=Control.FOCUS_NONE
		impact.add_theme_font_size_override("normal_font_size",12);impact.add_theme_color_override("default_color",MINT)
		impact.hide();card_impacts.append(impact)
		var flavor:=txt(b,"",0,0,1,1,12,DIM);flavor.hide();card_flavors.append(flavor)
	wait_panel=Control.new();upgrade_overlay.add_child(wait_panel);wait_panel.hide();wait_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var wait_card:=panel(wait_panel,Rect2(420,265,440,184),Color("#1a2540"),CLASS_EVOLUTION,12)
	var wait_title:=txt(wait_card,"ВЫБОР СДЕЛАН",12,20,416,32,20,MINT);center(wait_title)
	wait_status=txt(wait_card,"Ждём напарника…",14,64,412,97,17,INK);_wrap_label(wait_status,false);center(wait_status)
	upgrade_footer=txt(upgrade_overlay,"1–4 · выбрать улучшение",380,652,520,26,16,DIM);center(upgrade_footer)
	upgrade_overlay.visible=false;cards.visible=false

	# Existing deliberate shared pause gate, no new scene pause/input method here.
	veil=layer_control(base)
	var tint:=ColorRect.new();veil.add_child(tint);tint.position=Vector2(-4096,-4096);tint.size=Vector2(9472,8912);tint.color=Color("#080b16cf");tint.mouse_filter=Control.MOUSE_FILTER_STOP
	panel(veil,Rect2(320,130,640,460),Color("#151e32"),Color("#657897"),23)
	var eye:=txt(veil,"NIGHTWEAVE   /   ПАУЗА",351,152,578,27,15,MINT);center(eye)
	veil_head=txt(veil,"",351,185,578,49,32,INK);center(veil_head)
	veil_count=txt(veil,"",351,236,578,89,73,MINT);center(veil_count)
	veil_note=txt(veil,"",360,324,560,54,18,DIM);center(veil_note);_wrap_label(veil_note,false)
	build_summary=txt(veil,"",357,383,566,33,15,INK);center(build_summary)
	build_stats_label=txt(veil,"",354,418,572,54,15,MINT);center(build_stats_label);_wrap_label(build_stats_label,false)
	veil_ready=btn(veil,"Я готов",351,488,184,54,func():action.emit("ready",null),true)
	btn(veil,"Настройки",548,488,184,54,func():settings(audio_muted))
	btn(veil,"В меню",745,488,184,54,func():action.emit("exit",null))
	ready_self=txt(veil,"",354,550,274,28,15,MINT);center(ready_self)
	ready_peer=txt(veil,"",652,550,274,28,15,MINT);center(ready_peer)
	veil.visible=false
	ability_rail=AbilityRail.new();base.add_child(ability_rail)
	inspector=InspectUI.new();base.add_child(inspector);inspector.bind(self)
	inventory_wait=txt(hud,"Друг смотрит инвентарь · бой приостановлен",315,82,650,28,17,MINT);center(inventory_wait);inventory_wait.hide()
	upgrade_phase=false;upgrade_pending=false;last_pause_status={}
	_layout_edges()

func render(frame:Dictionary,myid:int,auto:bool,net_mode:String)->void:
	if not playing or not frame.get("players",{}).has(myid):return
	var p:Dictionary=frame.players[myid]
	ready_players=frame.players;ready_myid=myid
	_refresh_readiness()
	var time:=int(frame.t)
	if hud_role!=int(p.role):
		hud_role=int(p.role)
		hud_portrait.texture=portrait_thumbnail(hud_role)
	health.text="%s  %d/%d  ·  ур. %d"%[String(HeroData.HEROES[p.role].name).to_upper(),ceili(p.hp),int(p.maxhp),frame.lv]
	hpbar.max_value=p.maxhp;hpbar.value=p.hp
	var weapon:=int(p.get("weapon",0))
	gear_hud.text=Kits.short_name(int(p.role),weapon)+"  ·  "+("%.1f с"%float(p.reloading) if p.get("reloading",0)>0.01 else "ГОТОВА")
	partner.text=""
	partner_panel.visible=false
	for pid in frame.players:
		if int(pid)==myid:continue
		var b:Dictionary=frame.players[pid]
		partner_panel.visible=true
		partner_bar.max_value=float(b.maxhp);partner_bar.value=maxf(0.,float(b.hp))
		partner.text=String(HeroData.HEROES[b.role].name)+"  •  "+("НУЖНА ПОМОЩЬ • %d с рядом"%ceili(b.down) if b.down>0 else "%d / %d здоровья"%[ceili(b.hp),ceili(b.maxhp)])
	var rank_sum:=0
	for r in p.ranks:rank_sum+=r
	build_summary.text="Ур. %d    ·    Улучшений: %d    ·    Стражей побеждено: %d"%[frame.lv,rank_sum,frame.get("elite_kills",0)]
	var stat_signature:=str([p.ranks,p.get("weapon",0),p.get("form_mask",0),frame.lv])
	if stat_signature!=build_stats_signature:
		build_stats_signature=stat_signature
		var current_stats:Dictionary=Upgrades.build_stats(p,int(frame.lv))
		var active_count:=0
		for link in current_stats.active_synergies:
			if bool(link.get("active",false)):active_count+=1
		build_stats_label.text="Урон %.1f  ·  Цикл %.2f с  ·  Крит %.0f%%\nСкорость %.0f  ·  Личная сила %.1f  ·  Связок %d"%[current_stats.attack_damage,current_stats.attack_interval,current_stats.crit*100.,current_stats.speed,current_stats.signature_strength,active_count]
	xpbar.max_value=frame.threshold;xpbar.value=frame.xp
	var hero:Dictionary=HeroData.HEROES[p.role]
	var step:int=clampi(int(p.get("form",0)),0,1)
	var recent_index:int=p.get("form_recent",-1)
	var recent:bool=recent_index>=0 and recent_index<3 and p.get("form_age",999.)<7.
	var evolution:Array=p.get("evolve",[])
	var active_names:=PackedStringArray()
	for n in range(3):
		if (int(p.get("form_mask",0))&(1<<n))!=0:active_names.append(hero.forms[n].name)
	branch_title.text=("ФОРМА: "+hero.forms[recent_index].name if recent else ("ВЫБЕРИ ОДНУ ИЗ ТРЁХ ФОРМ" if not evolution.is_empty() else ("ФОРМА · УР. 5" if step==0 else "ФОРМА ВЫБРАНА")))
	var branch_size:=15
	var branch_font:=branch_title.get_theme_font("font")
	while branch_size>12 and branch_font.get_string_size(branch_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,branch_size).x>264.:
		branch_size-=1
	branch_title.add_theme_font_size_override("font_size",branch_size)
	branch_body.text=(hero.forms[recent_index].description if recent else ("Выбери одну модификацию до конца забега." if not evolution.is_empty() else (("Открыты: "+", ".join(active_names)) if not active_names.is_empty() else hero.subtitle+" · Модификация на уровне 5.")))
	branch_panel.visible=recent or not evolution.is_empty()
	ability_hud.visible=not branch_panel.visible
	ability_hud.text=HeroData.ability_name(int(p.role))+("  ·  Форма на ур. %d"%Sim.MILESTONES[step] if step==0 else "  ·  форма выбрана")
	milestone.text="Опыт %d%%  ·  Форма %d/1"%[clampi(roundi(100.*float(frame.xp)/maxf(1.,float(frame.threshold))),0,100),step]
	state_label.text="%02d:%02d   /   %s"%[int(time/60.),time%60,cycle_names[int(frame.season)%4]]
	score.text="%s   ·   Побеждено: %d"%[net_mode,frame.kills]
	hint.text="WASD · движение   F · прицел: %s   K · улучшения: %s   Alt · навыки   Tab · инвентарь   Esc · пауза"%["АВТО" if auto else "МЫШЬ + ЛКМ","АВТО" if p.autoup else "ВРУЧНУЮ"]
	if p.down>0:
		hint.text="Вахта окончена." if bool(frame.get("defeated",false)) or net_mode=="Соло" else "Ты повержена. Напарник должен оставаться рядом ещё %d с."%ceili(p.down)
	else:
		for pid in frame.players:
			if int(pid)!=myid and float(frame.players[pid].down)>0.:
				hint.text="Спаси напарника: подойди и оставайся рядом %d с. Если упадут оба — забег окончен."%ceili(frame.players[pid].down)
				break
	var hero_pick:bool=not evolution.is_empty()
	var has_offer:bool=hero_pick or (p.pending>0 and p.cards.size()>0)
	upgrade_pending=bool(frame.get("selection_pending",false))
	var was_offer:=own_offer_visible
	own_offer_visible=has_offer
	cards.visible=has_offer
	if has_offer and not was_offer:sound_action.emit("open")
	elif was_offer and not has_offer:sound_action.emit("close")
	_sync_offer_visibility()
	if has_offer:
		upgrade_portrait.texture=hud_portrait.texture
		level_label.text="ВЫБЕРИ 1 МОДИФИКАЦИЮ" if hero_pick else "УСИЛЕНИЯ · УР. %d"%int(frame.lv)
		var friend_ready:=true
		for pid in frame.players:
			if int(pid)!=myid:
				var q:Dictionary=frame.players[pid]
				friend_ready=bool(q.autoup) or (int(q.pending)<=0 and q.evolve.is_empty())
		upgrade_info.text=("Пауза · 1-3" if hero_pick else "Пауза · выборов: %d"%int(p.pending))+"    ·    "+readiness_text({"phase":"upgrade","blockers":last_pause_status.get("blockers",[])})
		if not hero_pick and int(p.get("migration_credits",0))>0:
			upgrade_info.text="Старые очки: %d · +1 ранг · 1 / 2 / 3 / 4"%int(p.migration_credits)
		var signature:=str([hero_pick,evolution,p.cards,p.get("card_rarity",[]),p.get("offer_seq",0),p.ranks,p.role,p.get("weapon",0),p.get("form_mask",0),p.get("migration_credits",0),frame.lv])
		if signature!=upgrade_last_signature:
			upgrade_last_signature=signature
			offer_tip_data.clear()
			for i in range(4):
				slots[i].position.x=(200 if hero_pick else 52)+i*296
				slots[i].visible=i<evolution.size() if hero_pick else i<p.cards.size()
				if not slots[i].visible:offer_tip_data.append({});continue
				var rarity_color:Color=CLASS_EVOLUTION
				var class_color:Color=CLASS_EVOLUTION
				var card:=Upgrades.TRANSFORM
				var tip_data:Dictionary={}
				var affected_offer:=false
				if hero_pick:
					var form_index:=int(evolution[i]);var form:Dictionary=hero.forms[form_index]
					card_tiers[i].text="1 ИЗ 3  ·  КЛАССОВОЕ"
					card_categories[i].text="КЛАССОВОЕ · "+str(hero.name)
					card_titles[i].text=form.name
					card_flavors[i].text=HeroData.ability_name(int(p.role))
					card_ranks[i].text="Форма %d → %d  ·  до конца забега"%[step,step+1]
					card_deltas[i].text=FORM_SUMMARIES[int(p.role)][form_index]
					card_desc[i].text=form.description;card_evolutions[i].text="Сохраняется до конца забега"
					card_glyphs[i].apply_form(int(p.role),form_index,class_color)
					tip_data={"name":form.name,"class":"КЛАССОВОЕ","rank":str(step)+" → "+str(step+1),"total":"Новая форма: "+card_deltas[i].text,"effect":form.description,"extra":"Сохраняется до конца забега","color":class_color}
				else:
					card=int(p.cards[i])
					if not Upgrades.allowed_for(card,int(p.role)):
						slots[i].visible=false;offer_tip_data.append({});continue
					var rarities:Array=p.get("card_rarity",[])
					var rarity:=clampi(int(rarities[i]) if i<rarities.size() else 0,0,3)
					rarity_color=Upgrades.RARITY_COLORS[rarity]
					var tag:=Upgrades.class_tag(card,int(p.role))
					var class_tag:="КЛАССОВОЕ" if tag=="class" else ("ЛИЧНОЕ" if tag=="personal" else "ОБЩЕЕ")
					class_color=CLASS_EVOLUTION if class_tag=="КЛАССОВОЕ" else (CLASS_PERSONAL if class_tag=="ЛИЧНОЕ" else CLASS_COMMON)
					var rank:=int(p.ranks[card])
					var view:Dictionary=Upgrades.presentation(card,int(p.role),rank,rarity,p,int(frame.lv))
					var current:Dictionary=Upgrades.current_effect(card,int(p.role),rank,p,int(frame.lv))
					affected_offer=not str(view.get("affected","")).is_empty()
					card_tiers[i].text=Upgrades.RARITY_NAMES[rarity].to_upper()+" · "+class_tag
					card_categories[i].text=class_tag+" · "+(str(hero.name) if class_tag=="КЛАССОВОЕ" else str(view.category))
					card_titles[i].text=str(view.name)
					card_flavors[i].text=Upgrades.title(card,int(p.role))
					card_ranks[i].text="Преображение" if card==Upgrades.TRANSFORM else "Ранг %d → %d  (+%d)%s"%[rank,int(view.after_rank),int(view.grant),("" if bool(view.get("uncapped",false)) else "  ·  макс. %d"%int(view.cap))]
					card_deltas[i].text=str(view.delta);card_desc[i].text=str(view.effect);card_evolutions[i].text=str(view.evolution)
					# Class traits include the rank transition in their authoritative delta.
					# It is already printed above; removing only that redundant prefix keeps
					# the live rail readable. The Alt tooltip retains the complete original.
					if card_deltas[i].text.begins_with("Ранг ") and card_deltas[i].text.find(": ")>=0:
						card_deltas[i].text=card_deltas[i].text.substr(card_deltas[i].text.find(": ")+2)
					card_glyphs[i].apply(card,int(p.role),class_color)
					var total:="Сейчас: "+str(current.get("total",current.get("summary","Нет")))+"\nПосле выбора: "+str(view.delta)
					tip_data={"name":view.name,"class":class_tag+(" · "+str(hero.name) if class_tag=="КЛАССОВОЕ" else "")+" · "+Upgrades.RARITY_NAMES[rarity],"rank":str(rank)+" → "+str(view.after_rank),"total":total,"effect":view.effect,"extra":view.evolution,"color":class_color}

				# Quantitative impact has its own colored, scrollable card footer.
				# Reset both footer and description when a card slot gets reused.
				card_desc[i].size.y=80. if affected_offer else 141.
				_fit_card_body(card_desc[i],16,11 if affected_offer else 12)
				card_evolutions[i].visible=not affected_offer
				card_impacts[i].visible=affected_offer
				if affected_offer:
					card_impacts[i].text=card_evolutions[i].text
					card_impacts[i].scroll_to_line(0)
				else:
					card_impacts[i].text=""
					_fit_card_body(card_evolutions[i],14,11)
				_fit_card_body(card_deltas[i],16,12)
				card_accents[i].add_theme_stylebox_override("panel",tone(Color("#1d2940").lerp(class_color,.055),Color.TRANSPARENT,7))
				card_tiers[i].add_theme_color_override("font_color",rarity_color)
				card_categories[i].add_theme_color_override("font_color",class_color)
				card_ranks[i].add_theme_color_override("font_color",rarity_color)
				var st:=glass(Color("#1b2840"),rarity_color,12,3);st.set_border_width_all(1)
				slots[i].add_theme_stylebox_override("normal",st)
				slots[i].add_theme_stylebox_override("hover",glass(Color("#2e3c56"),rarity_color,12,4))
				slots[i].add_theme_stylebox_override("pressed",tone(Color("#45536c"),rarity_color,12))
				offer_tip_data.append(tip_data)
			inspector.set_offers(slots,offer_tip_data)
	else:
		upgrade_last_signature=""
		if was_offer:inspector.set_offers(slots,[])
		if upgrade_pending or upgrade_phase:
			level_label.text="УЛУЧШЕНИЯ · ОЖИДАНИЕ"
			upgrade_info.text="Общая пауза до готовности"
			wait_status.text=readiness_text({"phase":"upgrade","blockers":last_pause_status.get("blockers",[])})+"\nЛКМ на свободном месте — напомнить."
			offer_rail.size.y=560.
	ability_rail.refresh(p,int(frame.lv))
	inspector.refresh(frame,myid)

func defeat(frame:Dictionary,net_mode:String,recorded:bool=true)->void:
	if is_instance_valid(defeat_panel):return
	playing=false
	close_inventory();set_inspect(false);own_offer_visible=false
	if is_instance_valid(upgrade_overlay):upgrade_overlay.hide()
	if is_instance_valid(veil):veil.hide()
	defeat_panel=layer_control(base)
	var shade:=ColorRect.new();defeat_panel.add_child(shade);shade.position=Vector2(-4096,-4096);shade.size=Vector2(9472,8912)
	shade.color=Color("#080b16ee");shade.mouse_filter=Control.MOUSE_FILTER_STOP
	panel(defeat_panel,Rect2(314,118,652,484),Color("#172036"),Color("#a96e88"),26)
	var tag:=pill(defeat_panel,"NIGHTWEAVE  ·  ИТОГИ ВАХТЫ",493,140,294,33,CORAL)
	var title:=txt(defeat_panel,"Ночь пережита?",345,190,590,54,39,INK);center(title)
	title.text="Вахта окончена"
	var note:=txt(defeat_panel,Keepsake.postscript(frame,hud_role),348,246,584,37,18,DIM);center(note)
	var seconds:=int(frame.get("t",0.))
	var nums:=["%02d:%02d"%[int(seconds/60.),seconds%60],str(int(frame.get("lv",1))),str(int(frame.get("kills",0)))]
	var names:=["ВРЕМЯ В НОЧИ","УРОВЕНЬ","ПОБЕЖДЕНО"]
	for i in 3:
		var x:=344.+201.*i
		panel(defeat_panel,Rect2(x,307,190,103),Color("#0d1426"),LINE,15)
		var n:=txt(defeat_panel,nums[i],x,316,190,49,35,MINT);center(n)
		var k:=txt(defeat_panel,names[i],x,366,190,32,14,DIM);center(k)
	var copy:=txt(defeat_panel,"Следующая вахта начинается заново." if recorded else "Не удалось сохранить результат забега.",348,430,584,35,17,DIM);center(copy)
	var back:=btn(defeat_panel,"В меню  /  НОВЫЙ ЗАБЕГ",348,489,584,61,func():action.emit("defeat_menu",null),true)
	back.grab_focus()

func pause_view(status:Dictionary)->void:
	if not playing:return
	last_pause_status=status
	_refresh_readiness()
	var phase:String=status.get("phase","live")
	upgrade_phase=phase=="upgrade"
	var ordinary:=phase in ["paused","countdown"]
	var appeared:bool=not veil.visible and ordinary
	veil.visible=ordinary
	inventory_wait.visible=phase=="inventory" and not inventory_open()
	if upgrade_phase and not own_offer_visible:
		level_label.text="УЛУЧШЕНИЯ · ОЖИДАНИЕ";upgrade_info.text="Общая пауза до готовности"
		wait_status.text=readiness_text(status)+"\nЛКМ на свободном месте — напомнить."
		offer_rail.size.y=560.
	_sync_offer_visibility()
	if not ordinary:return
	veil_head.text="Возвращаемся в ночь" if phase=="countdown" else ("Пауза" if not multiplayer.has_multiplayer_peer() or multiplayer.get_peers().is_empty() else "Общая пауза")
	veil_count.text=str(status.get("seconds",5)) if phase=="countdown" else "Ⅱ"
	veil_note.text="Оба игрока готовы. Любая новая пауза отменит отсчёт." if phase=="countdown" else ("Нажми Esc ещё раз или кнопку продолжения." if status.get("local_manual",false) else "Оба игрока должны вернуться в игру и снять паузу.")
	veil_ready.text="Продолжить" if not multiplayer.has_multiplayer_peer() or multiplayer.get_peers().is_empty() else "Я готов"
	veil_ready.disabled=not status.get("local_manual",false)
	if appeared and not veil_ready.disabled:veil_ready.grab_focus()
