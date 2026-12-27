extends SceneTree
var game
var out:=""
var ix:=0
var frame_wait:=0
func _initialize()->void:
	if DisplayServer.get_name()=="headless":quit(2);return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):out=a.trim_prefix("--out=")
	call_deferred("setup")
func setup()->void:
	if out.is_empty():quit(2);return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.qa_role="menu_all"
	game.qa_dir=out
	game.set_process(false)
	game.ui.pick_role(0)
func _process(_dt:float)->bool:
	if game==null:return false
	frame_wait+=1
	if frame_wait<20:return false
	frame_wait=0
	if not game.ui.hero_portrait.texture:
		push_error("Missing portrait "+str(ix));quit(3);return false
	get_root().get_texture().get_image().save_png(out.path_join("hero-menu-%d.png"%ix))
	ix+=1
	if ix>7:print("ALL MENU PORTRAITS PASS");quit();return false
	game.ui.pick_role(ix)
	return false
