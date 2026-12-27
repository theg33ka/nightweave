extends SceneTree
var checks:=0
var fails:=0
func require(ok:bool,what:String)->void:
	checks+=1
	if not ok:fails+=1;printerr("R7 INPUT FAIL "+what)
func _initialize()->void:call_deferred("test")
func key(code:int,pressed:bool=true,alt:bool=false)->InputEventKey:
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;e.alt_pressed=alt;return e
func test()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):quit(2);return
	var game=load("res://main.tscn").instantiate();root.add_child(game)
	game.qa_role="r7_input";game.qa_dir=args[0];game.set_process(false);game.set_physics_process(false)
	game.start_solo(0,false);var s=game.sim;var p:Dictionary=s.players[1]
	s.set_autoup(1,false);s.gain(s.threshold());game._publish_frame(false)
	var cards:Array=p.cards.duplicate();var seq:int=p.offer_seq;var t:float=s.t
	require(s.selection_pending() and not s.upgrade_waiting() and game.ui.cards.visible and not game.art._frozen,"visible offer is not pause")
	for i in 45:game._physics_process(1./60.)
	require(s.t>t+.7 and p.cards==cards and p.offer_seq==seq and not game.gate.blocks_simulation(),"authority ticks while stable offer stays active")
	game._input(key(KEY_TAB,true,true))
	require(not game.ui.inventory_open(),"Alt+Tab cannot trigger inventory")
	game._input(key(KEY_TAB))
	require(game.ui.inventory_open() and not game.ui.cards.is_visible_in_tree(),"plain TAB opens inventory without rail")
	var before: int=p.ranks[int(cards[0])]
	game._input(key(KEY_1))
	require(int(p.ranks[int(cards[0])])==before,"hidden offer cannot be chosen while inventory open")
	t=s.t
	for i in 30:game._physics_process(1./60.)
	require(s.t>t+.45,"inventory does not freeze time")
	game._input(key(KEY_TAB))
	require(not game.ui.inventory_open() and game.ui.cards.visible,"TAB closes inventory, original offer visible")
	game._input(key(KEY_ALT,true,true));await process_frame;game._process(0.)
	require(game.inspect_held and game.ui.inspect_held,"held Alt reaches actual inspect API")
	game.auto_aim=false;var aim:Vector2=game.preserve_orientation
	var mouse:=InputEventMouseButton.new();mouse.button_index=MOUSE_BUTTON_LEFT;mouse.pressed=true;Input.parse_input_event(mouse);await process_frame
	game._physics_process(1./60.)
	require(not s.keys[1].fire and Vector2(s.keys[1].a).distance_to(aim)<.001,"Alt suppresses manual fire and preserves aim")
	mouse.pressed=false;Input.parse_input_event(mouse)
	game._input(key(KEY_TAB,true,true))
	require(not game.ui.inventory_open(),"held Alt+Tab still cannot trigger inventory")
	game._input(key(KEY_1,true,true))
	require(int(p.ranks[int(cards[0])])>before,"numeric choice stays active while inspecting with Alt")
	game._input(key(KEY_ALT,false,false));await process_frame;game._process(0.)
	require(not game.inspect_held and not game.ui.inspect_held,"release Alt clears actual inspect state")
	s.gain(s.threshold());game._publish_frame(false)
	var next_card:int=p.cards[0];var next_before:int=p.ranks[next_card]
	game._input(key(KEY_1))
	require(int(p.ranks[next_card])>next_before,"plain numeric key chooses actual current card")
	game._input(key(KEY_TAB));require(game.ui.inventory_open(),"inventory reopened")
	game.gate.set_focus_blocked(true)
	require(not game.ui.inventory_open() and game.gate.blocks_simulation(),"focus loss remains explicit team pause and closes inventory")
	t=s.t;game._physics_process(1./60.)
	require(is_equal_approx(t,s.t),"focus gate still freezes authoritative clock")
	game.gate.end_session();game.sfx.halt();game.queue_free();await process_frame;await create_timer(.35).timeout
	print("R7 LIVE INPUT checks=%d fails=%d"%[checks,fails]);quit(0 if fails==0 else 1)
