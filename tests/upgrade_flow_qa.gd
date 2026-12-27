extends SceneTree
const U=preload("res://src/upgrades.gd")
const S=preload("res://src/simulation.gd")
const W=preload("res://src/wire.gd")
const P=preload("res://src/hero_power.gd")
func _initialize():
	call_deferred("test")
func shot(out:String,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name))
func test():
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):quit(13);return
	var out:=args[0]
	var buckets:=[0,0,0,0]
	for i in 100:buckets[U.rarity_for_roll(i)]+=1
	if buckets!=U.WEIGHTS:quit(1);return
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="upgrades_qa";game.qa_dir=out
	game.set_process(false);game.set_physics_process(false)
	game.ui.pick_role(6)
	await shot(out,"midnight-menu.png")
	game.start_solo(6,false);game.gate.end_session()
	var s=game.sim
	if s.players[1].autoup:quit(2);return
	s.gain(s.threshold())
	game._publish_frame(false)
	var p:Dictionary=s.players[1]
	if s.lv!=2 or p.pending!=1 or p.cards.size()!=3 or not game.ui.cards.visible or game.art._frozen or s.upgrade_waiting() or not s.selection_pending():
		push_error("Missing level-up selection");quit(3);return
	var stamp:float=s.t
	var kept:Array=p.cards.duplicate()
	var kept_serial:int=p.offer_seq
	for i in 60:game._physics_process(1./60)
	if s.t<=stamp+.9 or p.cards!=kept or p.offer_seq!=kept_serial:quit(4);return
	var card:int=p.cards[0]
	var rarity:int=p.card_rarity[0]
	var serial:int=p.offer_seq
	var rank:int=p.ranks[card]
	# Screenshot all three rarity styles without altering the production roll.
	p.card_rarity=[0,2,3]
	game._publish_frame(false)
	await shot(out,"rarity-preview.png")
	p.card_rarity[0]=rarity
	game._publish_frame(false)
	game.choose_offer(0)
	if p.ranks[card]!=rank+U.grant(card,p.role,rank,rarity) or s.upgrade_waiting():quit(5);return
	s.choose(1,card,serial)
	if p.ranks[card]!=rank+U.grant(card,p.role,rank,rarity):quit(6);return
	game._physics_process(1./60)
	if s.t<=stamp:quit(7);return
	# Two independent offers: neither delays the shared clock, choosing is local.
	s.add_player(23,7,1)
	while s.players[23].pending>0:s.choose(23,s.players[23].cards[0])
	s.gain(s.threshold())
	var guest=s.players[23]
	var view:=W.unpack(W.pack(s.frame(),23))
	if view.upgrade_waiting or not view.selection_pending or view.players[23].card_rarity!=guest.card_rarity:quit(8);return
	var guest_kept:Array=guest.cards.duplicate()
	var guest_serial:int=guest.offer_seq
	s.choose(1,p.cards[0])
	if s.upgrade_waiting() or not s.selection_pending() or guest.cards!=guest_kept or guest.offer_seq!=guest_serial:quit(9);return
	s.choose(23,guest.cards[0])
	if s.upgrade_waiting() or s.selection_pending():quit(10);return
	# Pending offers are stable over a checkpoint, including rarity and serial.
	s.gain(s.threshold())
	var data=s.checkpoint()
	var restored:=S.new()
	restored.load_checkpoint(data)
	restored.add_player(1,6,0)
	if restored.players[1].cards!=p.cards or restored.players[1].card_rarity!=p.card_rarity or restored.players[1].offer_seq!=p.offer_seq:quit(11);return
	while s.lv<5:s.gain(s.threshold())
	game._publish_frame(false)
	await shot(out,"personal-form.png")
	if p.evolve.size()!=3:quit(12);return
	print("UPGRADES PASS actual level 2 selection with live clock, personal choice, rarity grants, stale offer, independent co-op pending, checkpoint and level 5 form")
	game.gate.end_session()
	game.sfx.halt()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	quit()
