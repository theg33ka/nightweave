extends SceneTree
# Different OS processes, one ENet host and one client. Use run_pause_pair.ps1
# or run twice with -- --host PORT / --join PORT on a free local UDP port.
const Pair := preload("res://tests/pause_pair.gd")
func _initialize() -> void:
    call_deferred("_launch")
func _launch() -> void:
    var node := Pair.new()
    node.name = "PauseTest"
    root.add_child(node)
