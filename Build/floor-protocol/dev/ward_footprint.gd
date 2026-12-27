extends SceneTree
## Signed plan offsets for the original architect's floor. R: distance to
## the actual skirting face, G: fixture penumbra, B: wear beneath the doors.
## Not a baked lighting scenario. Live doors and actors still cast shadows.
const N=2048
const SIDE=96.
const ORIGIN=Vector2(-48,-68)
const STEP=SIDE/N
var plate:Image
var footprints=0

func island(p: Vector2,along: Vector2,w: float,d: float,channel: int,radius: float):
	var across=along.orthogonal()
	var half=along.abs()*w+across.abs()*d+Vector2.ONE*radius
	var start=(p-half-ORIGIN)/STEP
	var stop=(p+half-ORIGIN)/STEP
	var offset=ORIGIN-p+Vector2.ONE*STEP*.5
	for y in range(maxi(0,floori(start.y)),mini(N,ceili(stop.y))):
		for x in range(maxi(0,floori(start.x)),mini(N,ceili(stop.x))):
			var sample=Vector2(x,y)*STEP+offset
			var u=maxf(0.,absf(sample.dot(along))-w)
			var v=maxf(0.,absf(sample.dot(across))-d)
			var t=(u*u+v*v)/(radius*radius)
			if t>=1.: continue
			var color=plate.get_pixel(x,y)
			color[channel]=minf(color[channel],sqrt(t))
			plate.set_pixel(x,y,color)

func prop(m: MeshInstance3D,world: Transform3D):
	if not m.mesh: return
	var bounds=m.get_aabb()
	var size=bounds.size*world.basis.get_scale().abs()
	var here=world*bounds.get_center()
	if here.y-size.y*.5>.093 or size.y<.18 or size.x*size.z<.013: return
	if minf(size.x,size.z)<.046 or absf(world.basis.y.normalized().y)<.996: return
	var axis=Vector2(world.basis.x.x,world.basis.x.z).normalized()
	if axis.length_squared()<.7: return
	# Contract open-backed chairs and the recess beneath the desk.
	var shrink=.408 if size.y<1.21 else .474
	island(Vector2(here.x,here.z),axis,shrink*size.x,shrink*size.z,1,.61)
	footprints+=1

func visit(parent,world: Transform3D):
	for n in parent.get_children():
		if not n is Node3D or not n.visible or n.name=="Walls": continue
		if n.name.begins_with("Door_") or n.name.begins_with("Supply_"): continue
		var frame=world*n.transform
		if n is MeshInstance3D: prop(n,frame)
		visit(n,frame)

func bake() -> bool:
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): return false
	var floor07=load("res://scenes/floor_07.tscn").instantiate()
	var map=floor07.registry.layout_data
	plate=Image.create_empty(N,N,false,Image.FORMAT_RGB8)
	plate.fill(Color.WHITE)
	for wall in map.wall_segments:
		var delta=wall.b-wall.a
		if delta.length()<.06: continue
		island((wall.a+wall.b)*.5,delta.normalized(),delta.length()*.5,.11,0,1.82)
	for door in map.portals:
		island(Vector2(door.pos.x,door.pos.z),door.normal.orthogonal(),1.81 if door.key=="door_entry" else 1.02,.21,2,1.45)
	visit(floor07.get_node("Areas"),Transform3D.IDENTITY)
	print("NIGHT_WARD ",map.wall_segments.size()," wall runs · ",map.portals.size()," portals · ",footprints," footprints")
	floor07.free()
	plate.generate_mipmaps()
	var texture=ImageTexture.create_from_image(plate)
	return ResourceSaver.save(texture,output.path_join("border.res"),ResourceSaver.FLAG_COMPRESS)==OK

func _initialize():
	quit(0 if bake() else 1)
