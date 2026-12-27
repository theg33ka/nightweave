extends SceneTree
func _initialize():
	call_deferred("test")
func test():
	var server=ENetMultiplayerPeer.new()
	var client=ENetMultiplayerPeer.new()
	var s=server.create_server(49186,1,3)
	var c=client.create_client("127.0.0.1",49186,3)
	print("ENET create server=",s," client=",c)
	var start:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<5000:
		server.poll()
		client.poll()
		if client.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
			print("ENET loopback connected")
			client.close()
			server.close()
			quit()
			return
		await process_frame
	print("ENET loopback timeout, status=",client.get_connection_status())
	client.close()
	server.close()
	quit(2)
