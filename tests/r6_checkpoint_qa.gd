extends SceneTree
const Game=preload("res://src/game.gd")
var checks:=0
var failures:=0
func require(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL "+what)
func write_file(path:String,obj:Variant)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:
		failures+=1
		return
	f.store_var(obj,false)
	f.close()
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]):quit(2);return
	var old:=args[0].path_join("legacy.watch")
	var fresh:=args[0].path_join("r6.watch")
	for file in [old,old+".prev",fresh,fresh+".prev"]:
		if FileAccess.file_exists(file):quit(3);return
	var old_run:={"version":2,"slots":[{"role":2},null],"t":455.,"lv":8}
	var new_run:={"version":2,"slots":[{"role":6},null],"t":1098.,"lv":12}
	var tomb:={"version":2,"slots":[null,null],"defeated":true,"t":1200.}
	write_file(old,old_run)
	write_file(old+".prev",old_run)
	var sha:=FileAccess.get_sha256(old)
	var prev_sha:=FileAccess.get_sha256(old+".prev")
	require(Game.VER==7 and Game.SAVE!=Game.LEGACY_SAVE,"R7 distinct wire and write path")
	require(Game.read_checkpoint_pair(fresh,old)==old_run,"early R6 can continue R5 read-only")
	write_file(fresh,new_run)
	require(Game.read_checkpoint_pair(fresh,old)==new_run,"new run owns R6 checkpoint")
	write_file(fresh+".prev",new_run)
	write_file(fresh,"broken")
	require(Game.read_checkpoint_pair(fresh,old)==new_run,"R6 recoverable own backup prioritized")
	write_file(fresh,tomb)
	require(Game.read_checkpoint_pair(fresh,old).is_empty(),"R6 tombstone prevents old or backup resurrection")
	write_file(fresh,"broken")
	write_file(fresh+".prev","broken")
	require(Game.read_checkpoint_pair(fresh,old).is_empty(),"corrupt existing R6 cannot resurrect old run")
	require(FileAccess.get_sha256(old)==sha and FileAccess.get_sha256(old+".prev")==prev_sha,"legacy bytes retained")
	var legacy_tomb:=args[0].path_join("old-defeat.watch")
	write_file(legacy_tomb,tomb)
	write_file(legacy_tomb+".prev",old_run)
	require(Game.read_checkpoint_pair(args[0].path_join("missing.watch"),legacy_tomb).is_empty(),"R5 tombstone also authoritative on first R6")
	print("R7 CHECKPOINT checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
