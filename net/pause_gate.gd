extends Node
## A host-owned gate for gameplay only. Keep UI, RPC polling and this node alive.
## Every player owns exactly two reasons (ESC and focus loss). No player can clear
## another player's reasons. Only a host packet, never a client timer, resumes play.
signal status_changed

const MANUAL := 1
const FOCUS := 2
const INVENTORY := 4
const RESUME_MS := 5000

var _active := false
var _local_mask := 0
var _seq := 0
var _token := 0
var _ack := -1
var _last_send := 0
var _masks: Dictionary = {}
var _tokens: Dictionary = {}
var _acks: Dictionary = {}
var _phase := "live"
var _seconds := 0
var _deadline := 0
var _rows: Array = []
var _lost_server := false
var _blurred := false
var _upgrade_requested := false
var settings_modal:=false

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = -100
    multiplayer.peer_disconnected.connect(_peer_left)
    multiplayer.server_disconnected.connect(_server_left)
    if DisplayServer.get_name() != "headless":
        var window := get_window()
        window.focus_exited.connect(func():
            _blurred = true
            _refresh_window()
        )
        window.focus_entered.connect(func():
            _blurred = false
            _refresh_window()
        )
        window.visibility_changed.connect(_refresh_window)

func _refresh_window() -> void:
    if not _active or DisplayServer.get_name() == "headless":
        return
    var w := get_window()
    # Windows may keep keyboard focus on an iconic window. In that case no
    # focus_exited notification is guaranteed even though the window is minimized.
    set_focus_blocked(_blurred or not w.visible or not w.has_focus() or w.mode == Window.MODE_MINIMIZED)

func begin_session() -> void:
    end_session()
    _active = true
    _token = maxi(1, Time.get_ticks_usec())
    if DisplayServer.get_name() != "headless":
        var w := get_window()
        _blurred = not w.has_focus()
        if _blurred or not w.visible or w.mode == Window.MODE_MINIMIZED:
            _local_mask |= FOCUS
    _send_intent()
    status_changed.emit()

func end_session() -> void:
    _active = false
    settings_modal=false
    _lost_server = false
    _local_mask = 0
    _upgrade_requested = false
    _seq = 0
    _ack = -1
    _token = 0
    _masks.clear()
    _tokens.clear()
    _acks.clear()
    _rows.clear()
    _phase = "live"
    _seconds = 0
    _deadline = 0

func set_manual(value: bool) -> void:
    if _active and not value and DisplayServer.get_name() != "headless":
        # Explicit local continue may also restore a minimized window. Never steal
        # focus on another person's desktop or treat an unready peer as ready.
        if get_window().mode == Window.MODE_MINIMIZED:
            get_window().mode = Window.MODE_WINDOWED
    _set_reason(MANUAL, value)

func set_focus_blocked(value: bool) -> void:
    _set_reason(FOCUS, value)

func set_inventory(value: bool) -> void:
    _set_reason(INVENTORY, value)

# Only the authority decides when a level-selection is pending.
func set_upgrade(value: bool) -> void:
    if not _active or not _authority() or _upgrade_requested == value:
        return
    _upgrade_requested = value
    _reconcile()
    _publish()

func permits_selection() -> bool:
    return _active and _phase in ["live", "upgrade", "inventory"]

func _set_reason(bit: int, value: bool) -> void:
    if not _active:
        return
    var next := (_local_mask | bit) if value else (_local_mask & ~bit)
    if next == _local_mask:
        return
    _local_mask = next
    _seq += 1
    _send_intent()
    status_changed.emit()

func _input(event: InputEvent) -> void:
    if not _active or settings_modal or not event is InputEventKey:
        return
    var key := event as InputEventKey
    if key.keycode == KEY_ESCAPE and key.pressed and not key.echo and _phase not in ["upgrade", "inventory"]:
        set_manual((_local_mask & MANUAL) == 0)
        get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
    if not _active or _lost_server:
        return
    _refresh_window()
    var now := Time.get_ticks_msec()
    if _authority():
        if _phase == "countdown":
            _tick_countdown(now)
    elif _ack < _seq and now - _last_send >= 400:
        # Handles a focus edge or begin_session on the client arriving before the
        # host has entered the run. A repeated intent cannot restart a countdown.
        _send_intent()

func blocks_simulation() -> bool:
    if not _active:
        return false
    return _lost_server or _local_mask != 0 or _phase != "live" or (not _authority() and _ack < _seq)

func get_status() -> Dictionary:
    var phase := _phase
    var blockers := _rows.duplicate(true)
    if _active and _local_mask != 0:
        if phase != "upgrade":
            if (_local_mask & (MANUAL | FOCUS)) != 0: phase = "paused"
            elif phase not in ["paused", "countdown"]: phase = "inventory"
        # Until the confirmation arrives, show the player's own actual reason.
        var local_id := _local_id()
        for i in range(blockers.size() - 1, -1, -1):
            if blockers[i].get("peer", -1) == local_id:
                blockers.remove_at(i)
        blockers.append(_row(local_id, _local_mask))
    elif _active and (_lost_server or (not _authority() and _ack < _seq)):
        if phase not in ["upgrade", "inventory"]: phase = "paused"
    return {"phase": phase, "seconds": _seconds if phase == "countdown" else 0,
            "blockers": blockers, "local_manual": (_local_mask & MANUAL) != 0,
            "focus_blocked": (_local_mask & FOCUS) != 0, "local_inventory": (_local_mask & INVENTORY) != 0, "disconnected": _lost_server}

func _row(peer: int, mask: int) -> Dictionary:
    return {"peer": peer, "manual": (mask & MANUAL) != 0, "focus": (mask & FOCUS) != 0, "inventory": (mask & INVENTORY) != 0}

func _authority() -> bool:
    return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()

func _local_id() -> int:
    if _lost_server or not multiplayer.has_multiplayer_peer():
        return 1
    if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
        return 0
    return multiplayer.get_unique_id()

func _send_intent() -> void:
    if _lost_server:
        return
    _last_send = Time.get_ticks_msec()
    if _authority():
        _masks[1] = _local_mask
        _reconcile()
        _publish()
    elif multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
        _intent.rpc_id(1, _token, _seq, _local_mask)
        var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
        if enet and enet.host:
            enet.host.flush()

@rpc("any_peer", "call_remote", "reliable", 0)
func _intent(token: int, seq: int, mask: int) -> void:
    if not _active or not _authority():
        return
    var id := multiplayer.get_remote_sender_id()
    if id <= 1 or not id in multiplayer.get_peers() or token <= 0 or seq < 0 or mask < 0 or mask > 7:
        return
    if _tokens.get(id, -1) != token:
        _tokens[id] = token
        _acks[id] = -1
    if seq >= int(_acks.get(id, -1)):
        _acks[id] = seq
        _masks[id] = mask
        _reconcile()
    _publish()

func _peer_left(id: int) -> void:
    if not _active or not _authority():
        return
    _masks.erase(id)
    _tokens.erase(id)
    _acks.erase(id)
    _reconcile()
    _publish()

func _server_left() -> void:
    if _active:
        _lost_server = true
        _phase = "paused"
        _seconds = 0
        status_changed.emit()

func _reconcile() -> void:
    _rows = []
    var ordinary := false
    var inventory := false
    var focus := false
    for id: int in _masks:
        var mask: int = _masks[id]
        if mask != 0:
            _rows.append(_row(id, mask))
            ordinary = ordinary or (mask & (MANUAL | FOCUS)) != 0
            inventory = inventory or (mask & INVENTORY) != 0
            focus = focus or (mask & FOCUS) != 0
    # Upgrade waiting owns its own screen. If a friend minimizes while
    # choosing, keep waiting on this screen even after the last choice until
    # everyone is present and their inventory is closed.
    if _upgrade_requested or (_phase == "upgrade" and (focus or inventory)):
        _phase = "upgrade"
        _deadline = 0
        _seconds = 0
    elif ordinary:
        _phase = "paused"
        _deadline = 0
        _seconds = 0
    elif inventory:
        _phase = "inventory"
        _deadline = 0
        _seconds = 0
    elif _phase == "paused" and (not multiplayer.has_multiplayer_peer() or multiplayer.get_peers().is_empty()):
        _phase = "live"
        _deadline = 0
        _seconds = 0
    elif _phase == "paused":
        _phase = "countdown"
        _deadline = Time.get_ticks_msec() + RESUME_MS
        _seconds = 5
    elif _phase in ["upgrade", "inventory"]:
        _phase = "live"
        _deadline = 0
        _seconds = 0

func _tick_countdown(now: int) -> void:
    var remain := _deadline - now
    if remain <= 0:
        _phase = "live"
        _deadline = 0
        _seconds = 0
        _publish()
    else:
        var digit := ceili(remain / 1000.0)
        if digit != _seconds:
            _seconds = digit
            _publish()

func _publish() -> void:
    for id: int in _tokens:
        if multiplayer.has_multiplayer_peer() and id in multiplayer.get_peers():
            _snapshot.rpc_id(id, int(_tokens[id]), int(_acks[id]), _phase, _seconds, _rows)
    status_changed.emit()

@rpc("authority", "call_remote", "reliable", 0)
func _snapshot(token: int, ack: int, phase: String, seconds: int, rows: Array) -> void:
    if not _active or _lost_server or token != _token or _authority():
        return
    _ack = maxi(_ack, ack)
    _phase = phase
    _seconds = seconds
    _rows = rows
    status_changed.emit()
