extends RefCounted

# Pixel clusters in world space. Drawn under every actor and telegraph.
static func paint(n:Node2D,cam:Vector2,center:Vector2)->void:
	var origin:=Vector2i((cam/320.).floor())
	for y in range(origin.y-2,origin.y+3):
		for x in range(origin.x-3,origin.x+4):
			var k:=posmod(hash(Vector2i(x,y)),65521)
			var ruin:=k%9==0 or (x==-2 and y==0)
			if not ruin and k%5==0:continue
			var pos:=Vector2(x*320+88+k%144,y*320+85+(k*37)%150)
			if pos.length()<190.:continue
			var p:=(pos-cam+center).round()
			if not Rect2(-160,-40,center.x*2+320,center.y*2+200).has_point(p):continue
			n.draw_set_transform(p,0,Vector2(-2 if k%2 else 2,2))
			if ruin:wall(n,k)
			else:tree(n,k)
	n.draw_set_transform(Vector2.ZERO,0)

static func block(n:Node2D,x:int,y:int,w:int,h:int,c:String)->void:
	n.draw_rect(Rect2(x,y,w,h),Color(c))

static func tree(n:Node2D,k:int)->void:
	var h:=29+k%15
	var spread:=9+k%6
	block(n,-13,-2,28,4,"101420")
	block(n,-7,-4,16,5,"202230")
	for j in h:
		var x:=roundi(sin(j*.13+k)*1.6)
		block(n,x-3,-j,5,1,"181923")
		block(n,x-2,-j,1,1,"49404a")
	for j in 5:
		var side:=1 if j%2 else -1
		for r in 10:
			block(n,side*r,-10-j*4-roundi(r*.8),2,2,"373241")
	for tier in 4:
		var cy:=-h+tier*6
		var radius:=spread-6+tier*2
		for dy in range(-8,5):
			var half:=maxi(1,roundi(radius*(dy+9)/13.0)) if k%3 else roundi(radius*sqrt(maxf(0.,1.-pow((dy+2)/7.,2))))
			var off:=roundi(sin(tier+k)*2.)
			block(n,off-half,cy+dy,half*2+1,1,"16242e" if dy<3 else "111b29")
			if dy<2:
				block(n,off-half,cy+dy,half+1,1,"24404a" if k%2 else "28374a")
				if (dy+tier)%3!=0:block(n,off-half,cy+dy,2,1,"39605d" if k%2 else "43506a")
		for j in 6:
			block(n,(j*7+k)%maxi(2,radius*2)-radius,cy+3,2,1+(j+k)%3,"152230")

# Stone fragments share one palette, but are assembled into four distinct footprints.
# All elements are deliberately below actors and are non-blocking.
static func stone(n:Node2D,x:int,y:int,rows:int,k:int)->void:
	block(n,x-1,y-2,8,4,"111723")
	for j in rows:
		var yy:=y-3-j*3
		block(n,x,yy,6,3,"242938")
		block(n,x,yy,5,2,"383b4b" if (k+j)%3 else "303545")
		if j==rows-1:
			block(n,x,yy-1,6,1,"545365")
			if k%4==1:block(n,x,yy-1,3,2,"30504b")

static func course(n:Node2D,x:int,y:int,dx:int,dy:int,count:int,k:int,gap:int=-10,pillars:bool=false)->void:
	for i in count:
		if i==gap or i==gap+1:continue
		var rows:=1+posmod(hash(Vector2i(k,i)),4)
		if pillars and (i==gap-1 or i==gap+2):rows=7
		stone(n,x+i*dx,y+i*dy,rows,k+i)

static func wall(n:Node2D,k:int)->void:
	var length:=10+k%6
	var left:=-length*3
	var right:=left+(length-1)*6
	var gate:=3+k%4
	var depth:=6+(k/11)%5
	var layout:=posmod(k/9,4)
	# Faint flagstones ground the ruin without resembling collectible items.
	for j in 17:
		var px:=(j*23+k)%maxi(12,length*6)-length*3
		var py:=(j*17+k)%maxi(12,depth*4)+3
		block(n,px,py,4+j%4,2,"202735")
	match layout:
		0: # A ruined corner of a long hall.
			course(n,left,0,6,0,length,k,gate)
			course(n,left,4,0,4,depth,k+19)
		1: # Broken gatehouse, lintel and two tall jambs.
			course(n,left,0,6,0,length,k,gate,true)
			if k%3!=0:
				block(n,left+(gate-1)*6,-24,24,4,"353948")
				block(n,left+(gate-1)*6,-25,24,1,"565669")
			course(n,right,4,0,4,depth-2,k+41)
		2: # Remains of three sides of a tiny courtyard.
			course(n,left,0,6,0,length,k,gate)
			course(n,left,4,0,4,depth,k+19,2)
			course(n,right,4,0,4,depth,k+41,depth-3)
		3: # Two parallel rows of shattered walls, a ruined nave.
			course(n,left,0,6,0,length,k,gate)
			course(n,left+6,depth*4,6,0,length-2,k+23,2)
			stone(n,left,depth*2,5,k+11)
			stone(n,right,depth*2,4,k+29)
	for j in 10:
		block(n,(j*23+k)%maxi(12,length*6)-length*3,(j*17+k)%24+2,2+j%3,2,"343846")
