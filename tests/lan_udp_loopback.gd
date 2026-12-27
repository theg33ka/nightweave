extends SceneTree
const Discovery=preload("res://net/lan_discovery.gd")
func _initialize():
	call_deferred("test")
func test():
	var lan:=Discovery.new()
	var probe:=PacketPeerUDP.new()
	var token:="1234567890abcdef"
	var port:=49191
	if probe.bind(0,"127.0.0.1")!=OK:quit(2);return
	lan.tick("host",2,port,6,0.)
	if lan._server==null:quit(3);return
	probe.set_dest_address("127.0.0.1",port+1)
	var put:=probe.put_packet(Discovery.query(2,token))
	print("UDP probe send result=",put)
	var deadline:=Time.get_ticks_msec()+2500
	while Time.get_ticks_msec()<deadline:
		lan.tick("host",2,port,6,0.016)
		if probe.get_available_packet_count()>0:
			var response:=Discovery.parse(probe.get_packet(),2,token)
			if response.get("port",0)==port and response.get("role",-1)==6:
				print("UDP LAN discovery roundtrip PASS")
				lan.close();probe.close();quit();return
		await process_frame
	print("UDP local discovery no reply in test environment")
	lan.close();probe.close();quit(4)
