extends RefCounted
## The same five courses from the 101 landing, measured on A01's finished
## wall planes. Walk each run left to right as seen from the room. Only the
## trim has geometry: the shader cuts the individual 190 mm squares.
const Plan=preload("res://scripts/campaign/huaiyin_apartment.gd")
const STONE=preload("res://shaders/landing_stone.gdshader")
const OXIDE=preload("res://assets/fieldwork/old_zinc.png")
const TILE=.19
# Outward runs around the actual L, starting at the front corner.
const CORNERS=[
	Vector2(-10.5,13.5),Vector2(10.5,13.5),Vector2(10.5,-13.5),
	Vector2(-1.5,-13.5),Vector2(-1.5,-4.5),Vector2(-10.5,-4.5)
]
# Height above datum / projection from the masonry. Clear the baked 14 mm
# skirting, including its end returns. The last bevel dies into the plaster.
const PROFILE=[
	Vector2(-.003,.024),Vector2(.091,.024),Vector2(.1,.027),
	Vector2(.116,.027),Vector2(.123,.021),Vector2(.667,.021),
	Vector2(.675,.026),Vector2(.685,.026),Vector2(.693,.021),
	Vector2(1.047,.021),Vector2(1.053,.029),Vector2(1.066,.029),
	Vector2(1.073,.022),Vector2(1.075,-.001)
]
static var glaze: ShaderMaterial
var ribbon=SurfaceTool.new()
var count=0
var seed=0
var level=0

func _init(storey:=0):
	level=storey
	seed=storey*97
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)

# Geometry can be drawn without touching a shader, mesh RID or live node.
# Assign the shared finish only on the main thread, for every mounting path.
static func wall_glaze() -> ShaderMaterial:
	if not glaze:
		glaze=ShaderMaterial.new()
		glaze.shader=preload("res://shaders/apartment_glaze.gdshader")
		glaze.set_shader_parameter("porcelain",preload("res://assets/fieldwork/jade_porcelain.png"))
		glaze.set_shader_parameter("oxide",OXIDE)
	return glaze

func run(x: float,z: float,ex: float,ez: float,y:=0.,rise:=0.,cut: float=-.003,returns:=Vector2.ONE):
	var a=Vector3(x,y,z)
	var along=Vector3(ex-x,0,ez-z)
	var length=along.length()
	var right=along/length
	var out=right.cross(Vector3.UP)
	# Equal cuts on the ends, never stretched squares on the little returns.
	var start=(ceilf(length/TILE)-length/TILE)*.5
	seed+=1
	# A positive cut sits on a counter or window head, measured at
	# the high end of the run. Keep that bottom edge horizontal.
	var prev=Vector2(cut,.021 if cut>0. else PROFILE[0].y)
	for point in PROFILE:
		if point.x<=cut: continue
		var step=point-prev
		var normal=(out*step.x+(right*rise/length-Vector3.UP)*step.y).normalized()
		for row in [prev,point]:
			for end in 2:
				# Mitre exposed outside corners at each moulding's depth.
				# A landing that continues into a slope needs a square end.
				var t=-row.y*returns.x if end==0 else length+row.y*returns.y
				if cut>0. and rise>0. and end==0:
					t=maxf(t,length*(1.-(row.x-cut)/rise))
				var climb=rise*t/length
				ribbon.set_normal(normal)
				ribbon.set_uv(Vector2(start+t/TILE,row.x))
				ribbon.set_uv2(Vector2(row.x+climb,seed))
				ribbon.add_vertex(a+right*t+out*row.y+Vector3.UP*(climb+row.x))
		for i in [0,2,3]: ribbon.add_index(count+i)
		if not (cut>0. and rise>0. and prev.x==cut):
			for i in [0,3,1]: ribbon.add_index(count+i)
		count+=4
		prev=point

func mount(parent: Node3D,title: String,base:=0.) -> MeshInstance3D:
	return mount_arrays(parent,title,ribbon.commit_to_arrays(),base)

static func mount_arrays(parent: Node3D,title: String,arrays: Array,base: float) -> MeshInstance3D:
	var porcelain=ArrayMesh.new()
	porcelain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	porcelain.surface_set_material(0,wall_glaze())
	var wall=MeshInstance3D.new()
	wall.name=title
	wall.mesh=porcelain
	wall.position.y=base
	# These are thin opaque linings over existing shadow-casting walls.
	wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wall)
	return wall

func perimeter():
	run(-10.27,13.27,-10.27,-4.27)
	run(-10.27,-4.27,-1.27,-4.27)
	run(-1.27,-7.05,-1.27,-13.27)
	run(-1.27,-13.27,10.27,-13.27)
	# Leave the stair void to the climbing runs, not phantom floor strips.
	run(10.27,-13.27,10.27,-5.98)
	run(10.27,-5.90 if level==0 else .35,10.27,13.27,0.,0.,-.003,Vector2(0,1))
	if level==0:
		run(10.27,13.27,7.50,13.27)
		run(4.50,13.27,-10.27,13.27)
		# Tiled plinth along the public face and right into the two reveals.
		run(-10.50,13.50,4.58,13.50)
		run(7.61,13.50,10.50,13.50)
		for i in range(1,CORNERS.size()):
			var a=CORNERS[i]; var b=CORNERS[(i+1)%CORNERS.size()]
			run(a.x,a.y,b.x,b.y)
		run(4.50,13.5,4.50,13.27)
		run(7.50,13.27,7.50,13.50)
	else:
		run(10.27,13.27,-10.27,13.27)

func apartments():
	# Both sides of the shared front walls. Stop under the door casings;
	# 104/204 open immediately behind the east cheek of the lift.
	for i in 4:
		var room: Rect2=Plan.ROOMS[i]
		var door=Plan.entry(i,level)
		var x=room.position.x; var z=room.position.y
		var ex=room.end.x; var ez=room.end.y
		if i<2:
			if i==0:
				run(-1.92,Plan.entry(1,level).z-.83,-1.92,door.z+.83)
				run(-1.92,door.z-.83,-1.92,-2.99)
			else:
				run(-1.92,13.27,-1.92,door.z+.83)
			# The rear end of the lift's pocket wall projects a further
			# 20 mm into the x01 bathroom behind the shower.
			var jamb=-2.1 if i==0 else -2.08
			run(jamb,z,jamb,door.z-.83)
			run(-2.08,door.z+.83,-2.08,ez)
			if i==0:
				run(-2.08,ez-.08,-10.27,ez-.08)
				run(-10.27,ez+.08,-2.08,ez+.08)
		elif i==2:
			run(x-.08,z-.08,x-.08,door.z-.83)
			run(x-.08,door.z+.83,x-.08,ez+.08)
			run(x+.08,door.z-.83,x+.08,z+.08)
			run(x+.08,ez-.08,x+.08,door.z+.83)
			run(10.27,z-.08,x-.08,z-.08)
			run(x+.08,z+.08,10.27,z+.08)
			run(10.27,ez-.08,x+.08,ez-.08)
			run(x-.08,ez+.08,10.27,ez+.08)
		else:
			run(door.x+.83,ez+.08,6.49,ez+.08)
			run(door.x-.83,ez-.08,-1.27,ez-.08)
			run(10.27,ez-.08,door.x+.83,ez-.08)
		if not Plan.occupied(level,i): continue
		# Return the ceramic round the exposed ends of the sleeping and
		# bathroom partitions. Neither the sliding screen nor the gap is tiled.
		var head=x+3.2
		var start=-10.27 if i<2 else x+.08
		var wall=z+[2.95,3.15,2.82][i]
		run(head,wall-.095,start,wall-.095)
		run(start,wall+.095,head,wall+.095)
		run(head,wall+.095,head,wall-.095)
		var side=ex-2.8
		var bath=z+2.6
		run(side-.06,z,side-.06,bath)
		run(side-.06,bath,side+.06,bath)
		run(side+.06,bath,side+.06,z)
		run(ex-1.50,bath+.06,ex,bath+.06)
		run(ex,bath-.06,ex-1.50,bath-.06)
		run(ex-1.50,bath-.06,ex-1.50,bath+.06)

func core():
	# Actual elevator frame is wider than the clear opening. The horizontal
	# bands terminate on steel, not on either moving leaf or call button.
	run(-1.92 if level<2 else -2.10,-2.99,.18,-2.99)
	run(2.42,-2.99,3.90,-2.99)
	run(3.90,-2.99,3.90,-6.97 if level<2 else -7.05)
	run(6.49,-6.97,6.49,.30)
	run(6.49,.30,6.65,.30)
	if level>=2:
		run(-2.1,-3.21,-2.1,-2.99)
		run(-1.3,-3.21,-2.1,-3.21)
		run(-1.3,-4.27,-1.3,-3.21)
		run(3.90,-7.05,-1.27,-7.05)
		run(10.27,-6.98,6.49,-6.98)
	if level==Plan.FLOORS-1:
		run(6.65,.3,6.65,-1.70)
		return
	# Two rises of two metres and one level half landing. On the return
	# flight the first two window openings intersect the band. Stop at
	# their jambs and resume above the next head; never glaze over glass.
	run(6.65,.30,6.65,-4.15,0.,2.,-.003,Vector2(1,0))
	run(6.65,-4.15,6.65,-5.90,2.,0.,-.003,Vector2(0,1))
	run(6.65,-5.90,10.27,-5.90,2.)
	run(10.27,-5.30,10.27,-4.15,2.,0.,-.003,Vector2.ZERO)
	# At z=-3 the band crosses the window diagonally. Carry the cap and
	# the triangular cut tiles over the lintel, leaving the glass clear.
	for ends in [Vector2(-4.15,-3.68),Vector2(-3.68,-2.32),Vector2(-2.32,.35)]:
		var climb=(ends.y-ends.x)*2./4.5
		var base=2.+(ends.x+4.15)*2./4.5
		var cut=3.28-base-climb if ends.x< -3. and ends.y> -3. else -.003
		run(10.27,ends.x,10.27,ends.y,base,climb,cut,Vector2.ZERO)

static func splashback(unit: Node3D,at: Vector3,index: int):
	var b=new()
	var z=at.z+(.43 if index==1 else .395)
	var y=1.135 if index==1 else 1.53
	b.run(at.x+1.965,z,at.x-.447,z,at.y+y-1.075,0.,1.075-y+.848)
	b.mount(unit,"PorcelainApron")

static func night_shift(booth: Node3D):
	var b=new(6)
	for s in [-1.,1.]:
		b.run(.954*s-.107,.061,.954*s+.107,.061)
		b.run(1.079*s,-.81+.871*s,1.079*s,-.81-.871*s)
	b.run(1.079,-1.706,-1.079,-1.706)
	b.mount(booth,"DutySkirt")

static func stone(block: Node3D,paving:=false,tread:=false) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=STONE
	mat.set_shader_parameter("mineral",preload("res://assets/library/residential_surfaces/Concrete033_2K_Color.jpg"))
	mat.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
	mat.set_shader_parameter("oxide",OXIDE)
	mat.set_shader_parameter("paving",paving)
	mat.set_shader_parameter("tread",tread)
	mat.set_shader_parameter("block_from_world",block.global_transform.affine_inverse())
	return mat

static func coat(parent: Node3D,materials: Array):
	# After preparation a wall may be a BoxMesh, an instance in RenderBatches,
	# or a world-space SurfaceBatch. Reface only the original finishes, never
	# change the shared source material or re-enable its hidden source boxes.
	for mesh in parent.find_children("*","MeshInstance3D",true,false):
		if not mesh.visible or not mesh.mesh or mesh.mesh.get_surface_count()!=1: continue
		var mat=mesh.get_active_material(0)
		if mat is ShaderMaterial:
			if mat.shader==preload("res://assets/materials/apartment_terrazzo.gdshader"):
				mesh.material_override=materials[0]
		elif mat is StandardMaterial3D:
			if mat.albedo_texture==preload("res://assets/textures/plaster.jpg"):
				mesh.material_override=materials[1]
			elif not mat.albedo_texture:
				var color=mat.albedo_color
				if color.is_equal_approx(Color("92978f")):
					mesh.material_override=materials[2]
				elif color.is_equal_approx(Color("7c8c86")) or color.is_equal_approx(Color("4e5d59")):
					# These are the two decorative boxes of the previous skirting.
					# Neither the wall nor its collider uses either material.
					mesh.hide()

static func draw_storey(index: int) -> Array:
	var b=new(index)
	b.perimeter()
	b.core()
	if index<2: b.apartments()
	return b.ribbon.commit_to_arrays()

static func draw_storeys() -> Dictionary:
	var drawings={}
	for i in Plan.FLOORS: drawings[i]=draw_storey(i)
	return drawings

static func floor_finish(floor_node: Node3D,index: int,materials: Array,arrays: Array=[]):
	coat(floor_node,materials)
	if arrays.is_empty(): arrays=draw_storey(index)
	mount_arrays(floor_node,"Porcelain",arrays,index*Plan.STOREY)

static func steps(block: Node3D,lift: Node3D,drawings: Dictionary={}) -> Array:
	var remaining={}
	for i in Plan.FLOORS:
		var floor_node=block.get_node("Floor"+str(i+1))
		if not floor_node.has_node("Porcelain"): remaining[i]=floor_node
	if remaining.is_empty(): return []
	var materials=[stone(block,true),stone(block),stone(block,true,true)]
	var jobs=[]
	for group in [block.get_node_or_null("RenderBatches"),block.get_node_or_null("SurfaceBatches"),lift]:
		if group: jobs.append(coat.bind(group,materials))
	for i in remaining:
		jobs.append(floor_finish.bind(remaining[i],i,materials,drawings.get(i,[])))
	return jobs
