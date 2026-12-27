extends SceneTree
func _initialize():
	for ip in ["0.0.0.0","*","127.0.0.1", "255.255.255.255"]:
		var p:=PacketPeerUDP.new()
		var result:=p.bind(49194,ip)
		print("BIND ",ip," = ",result," ",error_string(result))
		p.close()
	quit()
