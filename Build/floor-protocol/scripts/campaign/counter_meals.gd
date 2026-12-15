extends "res://scripts/campaign/prop_surface.gd"
## Original tabletop props, with the same ingredients and silhouettes as the
## small menu icons. One shared surface per dish, never a camera-facing plane.
const MENU=["food","noodle_soup","curry","dumplings","sandwich","muffin","bread"]
const CERAMIC=Color("385254")
const GLAZE=Color("88a59c")
const ECRU=Color("ffebc2")
const YOLK=Color("f5aa35")
const CHIVE=Color("769a37")
static var dishes={}
static var uncapped: ArrayMesh
var rng=RandomNumberGenerator.new()

static func serve(key: String) -> MeshInstance3D:
	if not dishes.has(key):
		var maker=new()
		maker.rng.seed=1709
		match key:
			"food","noodle_soup","curry": maker.bowl(key)
			"dumplings": maker.basket()
			"sandwich": maker.sandwich()
			"bread": maker.loaf()
			"muffin": maker.muffin()
		dishes[key]=maker.finish()
	var dish=MeshInstance3D.new()
	dish.name="Serving_"+key
	dish.mesh=dishes[key]
	return dish

# Radial profiles run from the foot over the rim to the inside. A gathered
# edge gives the steamer dumplings their pleats and the cake its paper cup.
func profile(path: Array,center: Vector3,scale: Vector2,angle: float,n:=28,fold:=0.):
	var previous=[]
	for section in path:
		var ring=[]
		for j in n:
			var r=section[0]+(fold if j%2 else 0.)
			var at=(Vector2.RIGHT.rotated(TAU*j/n)*r*scale).rotated(angle)
			ring.append(center+Vector3(at.x,section[1],at.y))
		for j in n:
			if previous.is_empty(): break
			var a=previous[j-1]; var b=previous[j]; var c=ring[j]; var d=ring[j-1]
			var dir=Vector2.RIGHT.rotated((j-.5)*TAU/n+angle)
			var normal=Vector3(dir.x*(c.y-b.y),Vector2(b.x-center.x,b.z-center.z).length()-Vector2(c.x-center.x,c.z-center.z).length(),dir.y*(c.y-b.y))
			if a!=b: face(a,b,c,normal,section[2])
			if c!=d: face(a,c,d,normal,section[2])
		previous=ring

func oval(pos: Vector3,r: Vector3,ink: Color,angle:=0.,steps:=10):
	profile([[0,-r.y,ink],[.8,-r.y*.6,ink.darkened(.18)],[1.,0,ink],[.8,r.y*.67,ink],[.46,r.y*.92,ink.lightened(.06)],[0,r.y,ink.lightened(.1)]],pos,Vector2(r.x,r.z),angle,steps)

const Spring=preload("res://scripts/campaign/spring_bottle.gd")

# The original imported bottle has a hex cap on its top 6.6% and a shoulder ending
# at y=.4343. Keep the original UVs and material below that seam. The
# threaded spout reaches exactly the same height as the sealed bottle.
static func open_bottle(holder: Node3D,opened: bool):
	if holder.has_meta("spring_bottle"):
		Spring.uncork(holder,opened)
		return
	var neck=holder.get_node_or_null("OpenSpout")
	if not neck and not opened: return
	if neck and neck.visible==opened: return
	var body=holder.get_child(0).find_children("*","MeshInstance3D",true,false)[0]
	if not neck:
		if not uncapped:
			var arrays=body.mesh.surface_get_arrays(0)
			var points=arrays[Mesh.ARRAY_VERTEX]; var indices=arrays[Mesh.ARRAY_INDEX]
			var kept=PackedInt32Array()
			for i in range(0,indices.size(),3):
				if maxf(points[indices[i]].y,maxf(points[indices[i+1]].y,points[indices[i+2]].y))<.45:
					kept.append_array(indices.slice(i,i+3))
			arrays[Mesh.ARRAY_INDEX]=kept
			uncapped=ArrayMesh.new()
			uncapped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			uncapped.surface_set_material(0,body.mesh.surface_get_material(0))
			var builder=new()
			var lip=Color("deeae9"); var tint=Color("83aab8"); var dark=Color("23445c")
			builder.profile([[12,86,tint],[12,88,Color("335f9b")],[10,89,tint],[10,92,lip],[11,92,lip],[11,93,tint],[10,93,lip],[10,96,tint],[11,96,lip],[11,97,tint],[10,97,lip],[10,100,lip],[8,100,lip],[8,88,tint],[0,88,dark]],Vector3.ZERO,Vector2.ONE,0.,16)
			dishes.spout=builder.finish()
		body.set_meta("sealed",body.mesh)
		neck=MeshInstance3D.new(); neck.name="OpenSpout"; neck.mesh=dishes.spout
		neck.layers=body.layers; neck.cast_shadow=body.cast_shadow; neck.gi_mode=body.gi_mode
		holder.add_child(neck)
	neck.visible=opened
	body.mesh=uncapped if opened else body.get_meta("sealed")

func sprinkle(count: int,radius: float,y: float,ink: Color,wide:=2.):
	for i in count:
		var pos=Vector2.RIGHT.rotated(rng.randf()*TAU)*radius*sqrt(rng.randf())
		var arm=Vector2.RIGHT.rotated(rng.randf()*PI)*rng.randf_range(2.,5.)
		strip(pos-arm,pos+arm,wide,y-1.,y+rng.randf_range(1.,2.),ink if i%3 else ink.lightened(.22))

func bowl(key: String):
	var color=CERAMIC if key=="food" else Color("36678d") if key=="noodle_soup" else Color("893b26")
	profile([[0,-32,color],[36,-32,color],[38,-26,GLAZE],[53,-20,color],[69,-8,color],[82,11,color],[85,19,GLAZE],[86,22,color],[87,26,color],[86,29,ECRU],[81,29,ECRU],[80,27,GLAZE],[76,16,color]],Vector3.ZERO,Vector2.ONE,0.)
	var stock=Color("9d471f") if key=="food" else Color("c69c4f") if key=="noodle_soup" else Color("ac5a19")
	disc(Vector2.ZERO,78,14,19,stock,32)
	sprinkle(36,71.,19.,stock.lightened(.18))
	if key=="noodle_soup":
		for i in 5:
			var last=Vector2(-59,-13+i*9)
			for j in range(1,14):
				var next=Vector2(-59+j*9,-13+i*9+sin(j*.92+i)*7)
				strip(last,next,5.,19.,23.+sin(j*.5),ECRU); last=next
		oval(Vector3(32,23,-19),Vector3(30,8,21),ECRU,.38,18)
		oval(Vector3(30,30,-20),Vector3(13,4,12),YOLK)
		for x in [-44,-29,-14]:
			oval(Vector3(x,23,-31),Vector3(13,6,21),Color("bc7250"),.48)
	else:
		var ingredients=[Color("78371c"),Color("d86722"),Color("f3c767"),Color("945331")]
		for i in 12:
			var pos=Vector2.RIGHT.rotated(i*2.4)*sqrt(i)*17.
			if key=="curry" and pos.x<0.: continue
			var len=rng.randf_range(9.,16.)
			var hue=ingredients[i%4]
			profile([[.9,13,hue],[1.,23.,hue],[.83,31.+i%4,hue.lightened(.1)],[0,33+i%4,hue.lightened(.12)]],Vector3(pos.x,0,pos.y),Vector2(len,13),i*.7,5)
		if key=="curry":
			oval(Vector3(-29,19,0),Vector3(38,19,57),ECRU,.12,18)
			for i in 45:
				var offset=Vector2.RIGHT.rotated(i*2.4)*sqrt(i/45.)
				oval(Vector3(-29+offset.x*35,38.-i*.24,offset.y*50),Vector3(5,2,2.5),Color("fff3cf"),i,6)
	sprinkle(26,65.,23.,CHIVE,4.)
	for x in [-8,4,14]:
		strip(Vector2(x-11,4),Vector2(x,14),5.,32,35,CHIVE)

func basket():
	var cane=Color("c18948"); var rim=Color("eabb7a")
	profile([[0,-28,cane],[82,-28,cane],[85,-23,cane],[85,-17,rim],[84,-16,cane],[84,7,cane],[86,8,rim],[86,14,cane],[82,15,rim],[81,-13,Color("865a34")],[0,-13,cane]],Vector3.ZERO,Vector2.ONE,0.,32)
	for i in 7:
		var at=Vector2.RIGHT.rotated(TAU*i/6.)*(51. if i<6 else 0.)
		profile([[12,-12,ECRU],[22,-3,Color("c6a16d")],[20,11,ECRU],[9,24,ECRU],[6,20,Color("be9765")],[0.,16,Color("724c34")]],Vector3(at.x,0,at.y),Vector2.ONE,i,24,3.)

func muffin():
	var paper=Color("693429")
	profile([[0,-38,paper],[26,-38,paper],[35,8,paper],[31,10,Color("c07740")],[0,9,paper]],Vector3.ZERO,Vector2.ONE,0.,36,2.)
	oval(Vector3(0,13,0),Vector3(42,23,42),Color("c8813d"),0.,18)
	for i in 11:
		var at=Vector2.RIGHT.rotated(2.4*i)*sqrt(i)*11.
		oval(Vector3(at.x,34.-i*1.2,at.y),Vector3(7,5,6),Color("453047"),i,8)

func loaf():
	var wheat=Color("b66523")
	oval(Vector3.ZERO,Vector3(99,44,53),wheat,0.,22)
	for x in [-52,-18,17,52]:
		var y=40.-absf(x)*.15
		oval(Vector3(x,y,0),Vector3(10,5,28),Color("80411a"),.44)
		oval(Vector3(x-4,y+3,0),Vector3(6,4,25),Color("efb968"),.44)
	sprinkle(23,19.,42.,ECRU)

func sandwich():
	oval(Vector3(0,-18,0),Vector3(84,15,45),Color("cd7536"),0.,18)
	for x in [-48,-16,16,48]:
		oval(Vector3(x,-8,1),Vector3(33,6,42),CHIVE,x*.01)
		oval(Vector3(x,-2,3),Vector3(30,5,44),Color("ac3926"),x*.02)
	slab([Vector2(-79,31),Vector2(-61,-38),Vector2(70,-41),Vector2(76,28),Vector2(45,53),Vector2(0,36),Vector2(-29,52)],1,5,YOLK)
	for i in range(-3,4):
		oval(Vector3(i*22,10-abs(i)*2,i*i*2-3),Vector3(19,27-abs(i)*4,47-abs(i)*6),Color("d68b37") if i%2 else Color("be6c29"),-i*.24,14)
