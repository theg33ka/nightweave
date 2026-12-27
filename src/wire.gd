extends RefCounted
# Compact view centred on the receiving player. The server still simulates the entire party.
const GROUPS:=["mobs","shots","gems","fx","hazards"]
const STRIDES:=[11,10,10,6,6]
const LAUNCH_STRIDE:=12
const LAUNCH_LIMIT:=12
const HERO_FX:=["frost","vine","line","return","fox","trapline","scan","burst","trap","radio","well","sat","spark","seed","sigil","mirror","crest","ward","lure","cone","bastion","anchor_well"]
static func pack(f:Dictionary,id:int)->PackedByteArray:
	var payload:=f.duplicate(false)
	var centre:=Vector2(f.players[id].p).round()
	payload["o"]=centre
	for g in range(5):
		var key:String=GROUPS[g]
		var src:PackedVector2Array=f[key]
		var step:=3 if g<2 else 2
		var bytes:=PackedByteArray()
		var size:int=STRIDES[g]
		bytes.resize(src.size()/step*size)
		var cursor:=0
		for i in range(0,src.size(),step):
			var pos:=src[i]-centre
			if absf(pos.x)>900.0 or absf(pos.y)>630.0:continue
			bytes.encode_s16(cursor,roundi(pos.x*8.))
			bytes.encode_s16(cursor+2,roundi(pos.y*8.))
			var attrs:=src[i+1]
			if g<=2:
				bytes.encode_u32(cursor+4,int(attrs.x))
				if g==2:bytes.encode_u16(cursor+8,clampi(int(attrs.y),0,65535))
				else:
					bytes[cursor+8]=int(attrs.y)
					var extra:=src[i+2]
					if g==0:
						bytes[cursor+9]=clampi(roundi(extra.x*255.),0,255)
						bytes[cursor+10]=roundi(fposmod(extra.y,TAU)*255./TAU)
					else:bytes[cursor+9]=roundi(fposmod(extra.angle(),TAU)*255./TAU)
			elif g==3:
				bytes[cursor+4]=int(attrs.x);bytes[cursor+5]=clampi(roundi(attrs.y*200.),0,255)
			else:
				bytes[cursor+4]=clampi(roundi(attrs.x),0,255);bytes[cursor+5]=clampi(roundi(attrs.y*255.),0,255)
			cursor+=size
		bytes.resize(cursor)
		payload[key]=bytes
	var hero_bytes:=PackedByteArray()
	var effects:Array=f.get("hero_fx",[])
	hero_bytes.resize(effects.size()*12)
	var q:=0
	for e in effects:
		var k:int=HERO_FX.find(e.kind)
		if k<0:continue
		var a:=Vector2(e.a)-centre
		var b:=Vector2(e.b)-(centre if k<7 else Vector2.ZERO)
		if absf(a.x)>1050. or absf(a.y)>760.:
			if k>=7 or absf(b.x)>1050. or absf(b.y)>760.:continue
		hero_bytes[q]=clampi(int(e.k),0,7);hero_bytes[q+1]=k
		hero_bytes.encode_s16(q+2,clampi(roundi(a.x*16.),-32768,32767));hero_bytes.encode_s16(q+4,clampi(roundi(a.y*16.),-32768,32767))
		hero_bytes.encode_s16(q+6,clampi(roundi(b.x*16.),-32768,32767));hero_bytes.encode_s16(q+8,clampi(roundi(b.y*16.),-32768,32767))
		hero_bytes[q+10]=clampi(roundi(e.life*100.),0,255);hero_bytes[q+11]=clampi(roundi(e.max*100.),1,255)
		q+=12
	hero_bytes.resize(q)
	payload["hero_fx"]=hero_bytes
	var event_bytes:=PackedByteArray()
	var events:Array=f.get("damage_events",[])
	event_bytes.resize(events.size()*15)
	var cursor:=0
	for e in events:
		var at:=Vector2(e.p)-centre
		if absf(at.x)>950. or absf(at.y)>680.:continue
		event_bytes.encode_u32(cursor,int(e.id))
		event_bytes.encode_s16(cursor+4,roundi(at.x*8.))
		event_bytes.encode_s16(cursor+6,roundi(at.y*8.))
		event_bytes.encode_float(cursor+8,float(e.amount))
		event_bytes[cursor+12]=(1 if e.crit else 0)|(2 if bool(e.get("dead",false)) else 0)|(clampi(int(e.get("kind",0)),0,15)<<2)
		event_bytes[cursor+13]=clampi(roundi((float(f.t)-float(e.born))*100.),0,255)
		event_bytes[cursor+14]=clampi(int(e.get("source",-1))+1,0,9)
		cursor+=15
	event_bytes.resize(cursor)
	payload["damage_events"]=event_bytes
	# Separate tiny real muzzle-history group, not another projectile state.
	# Newest/nearby first: 12 bytes/event, at most 12 and optional under load.
	var launches:Array=f.get("shot_launches",[])
	var launch_bytes:=PackedByteArray()
	launch_bytes.resize(mini(launches.size(),LAUNCH_LIMIT)*LAUNCH_STRIDE)
	var lc:=0
	for i in range(launches.size()-1,-1,-1):
		if lc>=launch_bytes.size():break
		var e:Dictionary=launches[i]
		var at:=Vector2(e.p)-centre
		if absf(at.x)>950. or absf(at.y)>680.:continue
		launch_bytes.encode_u32(lc,int(e.id))
		launch_bytes.encode_s16(lc+4,roundi(at.x*8.))
		launch_bytes.encode_s16(lc+6,roundi(at.y*8.))
		launch_bytes[lc+8]=roundi(fposmod(Vector2(e.dir).angle(),TAU)*255./TAU)
		launch_bytes[lc+9]=clampi(roundi(float(e.span)*4.),0,160)
		launch_bytes[lc+10]=clampi(roundi((float(f.t)-float(e.born))*100.),0,50)
		launch_bytes[lc+11]=clampi(int(e.meta),0,35)
		lc+=LAUNCH_STRIDE
	launch_bytes.resize(lc)
	payload["shot_launches"]=launch_bytes
	var raw:=var_to_bytes(payload)
	var z:=raw.compress(FileAccess.COMPRESSION_FASTLZ)
	# If launch trails would worsen a dense snapshot near ENet's MTU, retain
	# only four newest nearby traces. Never trim game state here.
	if z.size()+4>1320 and launch_bytes.size()>4*LAUNCH_STRIDE:
		payload["shot_launches"]=launch_bytes.slice(0,4*LAUNCH_STRIDE)
		raw=var_to_bytes(payload);z=raw.compress(FileAccess.COMPRESSION_FASTLZ)
	var ret:=PackedByteArray();ret.resize(4);ret.encode_u32(0,raw.size());ret.append_array(z)
	return ret
static func unpack(buf:PackedByteArray)->Dictionary:
	if buf.size()<5 or buf.size()>65536:return {}
	var n:=buf.decode_u32(0)
	if n<1 or n>65536:return {}
	var raw:=buf.slice(4).decompress(n,FileAccess.COMPRESSION_FASTLZ)
	if raw.size()!=n:return {}
	var f=bytes_to_var(raw)
	if not f is Dictionary or not f.get("o") is Vector2:return {}
	var centre:Vector2=f.o
	for g in range(5):
		var key:String=GROUPS[g]
		var b=f.get(key)
		var s:int=STRIDES[g]
		if not b is PackedByteArray or b.size()%s!=0:return {}
		var dst:=PackedVector2Array()
		for o in range(0,b.size(),s):
			dst.append(centre+Vector2(b.decode_s16(o),b.decode_s16(o+2))*.125)
			if g<2:
				var k:int=b[o+8]
				if (g==0 and k>8) or (g==1 and k>35):return {}
				dst.append(Vector2(b.decode_u32(o+4),k))
				if g==0:dst.append(Vector2(b[o+9]/255.,b[o+10]*TAU/255.))
				else:dst.append(Vector2.from_angle(b[o+9]*TAU/255.)*float([470.,260.,225.,575.][k%4]))
			elif g==2:dst.append(Vector2(b.decode_u32(o+4),b.decode_u16(o+8)))
			elif g==3:dst.append(Vector2(b[o+4],b[o+5]/200.))
			else:dst.append(Vector2(b[o+4],b[o+5]/255.))
		f[key]=dst
	var eb=f.get("hero_fx")
	if not eb is PackedByteArray or eb.size()%12!=0:return {}
	var effects:Array=[]
	for q in range(0,eb.size(),12):
		var k:int=eb[q+1]
		if k>=HERO_FX.size() or eb[q]>7:return {}
		var a:=Vector2(eb.decode_s16(q+2),eb.decode_s16(q+4))*.0625+centre
		var b:=Vector2(eb.decode_s16(q+6),eb.decode_s16(q+8))*.0625+(centre if k<7 else Vector2.ZERO)
		effects.append({"k":eb[q],"kind":HERO_FX[k],"a":a,"b":b,"life":float(eb[q+10])*.01,"max":float(eb[q+11])*.01})
	f["hero_fx"]=effects
	var event_bytes=f.get("damage_events",PackedByteArray())
	if not event_bytes is PackedByteArray or event_bytes.size()%15!=0 or event_bytes.size()>96*15:return {}
	var events:Array=[]
	for i in range(0,event_bytes.size(),15):
		var amount:float=event_bytes.decode_float(i+8)
		if not is_finite(amount) or amount<=0.:continue
		events.append({"id":event_bytes.decode_u32(i),"p":centre+Vector2(event_bytes.decode_s16(i+4),event_bytes.decode_s16(i+6))*.125,"amount":amount,"crit":bool(event_bytes[i+12]&1),"dead":bool(event_bytes[i+12]&2),"kind":(int(event_bytes[i+12])>>2)&15,"source":clampi(int(event_bytes[i+14])-1,-1,8),"born":float(f.t)-event_bytes[i+13]*.01})
	f["damage_events"]=events
	var launch_bytes=f.get("shot_launches",PackedByteArray())
	if not launch_bytes is PackedByteArray or launch_bytes.size()%LAUNCH_STRIDE!=0 or launch_bytes.size()>LAUNCH_LIMIT*LAUNCH_STRIDE:return {}
	var launches:Array=[]
	for i in range(0,launch_bytes.size(),LAUNCH_STRIDE):
		if launch_bytes[i+11]>35 or launch_bytes[i+9]>160 or launch_bytes[i+10]>50:continue
		launches.append({"id":launch_bytes.decode_u32(i),"p":centre+Vector2(launch_bytes.decode_s16(i+4),launch_bytes.decode_s16(i+6))*.125,"dir":Vector2.from_angle(launch_bytes[i+8]*TAU/255.),"span":launch_bytes[i+9]*.25,"meta":int(launch_bytes[i+11]),"born":float(f.t)-launch_bytes[i+10]*.01})
	f["shot_launches"]=launches
	f.erase("o")
	return f
