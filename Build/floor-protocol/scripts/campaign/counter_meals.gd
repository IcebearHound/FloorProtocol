extends "res://scripts/campaign/prop_surface.gd"
## Bag, equipment viewport, shop and shared table use the same solid.
const Kitchen=preload("res://scripts/campaign/porcelain_kitchen.gd")
const SNACKS=preload("res://scripts/campaign/food_catalog.gd").SNACKS
const MENU=["food","noodle_soup","curry","dumplings","sandwich","muffin","bread"]+SNACKS
const Slice=preload("res://scripts/campaign/five_day_pizza_slice.gd")
const EDIBLES=MENU+["pizza"]
static var bites={}
static var dishes={}
static var uncapped: ArrayMesh

static func portion(key: String,after: bool) -> ArrayMesh:
	if key=="pizza": return Slice.Oven.portion(0,Slice.BITTEN[1 if after else 0])
	var cache=bites if after else dishes
	if not cache.has(key):
		var cook=preload("res://scripts/campaign/pocket_snack.gd").new() if key in SNACKS else Kitchen.new()
		cache[key]=cook.cook(key,after)
	return cache[key]

static func serve(key: String) -> MeshInstance3D:
	var dish=MeshInstance3D.new()
	dish.name="Serving_"+key
	dish.mesh=portion(key,false)
	return dish

static func tasted(holder: Node3D,key: String,after: bool):
	var serving=holder.find_child("IndexedPizza" if key=="pizza" else "Serving_"+key,true,false) as MeshInstance3D
	if not serving:return
	var shape=portion(key,after)
	if serving.mesh!=shape:serving.mesh=shape

# Legacy cap profile for the original imported bottle.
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
