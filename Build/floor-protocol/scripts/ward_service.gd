extends "res://scripts/campaign/casting_surface.gd"
## Overhead, flush and recessed work only. All passages and the camera
## path over the valves belong to the existing interaction scene.
const ROOT="res://assets/cast_detail/night_ward/"
const RUNS=["pump_room","power_house","backbone","crossover","east","east_drain","west","west_drain"]
const PRINT=preload("res://shaders/ward_bill.gdshader")
const LAYOUT={
	"roster":[Vector3(-3.025,1.805,11.094),0.,.902],
	"survey":[Vector3(3.012,1.845,11.094),0.,1.073],
	"return":[Vector3(.094,1.813,-54.12),PI*.5,.897],
}
const EDGE=Color("514c3b")

func sheet(where: Node3D,key: String,world):
	var place=LAYOUT[key]
	var plane=Node3D.new()
	plane.name=key.to_pascal_case()
	plane.position=place[0]; plane.rotation.y=place[1]
	where.add_child(plane)
	var width=place[2]
	var size=Vector2(width,width*1440./1024.)
	var mount_size=Vector3(size.x+.087,size.y+.087,.039)
	casting(Vector3(0,0,.018),mount_size,.017,ZINC,EDGE)
	for d in [-1.,1.]:
		box(Vector3(d*(size.x*.5+.005),0,.043),Vector3(.012,size.y+.015,.015),Color.WHITE,COPPER)
		box(Vector3(0,d*(size.y*.5+.005),.043),Vector3(size.x,.012,.015),Color.WHITE,COPPER)
		for e in [-1.,1.]:
			stud(Vector3(d*(size.x*.5+.028),e*(size.y*.5+.028),.035),.715)
	mount(plane,"Backboard",1,19.)
	var panel=MeshInstance3D.new()
	panel.name="Bulletin"
	var face=QuadMesh.new(); face.size=size
	var paper=ShaderMaterial.new()
	paper.shader=PRINT
	var run: Texture2D
	match key:
		"roster": run=preload("res://assets/safe07/printing/visitor.png")
		"return": run=preload("res://assets/safe07/printing/shutdown.png")
		"survey":
			run=preload("res://scripts/campaign/safe07_wall_plan.gd").issue(plane,world,place[0])
	paper.set_shader_parameter("print_run",run)
	paper.set_shader_parameter("damp",preload("res://assets/cast_detail/night_ward/wick.res"))
	paper.set_shader_parameter("tooth",preload("res://assets/library/residential_surfaces/Concrete033_2K_Normal.jpg"))
	paper.set_shader_parameter("peering",key=="roster")
	panel.position=Vector3.BACK*.041
	panel.mesh=face; panel.material_override=paper
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.visibility_range_end=19.
	plane.add_child(panel)

static func part(parent: Node3D,key: String,distance: float) -> MeshInstance3D:
	var shell=MeshInstance3D.new()
	shell.name=key.to_pascal_case()
	shell.mesh=load(ROOT+key+".res")
	shell.visibility_range_end=distance
	parent.add_child(shell)
	return shell

# Make space around the clerk's new nameplate, but only reposition the
# unmodified sign. A relocated sign in an edited scene keeps its location.
static func clearance(map: Node3D):
	var props=map.get_node_or_null("Areas/reception/Props")
	if not props: return
	var old=Vector3(-6.5,2.22,2.16)
	for node in props.get_children():
		if node is MeshInstance3D and node.global_position.distance_to(old)<.002:
			node.global_position.x-=1.09
	for signboard in map.find_children("*","Label3D",true,false):
		if signboard.global_position.distance_to(old)<.225: signboard.global_position.x-=1.09

static func fit(map: Node3D,world):
	var where=Node3D.new()
	where.name="WardService"
	map.add_child(where)
	clearance(map)
	var relay=preload("res://scripts/ward_telegraph.gd").new()
	relay.name="Telegraph"
	where.add_child(relay)
	relay.fit(world.game)
	part(where,"registration",21.)
	var escapement=preload("res://scripts/ward_escapement.gd").new()
	escapement.name="Countdown"
	where.add_child(escapement)
	escapement.fit(world.game)
	for run in RUNS: part(where,run,24.)
	for key in LAYOUT: new().sheet(where,key,world)
