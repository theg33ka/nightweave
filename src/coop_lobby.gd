extends RefCounted
# Reliable, server-owned reservations. A rejected request never steals a role.
var entries:Dictionary={}
func occupied(role:int,except:int)->bool:
	for id in entries:
		if int(id)!=except and int(entries[id].role)==role:return true
	return false
func add(id:int,role:int,arm:int,locked:bool=false)->void:
	var choice:=role if role>=0 and role<8 and not occupied(role,id) else -1
	entries[id]={"role":choice,"arm":clampi(arm,0,2),"ready":false,"locked":locked and choice>=0}
func select(id:int,role:int,arm:int)->bool:
	if not entries.has(id) or role<0 or role>=8 or arm<0 or arm>2:return false
	var entry:Dictionary=entries[id]
	if entry.locked or occupied(role,id):return false
	entry.role=role;entry.arm=arm;entry.ready=false
	return true
func ready(id:int,value:bool)->bool:
	if not entries.has(id) or int(entries[id].role)<0:return false
	entries[id].ready=value
	return true
func can_start()->bool:
	if entries.size()!=2:return false
	var seen:Dictionary={}
	for p in entries.values():
		if not p.ready or int(p.role)<0 or seen.has(p.role):return false
		seen[p.role]=true
	return true
