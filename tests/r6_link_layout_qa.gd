extends SceneTree
const U=preload("res://src/upgrades.gd")
var checks:=0
var fails:=0
func require(ok:bool,what:String)->void:
	checks+=1
	if not ok:fails+=1;printerr("R6 LINK LAYOUT FAIL "+what)
func _initialize()->void:call_deferred("test")
func test()->void:
	var a:=OS.get_cmdline_user_args()
	if a.is_empty() or not DirAccess.dir_exists_absolute(a[0]):quit(2);return
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="link_layout";game.qa_dir=a[0]
	game.set_process(false);game.set_physics_process(false)
	game.start_solo(0,false);game.gate.end_session()
	var frame:Dictionary=game.sim.frame()
	frame.upgrade_waiting=true
	var p:Dictionary=frame.players[1]
	p.pending=1;p.evolve=[]
	var seq:=0
	for role in 8:
		p.role=role
		for link in U.SYNERGIES:
			var a_id:int=link.a;var b_id:int=link.b;var need:int=link.need
			for mode in 3:
				p.ranks.fill(0)
				var card:=a_id
				if mode==0:
					p.ranks[a_id]=need-1;p.ranks[b_id]=need
				elif mode==1:
					p.ranks[a_id]=need;p.ranks[b_id]=need
					if U.cap(a_id,role)<=need:card=b_id
					if U.cap(card,role)<=need:continue
				else:
					p.ranks[a_id]=1;p.ranks[b_id]=2;card=b_id
				p.cards=[card];p.card_rarity=[0];seq+=1;p.offer_seq=seq
				game.ui.render(frame,1,true,"Соло")
				await process_frame
				var l:Label=game.ui.card_evolutions[0]
				var font:=l.get_theme_font("font")
				var fs:=l.get_theme_font_size("font_size")
				var measured:=font.get_multiline_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,318.,fs).y
				var actual_height:=0.
				for i in l.get_line_count():actual_height+=l.get_line_height(i)
				var ok:bool=l.get_visible_line_count()==l.get_line_count() and l.position.y+l.size.y<=game.ui.slots[0].size.y-1. and measured<=l.size.y+1. and actual_height<=l.size.y+1.
				require(ok,"role=%d card=%d case=%d lines=%d/%d measured=%.1f actual=%.1f slot=%.1f %s"%[role,card,mode,l.get_visible_line_count(),l.get_line_count(),measured,actual_height,game.ui.slots[0].size.y,l.text])
	print("R6 LINK LAYOUT checks=%d fails=%d"%[checks,fails])
	game.sfx.halt();game.queue_free();await process_frame;quit(0 if fails==0 else 1)
