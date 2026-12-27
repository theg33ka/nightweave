extends Node

const Gate := preload("res://net/pause_gate.gd")
var gate := Gate.new()
var host := false
var joined := 0
var reports: Dictionary = {}
var serial := 0
var live_ticks := 0
var failures := 0
var starting_ms := 0
var test_timeout := 35000

func _ready() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() != 2 or not args[0] in ["--host", "--join"]:
        push_error("Use -- --host PORT or -- --join PORT")
        get_tree().quit(2)
        return
    host = args[0] == "--host"
    gate.name = "PauseGate"
    add_child(gate)
    var peer := ENetMultiplayerPeer.new()
    var port := int(args[1])
    var err := peer.create_server(port, 1) if host else peer.create_client("127.0.0.1", port)
    if err != OK:
        push_error("ENet creation failed, code " + str(err))
        get_tree().quit(2)
        return
    multiplayer.peer_connected.connect(func(id: int): if host: joined = id)
    multiplayer.connected_to_server.connect(func(): gate.begin_session())
    multiplayer.multiplayer_peer = peer
    starting_ms = Time.get_ticks_msec()
    if host:
        gate.begin_session()
        _server_test.call_deferred()

func _physics_process(_dt: float) -> void:
    if not gate.blocks_simulation():
        live_ticks += 1
    if starting_ms > 0 and Time.get_ticks_msec() - starting_ms > test_timeout:
        print("FAIL global timeout")
        get_tree().quit(2)

func _check(condition: bool, label: String) -> void:
    if condition:
        print("PASS ", label)
    else:
        failures += 1
        print("FAIL ", label)

func _wait(test: Callable, timeout_ms := 2500) -> bool:
    var end := Time.get_ticks_msec() + timeout_ms
    while Time.get_ticks_msec() < end:
        if test.call():
            return true
        await get_tree().process_frame
    return test.call()

func _pause(ms: int) -> void:
    await get_tree().create_timer(ms / 1000.0, true, false, true).timeout

func _press_escape() -> void:
    var event := InputEventKey.new()
    event.keycode = KEY_ESCAPE
    event.pressed = true
    get_viewport().push_input(event)
    var release := InputEventKey.new()
    release.keycode = KEY_ESCAPE
    get_viewport().push_input(release)

func _status() -> Dictionary:
    var s: Dictionary = gate.get_status()
    s["ticks"] = live_ticks
    s["blocked"] = gate.blocks_simulation()
    return s

@rpc("authority", "call_remote", "reliable", 0)
func _cmd(token: int, op: String) -> void:
    match op:
        "esc": _press_escape()
        "focusout": gate.set_focus_blocked(true)
        "focusin": gate.set_focus_blocked(false)
        "quit":
            print("PASS client explicitly disconnected")
            get_tree().quit(0)
            return
    _result.rpc_id(1, token, _status())

@rpc("any_peer", "call_remote", "reliable", 0)
func _result(token: int, state: Dictionary) -> void:
    if host and multiplayer.get_remote_sender_id() == joined:
        reports[token] = state

func _remote(op: String) -> Dictionary:
    serial += 1
    var token := serial
    _cmd.rpc_id(joined, token, op)
    if not await _wait(func(): return reports.has(token)):
        _check(false, "client replied to " + op)
        return {}
    var reply: Dictionary = reports[token]
    reports.erase(token)
    return reply

func _server_test() -> void:
    if not await _wait(func(): return joined > 1, 12000):
        _check(false, "client joined")
        get_tree().quit(1)
        return
    await _pause(200)
    var r := await _remote("read")
    _check(not r.get("blocked", true) and not gate.blocks_simulation(), "both peers live after handshake")
    r = await _remote("esc")
    _check(r.get("local_manual") == true and r.get("blocked") == true, "client ESC blocks locally before host acknowledgement")
    _check(await _wait(func(): return gate.get_status().phase == "paused"), "client ESC pauses host")
    var held := live_ticks
    var guest_held := int(r.get("ticks", -1))
    await _pause(160)
    r = await _remote("read")
    _check(live_ticks == held and r.get("ticks") == guest_held, "no simulation ticks on either peer while paused")
    gate.set_focus_blocked(true)
    await _remote("focusout")
    await _remote("esc")
    await _pause(70)
    _check(gate.get_status().blockers.size() == 2, "independent focus blockers survive clearing guest ESC")
    gate.set_focus_blocked(false)
    _check(gate.get_status().phase == "paused", "host restoring cannot clear guest focus blocker")
    await _remote("focusin")
    _check(await _wait(func(): return gate.get_status().seconds == 5), "both foreground starts five-second countdown")
    await _pause(1150)
    r = await _remote("read")
    _check(gate.get_status().seconds == 4 and r.get("seconds") == 4, "both clients display same countdown digit")
    _press_escape()
    await _pause(90)
    r = await _remote("read")
    _check(gate.get_status().phase == "paused" and r.get("phase") == "paused", "host ESC interrupts countdown everywhere")
    _press_escape()
    var restart_time := Time.get_ticks_msec()
    _check(gate.get_status().seconds == 5, "interrupted countdown restarts from five")
    var digits: Array[int] = []
    var never_advanced := true
    while gate.blocks_simulation() and Time.get_ticks_msec() - restart_time < 6500:
        var digit := int(gate.get_status().seconds)
        if digit > 0 and not digit in digits:
            digits.append(digit)
            var rr := await _remote("read")
            never_advanced = never_advanced and rr.get("blocked") == true and rr.get("ticks") == guest_held
        never_advanced = never_advanced and live_ticks == held
        await get_tree().process_frame
    var elapsed := Time.get_ticks_msec() - restart_time
    r = await _remote("read")
    _check(elapsed >= 4990 and elapsed < 6000 and digits == [5,4,3,2,1], "complete countdown lasted %d ms; digits %s" % [elapsed, digits])
    _check(never_advanced and not gate.blocks_simulation() and r.get("phase") == "live", "both stayed frozen throughout, then host resumed both")
    await _remote("focusout")
    _check(await _wait(func(): return gate.get_status().phase == "paused"), "client unfocus pauses host")
    _cmd.rpc_id(joined, serial + 1, "quit")
    _check(await _wait(func(): return gate.get_status().phase == "countdown", 6000), "disconnecting blocked guest cannot leave a permanent pause")
    print("PAIR RESULT ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
    get_tree().quit(1 if failures else 0)
