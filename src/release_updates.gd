extends Node
## Opt-in navigation only. No account, telemetry, automatic download or install.
const REPOSITORY := "theg33ka/nightweave"
const WEB := "https://github.com/" + REPOSITORY
const ENDPOINT := "https://api.github.com/repos/" + REPOSITORY + "/releases/latest"
const INTERVAL_MS := 30000
var available := ""
var request_node: HTTPRequest
var busy := false
var previous_ms := -INTERVAL_MS
var badge: Button

static func parts(version: String) -> PackedStringArray:
	var xs := version.split(".", true)
	if xs.size() != 3: return []
	for x in xs:
		if x.is_empty() or x.length() > 9 or (x.length() > 1 and x.begins_with("0")): return []
		for i in x.length():
			var c := x.unicode_at(i)
			if c < 48 or c > 57: return []
	return xs

static func newer(candidate: String, local: String) -> bool:
	var a := parts(candidate)
	var b := parts(local)
	if a.is_empty() or b.is_empty(): return false
	for i in 3:
		if a[i].to_int() != b[i].to_int(): return a[i].to_int() > b[i].to_int()
	return false

static func release_version(raw: PackedByteArray, installed: String) -> String:
	if raw.size() > 262144: return ""
	var decoder := JSON.new()
	if decoder.parse(raw.get_string_from_utf8()) != OK: return ""
	var doc: Variant = decoder.data
	if not doc is Dictionary or not is_same(doc.get("draft"), false) or not is_same(doc.get("prerelease"), false): return ""
	var tag: Variant = doc.get("tag_name")
	if not tag is String or not tag.begins_with("v"): return ""
	var version: String = tag.substr(1)
	if not newer(version, installed) or not is_same(doc.get("html_url"), WEB + "/releases/tag/" + tag): return ""
	var required := "Nightweave-v" + version + "-Windows-x64.zip"
	var download: String = WEB + "/releases/download/" + tag + "/" + required
	var assets: Variant = doc.get("assets")
	if not assets is Array: return ""
	for asset in assets:
		if asset is Dictionary and is_same(asset.get("name"), required) and is_same(asset.get("state"), "uploaded") and is_same(asset.get("browser_download_url"), download): return version
	return ""

func bind_screen(screen: Control, rect: Rect2) -> void:
	# Owned by this screen. Godot removes the badge when gameplay replaces the menu.
	if is_instance_valid(badge): badge.hide(); badge.queue_free()
	badge = Button.new()
	badge.name = "ReleaseUpdate"
	badge.position = rect.position
	badge.size = rect.size
	badge.focus_mode = Control.FOCUS_ALL
	badge.add_theme_font_size_override("font_size", 15)
	badge.add_theme_color_override("font_color", Color("#99e9ca"))
	badge.tooltip_text = "Открыть страницу релиза на GitHub. Игра ничего не устанавливает."
	screen.add_child(badge)
	badge.pressed.connect(open_release)
	refresh_badge()

func refresh_badge() -> void:
	if not is_instance_valid(badge): return
	badge.text = "Обновление " + available + " ↗"
	badge.visible = not available.is_empty()

func open_release() -> void:
	if not parts(available).is_empty():
		OS.shell_open(WEB + "/releases/tag/v" + available)

func can_check(now: int) -> bool:
	return not busy and now - previous_ms >= INTERVAL_MS

func check() -> void:
	var now := Time.get_ticks_msec()
	if not can_check(now): return
	if not is_instance_valid(request_node):
		request_node = HTTPRequest.new()
		request_node.timeout = 5.0
		request_node.max_redirects = 0
		request_node.body_size_limit = 262144
		request_node.use_threads = true
		add_child(request_node)
		request_node.request_completed.connect(_completed)
	previous_ms = now
	busy = true
	var headers := PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: Nightweave-Update-Check"])
	if request_node.request(ENDPOINT, headers) != OK: busy = false

func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200: return
	var candidate := release_version(body, str(ProjectSettings.get_setting("application/config/version", "")))
	# Never take the user away from a match. Only a valid release enables the badge.
	if not candidate.is_empty():
		available = candidate
		refresh_badge()
