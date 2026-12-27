extends RefCounted
# Small, local-only UDP discovery protocol. Game traffic stays on ENet.
const MAGIC:="NW-LAN-1"
const MAX_PACKET:=96
const MAX_ROOMS:=32
const INTERVAL:=1.5
const TTL_MS:=6500
var _mode:=""
var _version:=0
var _port:=0
var _token:=""
var _clock:=0.
var _server:PacketPeerUDP
var _sockets:Array=[]
var _rooms:Dictionary={}
var _last_reply:Dictionary={}

static func valid_token(s:String)->bool:
	return s.length()==16 and s.is_valid_hex_number(false)

static func query(version:int,token:String)->PackedByteArray:
	return ("%s|Q|%d|%s"%[MAGIC,version,token]).to_utf8_buffer()

static func offer(version:int,token:String,port:int,role:int)->PackedByteArray:
	return ("%s|A|%d|%s|%d|%d"%[MAGIC,version,token,port,role]).to_utf8_buffer()

static func parse(packet:PackedByteArray,version:int,token:String="")->Dictionary:
	if packet.is_empty() or packet.size()>MAX_PACKET:return {}
	var f:=packet.get_string_from_utf8().split("|")
	if f.size()<4 or f[0]!=MAGIC or f[2]!=str(version) or not valid_token(f[3]):return {}
	if f[1]=="Q" and f.size()==4:return {"type":"query","token":f[3]}
	if f[1]!="A" or f.size()!=6 or f[3]!=token:return {}
	if not f[4].is_valid_int() or not f[5].is_valid_int():return {}
	var p:=int(f[4])
	var role:=int(f[5])
	if p<1024 or p>65535 or role<0 or role>7:return {}
	return {"type":"offer","port":p,"role":role}

func close()->void:
	if _server!=null:_server.close()
	_server=null
	for entry in _sockets:entry.socket.close()
	_sockets.clear()
	_rooms.clear()
	_last_reply.clear()
	_mode=""

func _start(mode:String,version:int,port:int)->void:
	close()
	_mode=mode
	_version=version
	_port=port
	_clock=0.
	if mode=="off":return
	if mode=="search":
		_token=Crypto.new().generate_random_bytes(8).hex_encode()
		var used:={}
		for iface in IP.get_local_interfaces():
			var name:=(str(iface.get("name",""))+" "+str(iface.get("friendly",""))).to_lower()
			for address in iface.get("addresses",[]):
				var ip:=str(address)
				if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254.") or used.has(ip):continue
				used[ip]=true
				var socket:=PacketPeerUDP.new()
				if socket.bind(0,ip)!=OK:continue
				socket.set_broadcast_enabled(true)
				var targets:=["255.255.255.255"]
				# Radmin VPN uses a /8 virtual LAN. Bind to that adapter rather
				# than spraying directed broadcast on the physical internet route.
				if "radmin" in name and ip.begins_with("26."):
					targets.append("26.255.255.255")
				_sockets.append({"socket":socket,"targets":targets})
		if _sockets.is_empty():
			var fallback:=PacketPeerUDP.new()
			if fallback.bind(0,"*")==OK:
				fallback.set_broadcast_enabled(true)
				_sockets.append({"socket":fallback,"targets":["255.255.255.255"]})

func tick(mode:String,version:int,port:int,role:int,dt:float)->Array:
	if mode!=_mode or version!=_version or port!=_port:_start(mode,version,port)
	if _mode=="off":return []
	_clock-=dt
	var now:=Time.get_ticks_msec()
	if _mode=="host":
		if _server==null and _clock<=0.:
			_clock=INTERVAL
			var socket:=PacketPeerUDP.new()
			if socket.bind(port+1,"*")==OK:_server=socket
		if _server!=null:
			for count in mini(32,_server.get_available_packet_count()):
				var data:=parse(_server.get_packet(),version)
				var ip:=_server.get_packet_ip().trim_prefix("::ffff:")
				var remote_port:=_server.get_packet_port()
				if data.get("type","")!="query" or ip.contains(":") or not ip.is_valid_ip_address():continue
				# Rate-limit repeats and cap tracked requesters.
				var key:=ip+":"+str(remote_port)
				if now-int(_last_reply.get(key,-10000))<600:continue
				if _last_reply.size()>=64:_last_reply.clear()
				_last_reply[key]=now
				_server.set_dest_address(ip,remote_port)
				_server.put_packet(offer(version,data.token,port,role))
		return []
	if _clock<=0.:
		_clock=INTERVAL
		for e in _sockets:
			for ip in e.targets:
				if e.socket.set_dest_address(ip,port+1)==OK:e.socket.put_packet(query(version,_token))
	for e in _sockets:
		for count in mini(32,e.socket.get_available_packet_count()):
			var data:=parse(e.socket.get_packet(),version,_token)
			var ip:String=e.socket.get_packet_ip().trim_prefix("::ffff:")
			if data.get("type","")!="offer" or ip.contains(":") or not ip.is_valid_ip_address():continue
			var key:=ip+":"+str(data.port)
			if not _rooms.has(key) and _rooms.size()>=MAX_ROOMS:continue
			_rooms[key]={"ip":ip,"port":data.port,"role":data.role,"seen":now}
	for key in _rooms.keys():
		if now-int(_rooms[key].seen)>TTL_MS:_rooms.erase(key)
	var keys:=_rooms.keys()
	keys.sort()
	var result:Array=[]
	for key in keys:
		var room:Dictionary=_rooms[key]
		result.append({"ip":room.ip,"port":room.port,"role":room.role})
	return result
