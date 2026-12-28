extends SceneTree
## Boatman's service cap and his two winter gloves. Fit in mm around the
## actual Male_34 sleeve openings, in ticket, punch and head space.
const Form=preload("res://scripts/campaign/residential_mesh.gd")
const GILT=Color("d9a857")
const INK=Color("232729")
const NAVY=Color("214248")
const BAND=Color("973534")
const THREAD=Color("d0c697")
const KNIT=Color("bab097")
var b
var failures=0

func _initialize():
	call_deferred("bake")

func bake():
	b=Form.new(); headgear(); save("ferryman")
	b=Form.new(); support(); save("hold_ticket")
	b=Form.new(); punch(); save("hold_punch")
	quit(1 if failures else 0)

func save(label:String):
	var model=b.bake()
	var triangles=0
	for s in model.get_surface_count():
		triangles+=model.surface_get_array_index_len(s)/3
	var dest="res://assets/after_hours/"+label+".res"
	if ResourceSaver.save(model,dest,ResourceSaver.FLAG_COMPRESS)!=OK:
		failures+=1
	print("TAILOR ",label," ",triangles," ",model.get_aabb())

func chain(points:Array,r:float,col:Color,finish=Form.METAL,n=8):
	var arc=PackedVector3Array()
	for q in points: arc.append(q*.001)
	b.sweep(arc,r*.001,col,finish,n)

# Sweep a varying elliptical cross section through a series of stations.
# Form the normal in the same frame as the seam. Taper at the fingertips.
func knit(path:Array,radii:Array,col:Color,n=16,finish=Form.CLOTH,flute=0.):
	b.use(finish)
	var first=b.count
	var u=Vector3.RIGHT
	var ring=[]
	for i in n: ring.append(Vector2.from_angle(i*TAU/n))
	for j in path.size():
		var last=maxi(0,j-1)
		var next=mini(path.size()-1,j+1)
		var chord=path[next]-path[last]
		var t=chord.normalized()
		var v=u.cross(t).normalized()
		u=t.cross(v)
		var slope=(radii[next]-radii[last])/maxf(chord.length(),.1)
		var span=radii[j]
		for i in n:
			var p=ring[i]
			var ridge=1.+flute*float(i%2)
			var pt=(u*p.x*span.x+v*p.y*span.y)*ridge
			var face=(u*p.x/span.x+v*p.y/span.y).normalized()
			var normal=(face-t*(slope.x*p.x*p.x+slope.y*p.y*p.y)).normalized()
			var shade=(.96+.04*cos(4.*PI*j/path.size()))*(1.-.087*float(flute>0. and i%2==0))
			b.point((path[j]+pt)*.001,normal,col.darkened(1.-shade))
		if j: b.join(b.count-2*n,n)
	b.cap(first,n,false)
	b.cap(b.count-n,n,true)

func cuff(at:Vector3,drift:Vector3,span:Vector2):
	var d=drift.normalized()
	for row in [[-23.,-17.,.96,KNIT],[-18.,-12.,1.,NAVY],[-13.,-9.,1.,THREAD],[-10.,-5.,1.,NAVY],[-6.,16.,1.,KNIT]]:
		var a=row[0]; var z=row[1]
		var size=span*row[2]
		knit([at+a*d,at+(a+1.4)*d,at+(z-1.)*d,at+z*d],[size*.96,size,size*.98,size*.955],row[3],52,Form.CLOTH,.016)

func finger(path:Array,width:float):
	var radius=[]
	for i in path.size():
		var size=width*[.91,1.02,.95,1.,.91,.86,.62,.22][i]
		radius.append(Vector2(size,size*1.03))
	knit(path,radius,KNIT,12)
	var seam=[]
	for i in range(1,6):
		var pt=path[i]
		pt.x+=radius[i].x*.98
		seam.append(pt)
	chain(seam,.68,THREAD,Form.CLOTH,6)

func support():
	var wrist=Vector3(-149,-122,-61)
	var toward=Vector3(.22,1.,.29)
	cuff(wrist,toward,Vector2(52.,41.))
	knit([wrist-toward*15.,wrist,wrist+toward*20.,Vector3(-128,-78,-39),Vector3(-122,-55,-32),Vector3(-113,-36,-29),Vector3(-108,-24,-27)],
		[Vector2(44,34),Vector2(49,34),Vector2(46,33),Vector2(47,30),Vector2(49,24),Vector2(43,19),Vector2(34,12)],KNIT,22)
	for i in 4:
		var x=-153.+i*22.
		var y=[4.,23.,34.,26.][i]
		var z=-12.8
		finger([Vector3(x-3,-56,-32),Vector3(x,-40,-27),Vector3(x+7,-24,-20),Vector3(x+11,-10,-15),
			Vector3(x+14,lerpf(-10,y,.42),z),Vector3(x+16,y-5.,z),Vector3(x+17,y,z),Vector3(x+18,y+3.,z)],10.5+i*.43)
	# The thumb comes round the bottom of the card, not through the print.
	finger([Vector3(-141,-92,-45),Vector3(-124,-81,-36),Vector3(-117,-83,-20),Vector3(-112,-84,3),Vector3(-101,-76,15),Vector3(-89,-59,13),Vector3(-82,-49,12),Vector3(-80,-44,12)],13.6)

func punch():
	var wrist=Vector3(286,-59,-85)
	var up=Vector3(-.36,1.,.38)
	cuff(wrist,up,Vector2(50.,38.))
	knit([wrist-up*18.,wrist,wrist+up*17.,Vector3(251,-23,-57),Vector3(231,-8,-49),Vector3(213,9,-48),Vector3(206,22,-39),Vector3(203,31,-35)],
		[Vector2(45,31),Vector2(46,34),Vector2(48,31),Vector2(51,26),Vector2(55,21),Vector2(51,17),Vector2(47,13),Vector2(32,9)],KNIT,24)
	# Four fingers hooked over the stationary forward grip. The free red
	# handle opens into the space between the thumb pad and the fingers.
	for i in 4:
		var x=167.+22.5*i
		var end=Vector3(x-2.,-7.-i*2.,[27.,35.,40.,38.][i])
		finger([Vector3(x+12.,2.,-49.),Vector3(x+6.,21.,-35.),Vector3(x,32.,-13.),Vector3(x-2.,32.,11.),
			Vector3(x-2.,21.,end.z-1.),end+Vector3.UP*9.,end,end+Vector3.DOWN*4.],11.4-i*.35)
	finger([Vector3(275,-36,-66),Vector3(252,-34,-51),Vector3(231,-41,-43),Vector3(213,-41,-39),Vector3(196,-31,-29),
		Vector3(183,-22,-20),Vector3(175,-19,-18),Vector3(170,-18,-17)],14.5)

func headgear():
	var path=[]
	for y in [143.,151.,179.,191.,204.,217.,237.,246.,255.,262.,265.]:
		path.append(Vector3(0,y,6.+maxf(y-184.,0.)*.095))
	knit(path,[Vector2(102,106),Vector2(108,112),Vector2(109,114),Vector2(117,121),Vector2(128,135),Vector2(138,146),
		Vector2(140,149),Vector2(137,145),Vector2(116,119),Vector2(61,65),Vector2(6,8)],NAVY,58)
	for q in [[143.,149.,INK],[148.,178.,BAND],[177.,184.,INK]]:
		var r=Vector2(110.,117.)+Vector2.ONE*(q[0]-141.)*.18
		knit([Vector3(0,q[0],8),Vector3(0,q[0]+1.,8),Vector3(0,q[1]-1.,8),Vector3(0,q[1],8)],[r*.995,r*1.015,r*1.02,r*1.009],q[2],48,Form.CLOTH)
	for row in [[149.,112.,119.,9.,2.3],[178.,119.,126.,9.,2.4],[242.,140.,150.,16.,2.35]]:
		var line=[]
		for i in 55:
			var f=i*TAU/54.
			line.append(Vector3(row[1]*cos(f),row[0],row[3]+row[2]*sin(f)))
		chain(line,row[4],GILT)
	# Curved black patent visor, turned edge, a single row of stitching.
	var rim=[]
	b.use(Form.PAINT)
	var index=b.count
	for j in 4:
		for i in 35:
			var k=(i-17.)/17.
			var fraction=[0.,1.,1.,0.][j]
			var pt=Vector3(k*(95.+4.*fraction),148.-fraction*(14.-14.*k*k)-float(j>=2)*6.,113.-54.*k*k+fraction*(72.-60.*k*k))
			var normal=Vector3(.24*k,1.,.27).normalized()*(1 if j<2 else -1)
			b.point(pt*.001,normal,INK)
			if j==1: rim.append(pt-Vector3.UP*3.)
		if j>0: b.join(b.count-70,35,false)
	chain(rim,3.,Color("151d1e"),Form.PAINT)
	var seam=[]
	for p in rim: seam.append(p+Vector3(0,5.,-6.))
	chain(seam,1.,Color("928367"),Form.PAINT,6)
	var cord=[]
	for i in 41:
		var k=(i-20.)/20.
		cord.append(Vector3(116.*sin(k*1.39),156.+12.*k*k,10.+124.*cos(k*1.39)))
	chain(cord,3.8,GILT)
	for s in [-1.,1.]:
		b.rod(Vector3(s*.108,.169,.033),Vector3(s*.123,.169,.033),.009,GILT,Form.METAL,16)
		for j in 3:
			chain([Vector3(s*16.,206.-j*4.,170.),Vector3(s*34.,208.-j*6.,169.),Vector3(s*(54.-6.*j),221.-j*9.,163.)],2.6,GILT)
	b.rod(Vector3(0,.205,.138),Vector3(0,.205,.173),.022,GILT,Form.METAL,32)
	b.rod(Vector3(0,.205,.172),Vector3(0,.205,.175),.017,BAND,Form.GLAZE,26)
	chain([Vector3(-12,202,176),Vector3(-6,196,176),Vector3(0,195,176),Vector3(7,196,176),Vector3(12,202,176)],2.1,GILT)
	b.rod(Vector3(0,.194,.176),Vector3(0,.214,.176),.0021,GILT)
	b.rod(Vector3(-.007,.209,.176),Vector3(.007,.209,.176),.0021,GILT)
