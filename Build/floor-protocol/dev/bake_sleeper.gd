extends SceneTree
## The hand that returns a cell. Poses share the underside of the walnut
## rail, the curved cell and the actual floor plane. All stations in mm.
const Form=preload("res://scripts/campaign/residential_mesh.gd")
const Patina=preload("res://shaders/cinder_skin.gdshader")
const BASE=Color("928877")
const LID=Color("80716a")
const KNOT=Color("603f38")
const NAIL=Color("51464491")
const EDGE=Color("a4987e91")
const THREAD=Color("9c231619")
const LIGHT=Color("dc683621")
const COPPER=Color("d8a05221")
const SICKLE=Vector3(241.,34.72,0.)
var b
var furthest=100.
var nearest=500.
var hand=0

func _initialize(): call_deferred("cut")

func cut():
	var mesh=ArrayMesh.new()
	var poses=[]
	var base=[]
	for pose in 3:
		hand=pose
		b=Form.new()
		wrist()
		for i in 5: digit(i)
		var cloth=b.tool.commit_to_arrays()
		print("WAKING ",pose," points=",b.count," triangles=",cloth[Mesh.ARRAY_INDEX].size()/3," y=",furthest," cell clearance mm=",nearest-.03472*1000.)
		if pose==0: base=cloth
		else:
			if cloth[Mesh.ARRAY_INDEX]!=base[Mesh.ARRAY_INDEX]:
				push_error("Different topology on moving fingers"); quit(1); return
			mesh.add_blend_shape("Tap" if pose==1 else "Recoil")
			var shape=[]
			shape.resize(Mesh.ARRAY_MAX)
			for layer in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]: shape[layer]=cloth[layer]
			poses.append(shape)
	if furthest<-.8 or nearest<31.2: push_error("Contact penetrates the floor or the battery"); quit(1); return
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,poses)
	var skin=ShaderMaterial.new()
	skin.shader=Patina
	mesh.surface_set_material(0,skin)
	var path="res://assets/after_hours/cinder_palm.res"
	var saved=ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
	if saved!=OK: push_error("Unable to bake the hand"); quit(1); return
	quit()

# A loft along the bone centres. Keep a flattened cross section over
# the metacarpals and let each tendon subside into the back of the hand.
func loft(path:Array,w:Array,h:Array,palette:Array,n=20,side=Vector3.BACK,back=false):
	b.use(0)
	var first=b.count
	var u=side
	for j in path.size():
		var left=maxi(0,j-1)
		var right=mini(j+1,path.size()-1)
		var span=path[right]-path[left]
		var t=span.normalized()
		var up=u.cross(t).normalized()
		u=t.cross(up)
		var slope=Vector2(w[right]-w[left],h[right]-h[left])/maxf(1.,span.length())
		for i in n:
			var q=Vector2.from_angle(TAU*i/n)
			var v=Vector2(signf(q.x)*pow(absf(q.x),.83),signf(q.y)*pow(absf(q.y),.76)) if back else q
			var ridge=0.
			if back and v.y>0.:
				ridge=3.*pow(.5+.5*cos(v.x*12.6+PI),5.)*v.y*smoothstep(1.,100.,path[j].x)
			var at=path[j]+u*(w[j]*v.x)+up*(v.y*h[j]+ridge)
			var normal=(u*q.x/w[j]+up*q.y/h[j]).normalized()
			normal=(normal-t*(slope.x*q.x*q.x+slope.y*q.y*q.y)).normalized()
			var c=palette[j] if palette.size()>1 else palette[0]
			var tone=.93+.080*v.y+ridge*.025
			contact(at)
			b.point(at*.001,normal,Color(c.r*tone,c.g*tone,c.b*tone,c.a))
		if j: b.join(b.count-n*2,n)
	b.cap(first,n,false)
	b.cap(b.count-n,n,true)

func contact(at:Vector3):
	furthest=minf(furthest,at.y)
	if absf(at.z)<120. and hand==0:
		nearest=minf(nearest,Vector2(at.x-SICKLE.x,at.y-SICKLE.y).length())

func line(points:Array,size:float,c:Color,n=7):
	var arc=PackedVector3Array()
	for v in points: arc.append(v*.001)
	b.sweep(arc,size*.001,c,0,n)

func wrist():
	var stations=[
		[-590,91,12,75,67],[-410,96,9,66,64],[-315,90,6,62,60],[-242,84,4,55,53],
		[-117,68,1,46,39],[-91,68,1,46,38],[-52,62,1,47,36],[-35,61,2,51,37],
		[-21,61,3,50,35],[-14,62,2,47,33],[-9,61,1,46,32],
		[-6,62,0,45,31],[0,62,0,46,32],[14,63,-2,48,35],[28,67,-5,55,35],
		[49,73,-7,65,34],[69,79,-5,69,32],[98,89,-3,71,29],[116,94,-1,70,26],
		[130,97,1,67,26],[140,98,1,61,23],[150,97,2,55,18],[156,96,2,46,8]]
	var path=[]; var z=[]; var y=[]; var dyes=[]
	for p in stations:
		path.append(Vector3(p[0],p[1],p[2]))
		z.append(float(p[3])); y.append(float(p[4]))
		var tone=BASE.lerp(LID,.51+.46*sin(p[0]*.071))
		if p[0]==-9 or p[0]==-6: tone=KNOT
		elif p[0]>100: tone=BASE.lerp(Color("a09782"),.52)
		if p[0]<-190: tone=tone.darkened(.39)
		dyes.append(tone)
	loft(path,z,y,dyes,52,Vector3.BACK,true)
	# Two turns of the same red cord used at the east gate, frayed tail
	# and a single split brass ring on the ulnar side.
	for i in 3:
		var loop=[]
		for j in 65:
			var a=j*TAU/64.
			loop.append(Vector3(-5.-i*5.+1.3*cos(4.*a),62.+(34.+i)*sin(a),2.+(49.+i)*cos(a)))
		line(loop,2.92,THREAD,8)
		for j in loop.size(): loop[j]+=Vector3(1.5,1.8*sin(j*TAU/64.),1.8*cos(j*TAU/64.))
		line(loop,.61,LIGHT,5)
	line([Vector3(-11,87,37),Vector3(-17,88,42),Vector3(-20,82,50),Vector3(-22,66,58),Vector3(-37,55,64),Vector3(-60,36,71),Vector3(-66,18,74),Vector3(-79,4,77),Vector3(-98,3,88)],2.4,THREAD,9)
	var ring=[]
	for i in 39:
		var a=-.94+i*5.95/38.
		ring.append(Vector3(-14+12.*cos(a),88.+12.*sin(a),44.+4.*cos(a)))
	line(ring,2.1,COPPER,9)

func digit(i:int):
	# MCP, proximal joint, distal joint and pad. The middle two nails
	# overhang the cell; the other three fingers never touch the metal.
	var bases=[Vector3(39,67,-34),Vector3(123,95,-44),Vector3(125,99,-13),Vector3(124,96,17),Vector3(115,91,46)]
	var first=[Vector3(107,65,-82),Vector3(196,129,-58),Vector3(209,136,-18),Vector3(201,127,28),Vector3(178,98,76)]
	var second=[Vector3(152,45,-110),Vector3(261,96,-64),Vector3(282,95,-21),Vector3(273,83,38),Vector3(239,88,102)]
	var pads=[Vector3(183,17,-124),Vector3(288,49,-74),Vector3(299,28,-29),Vector3(295,31,39),Vector3(273,65,128)]
	var size=[20.,17.,17.4,15.,12.2][i]
	var a=bases[i]; var joint=first[i]; var tip=second[i]; var d=pads[i]
	if hand==1:
		if i==1 or i==2:
			var amt=1. if i==1 else .28
			tip+=Vector3(18,-28,2)*amt
			joint+=Vector3(10,-9,4)*amt
			d+=Vector3(25,-33,4)*amt
		if i==3: d+=Vector3(8.,12.,-2.)
		if i==4: d+=Vector3(10.,12.,9.)
	elif hand==2:
		tip+=Vector3(6,66,(i-2)*24) if i else Vector3(-19,28,-29)
		joint+=Vector3(0,27,(i-2)*6.) if i else Vector3(0,18,-18)
		d+=Vector3(15,95,(i-2)*39) if i else Vector3(-29,41,-60)
	var path=[]; var dyes=[]; var radii=[]; var heights=[]
	var bone=[a,joint,tip,d]
	var chalk=Color("afa085")
	var dark=Color("6b5552")
	var rows=[
		[.00,1.21,LID],[.15,1.12,chalk],[.26,1.02,BASE],[.52,.87,BASE],[.72,.83,LID],[.85,.88,dark],
		[.91,.996,LID],[.97,1.012,chalk],[1.018,.971,LID],[1.051,.984,BASE],[1.082,.913,dark],[1.17,.84,LID],
		[1.32,.754,BASE],[1.57,.735,BASE],[1.83,.77,LID],[1.92,.808,dark],[1.97,.90,LID],[2.024,.865,BASE],
		[2.079,.79,dark],[2.19,.71,LID],[2.37,.696,BASE],[2.68,.718,LID],[2.88,.736,dark],
		[3.0,.632,LID]]
	var axis=(d-tip).normalized()
	for row in rows:
		var j=mini(2,int(row[0]))
		var v=bone[j].lerp(bone[j+1],row[0]-j)
		path.append(v); dyes.append(row[2])
		radii.append(row[1]*size)
		heights.append(row[1]*size*(.77 if row[0]<.2 else 1.01))
	path.append(d+axis*size*.333); dyes.append(KNOT); radii.append(size*.47); heights.append(size*.4)
	path.append(d+axis*size*.5); dyes.append(dark); radii.append(size*.25); heights.append(size*.18)
	loft(path,radii,heights,dyes,20)
	var right=axis.cross(Vector3.UP).normalized()
	if not i: right=axis.cross(Vector3(0.,.7,-.6)).normalized()
	var top=right.cross(axis).normalized()
	# Curved translucent-looking dead nails with a lifted free edge.
	var arc=[d-axis*size*1.48+top*size*.52,d-axis*size*1.29+top*size*.61,d-axis*size*.9+top*size*.68,d-axis*size*.15+top*size*.661,d+axis*size*.26+top*size*.635,d+axis*size*.51+top*size*.56]
	var length=minf(.95*size, maxf(0.,arc[-1].y-3.))
	arc.append(arc[-1]+axis*length+top*size*.017)
	var width=[]; var crown=[]
	for amount in [.3,.47,.513,.54,.48,.37,.21]:
		width.append(amount*size)
		crown.append(size*amount*.216)
	loft(arc,width,crown,[KNOT,NAIL,NAIL,NAIL,NAIL,EDGE,EDGE],14,right)
