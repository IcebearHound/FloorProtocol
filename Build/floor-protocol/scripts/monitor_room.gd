extends RefCounted
## Eight unoccupied plates from fixed cameras. They contain no people,
## returning lamps or badges; those belong exclusively to the sampled feed.
# One full, undistorted 1264×616 die per receiver, built by atrium/viewfinder.py.
const SHEETS=[
	preload("res://assets/last_service/atrium_ch01.jpg"),
	preload("res://assets/last_service/atrium_ch02.jpg"),
	preload("res://assets/last_service/atrium_ch03.jpg"),
	preload("res://assets/last_service/atrium_ch04.jpg"),
	preload("res://assets/last_service/atrium_ch05.jpg"),
	preload("res://assets/last_service/atrium_ch06.jpg"),
	preload("res://assets/last_service/atrium_ch07.jpg"),
	preload("res://assets/last_service/atrium_ch08.jpg")
]
const GLASS=Rect2(21,51,718,350)
# Far floor Y, clear left and right margins at the far end, subject scale.
# Near limits keep feet in the aisle in front of the desks, not on the
# induction desk, the folding barrier or an occupied bed.
const MARKS=[
	Vector4(272,149,582,1.09),Vector4(237,103,375,.94),
	Vector4(237,326,427,1.11),Vector4(210,449,487,.65),
	Vector4(214,349,430,.79),Vector4(214,374,433,.74),
	Vector4(261,183,565,1.1),Vector4(254,430,580,1.12)
]
const NEAR=[
	Vector2(105,594),Vector2(239,606),Vector2(195,466),Vector2(409,530),
	Vector2(239,501),Vector2(262,509),Vector2(127,563),Vector2(323,650)
]

static func crop(camera: int) -> Rect2:
	return Rect2(Vector2.ZERO,SHEETS[camera].get_size())

static func plate(c: Control,camera: int,flash: bool):
	c.draw_texture_rect_region(SHEETS[camera],GLASS,crop(camera),Color("fff4dc") if flash else Color("adc0d6"))
	if flash: c.draw_rect(GLASS,Color("ffe0a81c"))
	c.draw_rect(GLASS,Color("506078"),false,1.)

# Project the same normalised X / depth that drives the floor map. Keep feet
# on the floor and leave room for hands, name strips and the contact shadow.
static func project(camera: int,x: float,z: float,creep: float) -> Vector3:
	var m=MARKS[camera]
	var depth=clampf(z,0.,1.)
	var left=lerpf(m.y,NEAR[camera].x,depth)
	var right=lerpf(m.z,NEAR[camera].y,depth)
	var at=lerpf(left,right,clampf(x,0.,1.))
	var y=lerpf(m.x,365.,depth)
	var factor=lerpf(m.w,1.84,depth)
	if creep>=0.:
		factor*=1.+.7*minf(creep,1.)
		y=lerpf(y,365.,.6*minf(creep,1.))
	# A long neck and the very last frame of the replay still fit the CRT.
	factor=minf(factor,minf(2.25,(y-57.)/126.))
	var margin=ceilf(factor*44.)+1.
	at=clampf(at,GLASS.position.x+margin,GLASS.end.x-margin)
	return Vector3(roundf(at),roundf(y),factor)

# This is a posture reconstruction, not the radar. Project every sole at
# its measured depth. Resolve shoulder overlap in image space only, keeping
# left/right order. Merge colliding runs around their original centre so an
# encounter at the middle of a large hall doesn't stack six faces in one pixel.
static func compose(camera: int,area: Rect2,entities: Array) -> Array:
	var layers=[]
	if not area.has_area(): return layers
	for item in entities:
		var xy=(Vector2(item.pos.x,item.pos.z)-area.position)/area.size
		var creep=float(item.get("intrusion",-1))
		var pose=project(camera,xy.x,xy.y,creep)
		var stretched=item.odd or creep>.72
		layers.append({"item":item,"stretched":stretched,"height":pose.z,"foot":Vector2(pose.x,pose.y),
			"left":(28 if stretched else 15)*pose.z,"right":(26 if stretched else (33 if item.badge else 15))*pose.z})
	if layers.size()<2: return layers
	layers.sort_custom(func(a,b): return a.foot.x<b.foot.x)
	var stride=[0.]
	for i in range(1,layers.size()):
		stride.append(stride.back()+layers[i-1].right+layers[i].left+4.)
	# Keep every silhouette and badge inside the bezel even in a crowd.
	var spread=minf(1.,535./stride.back())
	var runs=[]
	for i in layers.size():
		var centre=layers[i].foot.x-stride[i]*spread
		var count=1
		while not runs.is_empty() and runs.back().x>centre:
			var previous=runs.pop_back()
			centre=(centre*count+previous.x*previous.y)/(count+previous.y)
			count+=int(previous.y)
		runs.append(Vector2(centre,count))
	var index=0
	for run in runs:
		var start=clampf(run.x,102.,637.-stride.back()*spread)
		for i in int(run.y):
			layers[index].foot.x=roundf(start+stride[index]*spread)
			index+=1
	layers.sort_custom(func(a,b): return a.item.pos.z<b.item.pos.z)
	return layers

static func reconnect(c: Control,font: Font,left: float):
	var amber=Color("e5ad79")
	var muted=Color("42504d")
	var center=GLASS.get_center()
	var turn=clampf(1.-left/6.,0.,1.)
	c.draw_rect(GLASS,Color("101918"))
	for y in range(53,401,4): c.draw_line(Vector2(22,y),Vector2(738,y),Color("040d0c75"))
	for i in 60:
		var a=Vector2.UP.rotated(i*TAU/60.)
		c.draw_line(center+a*72,center+a*(84 if i%5==0 else 78),amber if i<turn*60. else muted,2.,true)
	# The two open ends meet at the dial. Each pair lights as a second elapses.
	for dir in [-1.,1.]:
		var axis=Vector2.RIGHT*dir
		var plug=center+axis*110
		c.draw_line(plug,center+axis*330,muted,2.)
		for j in 6:
			c.draw_rect(Rect2(center+axis*(310-32*j)-Vector2(13,2),Vector2(26,4)),amber if turn*6.>j else muted)
		c.draw_circle(plug,6.,amber,false,2.,true)
	c.draw_string(font,center+Vector2(-68,-20),"重新接线",HORIZONTAL_ALIGNMENT_CENTER,136,17,amber)
	c.draw_string(font,center+Vector2(-68,33),"%02d" % ceili(left),HORIZONTAL_ALIGNMENT_CENTER,136,48,Color("f4ebd6"))
	c.draw_rect(Rect2(20,418,5,39),amber)
	c.draw_string(font,Vector2(40,445),"影像中断",HORIZONTAL_ALIGNMENT_LEFT,-1,21,amber)
	c.draw_string(font,Vector2(739-240,445),"人形  —     /     举证  —",HORIZONTAL_ALIGNMENT_RIGHT,240,18,Color("86948f"))

# Long name strips can be wider than the spacing between shoulders.
static func berth(foot: Vector2,width: float,used: Array[Rect2]) -> Rect2:
	var box=Rect2(roundf(foot.x-.5*width),roundf(foot.y)+7,width,22)
	box.position.x=clampf(box.position.x,25.,735.-width)
	for row in 5:
		var lane=box
		lane.position.y=box.position.y-26*row
		var near=lane
		var far=lane
		for k in used.size()+1:
			var blocked=false
			for slot in used:
				if near.intersects(slot.grow(3)):
					near.position.x=slot.position.x-width-3
					blocked=true
				if far.intersects(slot.grow(3)):
					far.position.x=slot.end.x+3
					blocked=true
			if not blocked: break
		var ok=near.position.x>=25.
		if far.end.x<=735. and (not ok or far.position.x-lane.position.x<lane.position.x-near.position.x):
			return far
		if ok: return near
	return box

static func indicator(c: Control,font: Font,foot: Vector2,factor: float,item: Dictionary,used: Array[Rect2]):
	if not item.odd and not item.badge: return
	var color=Color("ffb68a") if item.odd else Color("dcebd9")
	var words="姿态异常" if item.odd else str(item.label)
	var px=15 if item.odd else 14
	var width=ceili(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+12
	var box=berth(foot,width,used)
	used.append(box)
	var at=box.position
	if absf(foot.x-box.get_center().x)>width*.5:
		var end=Vector2(clampf(foot.x,at.x+4,box.end.x-4),at.y)
		c.draw_line(foot+Vector2.DOWN*2,end,Color("071310"),3.,true)
		c.draw_line(foot+Vector2.DOWN*2,end,color,1.,true)
	if item.odd:
		# Four brackets track the pose without drawing through the head.
		var halo=Rect2(foot+Vector2(-34,-126)*factor,Vector2(68,133)*factor)
		for side in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
			var edge=halo.get_center()+halo.size*.5*side
			c.draw_polyline(PackedVector2Array([edge-Vector2(10*side.x,0),edge,edge-Vector2(0,8*side.y)]),color,1.8,true)
	c.draw_rect(box,Color("071310ed"))
	c.draw_string(font,at+Vector2(0,16),words,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)
