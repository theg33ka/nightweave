extends Control
# The official, unchanged Godot executable loads this small bootstrap PCK.
# Only versioned game data from the public Nightweave release is fetched;
# no executable downloads, child process launch, privilege changes or installers.
const REPO := "https://github.com/theg33ka/nightweave"
const META := "https://api.github.com/repos/theg33ka/nightweave/releases/latest"
const CACHE := "user://nightweave-packs"
const LIMIT := 128 * 1024 * 1024
var selected: Dictionary = {}
var installed: Dictionary = {}
var req: HTTPRequest
var text: Label
var bar: ProgressBar
var skip: Button
var started := false
var target_size := 0

static func valid_version(v: String) -> bool:
	var a := v.split(".")
	if a.size() != 3: return false
	for n in a:
		if n.is_empty() or n.length() > 8 or not n.is_valid_int() or n.to_int() < 0 or str(n.to_int()) != n: return false
	return true

static func newer(a: String, b: String) -> bool:
	if not valid_version(a) or not valid_version(b): return false
	var x := a.split("."); var y := b.split(".")
	for i in 3:
		if x[i].to_int() != y[i].to_int(): return x[i].to_int() > y[i].to_int()
	return false

static func valid_hash(s: String) -> bool:
	if s.length() != 64: return false
	for c in s:
		if not c in "0123456789abcdef": return false
	return true

static func valid_record(x: Variant) -> bool:
	return x is Dictionary and x.get("version") is String and valid_version(x.version) and x.get("sha256") is String and valid_hash(x.sha256) and (x.get("size") is int or x.get("size") is float) and int(x.size) >= 8 and int(x.size) <= LIMIT

static func parse_release(body: PackedByteArray, local: String) -> Dictionary:
	if body.size() > 262144: return {}
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary or data.get("draft") != false or data.get("prerelease") != false: return {}
	var tag: Variant = data.get("tag_name")
	if not tag is String or not tag.begins_with("v"): return {}
	var version: String = tag.substr(1)
	if not newer(version, local) or data.get("html_url") != REPO + "/releases/tag/" + tag: return {}
	var assets: Variant = data.get("assets")
	if not assets is Array: return {}
	var name: String = "Nightweave-" + str(tag) + "-game.pck"
	var url: String = REPO + "/releases/download/" + str(tag) + "/" + name
	for a in assets:
		if not a is Dictionary or a.get("name") != name or a.get("state") != "uploaded" or a.get("browser_download_url") != url: continue
		var d: Variant = a.get("digest")
		if not d is String or not d.begins_with("sha256:"): continue
		var record := {"version":version,"sha256":d.substr(7),"size":a.get("size"),"url":url}
		if valid_record(record): return record
	return {}

static func read_record(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > 4096: return {}
	var x: Variant = JSON.parse_string(f.get_as_text())
	return x if valid_record(x) else {}

static func file_ok(path: String, record: Dictionary) -> bool:
	if not valid_record(record) or not FileAccess.file_exists(path): return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() != int(record.size) or f.get_buffer(4).get_string_from_ascii() != "GDPC": return false
	f.close()
	return FileAccess.get_sha256(path).to_lower() == record.sha256

static func cache_name(x: Dictionary) -> String:
	return "Nightweave-v" + x.version + "-" + x.sha256 + ".pck"

func _ready() -> void:
	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(510,170)
	panel.position -= Vector2(255,85)
	panel.add_theme_constant_override("separation",16)
	add_child(panel)
	var title := Label.new(); title.text = "N I G H T W E A V E"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title.add_theme_font_size_override("font_size",32); title.modulate = Color("#99e9ca")
	panel.add_child(title)
	text = Label.new(); text.text = "Проверяем данные игры…"; text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; text.custom_minimum_size.x = 510
	panel.add_child(text)
	bar = ProgressBar.new(); bar.show_percentage = true; bar.visible = false; panel.add_child(bar)
	skip = Button.new(); skip.text = "Играть без обновления"; skip.custom_minimum_size.y = 42; skip.pressed.connect(_skip); panel.add_child(skip)
	call_deferred("_begin")

func _process(_dt: float) -> void:
	if is_instance_valid(req) and target_size > 0:
		bar.value = 100.0 * float(req.get_downloaded_bytes()) / float(target_size)

func _skip() -> void:
	if selected.is_empty(): return
	if is_instance_valid(req): req.cancel_request()
	_launch(selected)

func _begin() -> void:
	var base := read_record("res://nw_bootstrap/base.json")
	if not base.is_empty():
		base["path"] = OS.get_executable_path().get_base_dir().path_join("Nightweave-v" + base.version + "-game.pck")
		if file_ok(base.path, base): installed = base
	selected = installed.duplicate()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE))
	for name in DirAccess.get_files_at(CACHE):
		if not name.begins_with("record-") or not name.ends_with(".json"): continue
		var record := read_record(CACHE.path_join(name))
		if record.is_empty() or (not selected.is_empty() and not newer(record.version, selected.version)): continue
		if name != "record-" + record.version + "-" + record.sha256 + ".json": continue
		record["path"] = CACHE.path_join(cache_name(record))
		if file_ok(record.path, record): selected = record
	if selected.is_empty():
		text.text = "Пакет игры отсутствует или повреждён. Распакуйте полный архив заново."
		skip.disabled = true
		return
	if "--nw-offline" in OS.get_cmdline_user_args() or (DisplayServer.get_name() == "headless" and not "--nw-update-test" in OS.get_cmdline_user_args()):
		_launch(selected); return
	text.text = "Проверяем обновления…"
	req = HTTPRequest.new()
	req.use_threads = true; req.timeout = 6.0; req.max_redirects = 0; req.body_size_limit = 262144
	add_child(req)
	var err := req.request(META, ["Accept: application/vnd.github+json","User-Agent: Nightweave-Update"])
	if err != OK: _launch(selected); return
	var answer: Array = await req.request_completed
	if started: return
	if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200: _launch(selected); return
	var update := parse_release(answer[3], selected.version)
	if update.is_empty(): _launch(selected); return
	text.text = "Скачиваем данные " + update.version + " · %.1f МБ" % (float(update.size) / 1000000.0)
	bar.visible = true; target_size = int(update.size)
	var part := CACHE.path_join("download-" + str(Time.get_ticks_usec()) + ".part")
	req.timeout = 90.; req.max_redirects = 4; req.body_size_limit = int(update.size); req.download_file = ProjectSettings.globalize_path(part)
	err = req.request(update.url, ["User-Agent: Nightweave-Update"])
	if err != OK: _launch(selected); return
	answer = await req.request_completed
	if started: return
	target_size = 0; bar.visible = false
	if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200 or not file_ok(part, update):
		text.text = "Обновление не прошло проверку. Запускаем установленную версию."
		_launch(selected); return
	var final := CACHE.path_join(cache_name(update))
	if FileAccess.file_exists(final):
		if not file_ok(final, update): _launch(selected); return
	else:
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(part),ProjectSettings.globalize_path(final)) != OK: _launch(selected); return
	var marker := CACHE.path_join("record-" + update.version + "-" + update.sha256 + ".json")
	if not FileAccess.file_exists(marker):
		var pending := marker + ".tmp"
		var f := FileAccess.open(pending, FileAccess.WRITE)
		if f == null: _launch(selected); return
		f.store_string(JSON.stringify({"version":update.version,"sha256":update.sha256,"size":update.size}))
		f.close()
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(pending),ProjectSettings.globalize_path(marker)) != OK: _launch(selected); return
	update["path"] = final
	print("NIGHTWEAVE_PACK_UPDATED ",update.version," sha256=",update.sha256)
	_launch(update)

func _launch(record: Dictionary) -> void:
	if started: return
	started = true; skip.disabled = true
	if not file_ok(record.path, record) or not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(record.path),true):
		if not installed.is_empty() and record.path != installed.path and file_ok(installed.path,installed) and ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(installed.path),true):
			record = installed
		else:
			text.text = "Не удалось открыть пакет игры."; return
	ProjectSettings.set_setting("application/config/version",record.version)
	OS.set_environment("NIGHTWEAVE_PACK_LAUNCHER","1")
	print("NIGHTWEAVE_BOOTSTRAP_START ",record.version)
	var result := get_tree().change_scene_to_file("res://main.tscn")
	if result != OK:
		text.text = "Не удалось загрузить сцену игры. Проверьте целостность архива."
