extends SceneTree
const Updates = preload("res://src/release_updates.gd")
var failures := 0
var checks := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void: call_deferred("test")

func test() -> void:
	expect(Updates.newer("1.10.0", "1.9.9"), "numeric order")
	expect(Updates.newer("2.0.0", "1.99.99"), "major")
	expect(not Updates.newer("1.2.0", "1.2.0"), "equal")
	expect(not Updates.newer("1.2.0", "1.2.1"), "old")
	for v in ["1.0", "1..0", "v1.2.3","1.2.0-rc.1","01.2.3","1.+2.3","1.2.3/evil","1.2.3?","1.2.123456789012","１.２.３","1.a.0"]:
		expect(Updates.parts(v).is_empty(), "invalid " + v)
	var version := "9.0.1"
	var tag := "v" + version
	var file := "Nightweave-" + tag + "-Windows-x64.zip"
	var asset := {"name": file, "browser_download_url": Updates.WEB + "/releases/download/" + tag + "/" + file, "state": "uploaded"}
	var good := {"draft": false, "prerelease": false, "tag_name": tag, "html_url": Updates.WEB + "/releases/tag/" + tag,"assets": [asset]}
	var raw := JSON.stringify(good).to_utf8_buffer()
	expect(Updates.release_version(raw, "1.1.2") == version, "valid Windows release")
	expect(Updates.release_version(raw, version).is_empty(), "installed")
	for bad in [{"draft": true},{"prerelease": true},{"prerelease": "false"},{"html_url": "https://github.com.evil.example/tag/" + tag},{"assets": []},{"assets": "bad"},{"tag_name": "v1.9.0-beta.1"},{"assets": [{"name":file,"state":"uploaded","browser_download_url":"https://example.invalid/x"}]}]:
		var data := good.duplicate(true)
		data.merge(bad, true)
		expect(Updates.release_version(JSON.stringify(data).to_utf8_buffer(), "1.0.0").is_empty(), str(bad))
	for invalid in ["nil", "null", "[]", "123", "{}", "{bad"]:
		expect(Updates.release_version(invalid.to_utf8_buffer(), "1.0.0").is_empty(), "bad JSON/schema")
	var updater := Updates.new()
	root.add_child(updater)
	var screen := Control.new()
	root.add_child(screen)
	updater.bind_screen(screen, Rect2(0,0,208,32))
	expect(not updater.badge.visible, "no spurious or offline banner")
	updater.busy = true
	expect(not updater.can_check(99999), "inflight")
	updater._completed(HTTPRequest.RESULT_TIMEOUT, 0, [], raw)
	expect(not updater.busy and updater.available.is_empty(), "offline")
	updater._completed(HTTPRequest.RESULT_SUCCESS, 403, [], raw)
	expect(updater.available.is_empty(), "rate limit")
	updater.previous_ms = 100000
	expect(not updater.can_check(100001) and updater.can_check(130000), "cooldown")
	updater._completed(HTTPRequest.RESULT_SUCCESS, 200, [], raw)
	expect(updater.available == version and updater.badge.visible, "deferred action")
	screen.free()
	updater.refresh_badge()
	var end_screen := Control.new()
	root.add_child(end_screen)
	updater.bind_screen(end_screen, Rect2(0,0,208,32))
	expect(updater.badge.visible, "results screen remembers offer")
	end_screen.free();updater.free()
	print("RELEASE_UPDATES checks=", checks, " failed=", failures)
	quit(1 if failures else 0)
