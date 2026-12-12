extends RefCounted
## Keep the stop, pedestrian waiting area and emergency curb lane separate.
const SHELTER="res://scenes/neighborhood/bus_shelter_variant.scn"
const NAVIGATION="res://assets/huaiyin-v6-navigation-bus-stop.res"
const Landscape=preload("res://scripts/campaign/huaiyin_landscape.gd")
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("bus_stop_revision"): return
	var stop=map.get_node("BoardingStop"); var before=stop.position
	stop.position=Vector3(21,.15,63.5)
	stop.get_node("BusShelter").free()
	var shelter=load(SHELTER).instantiate(); shelter.name="BusShelter"; stop.add_child(shelter)
	var nameplate=StandardMaterial3D.new(); nameplate.albedo_color=Color("304c49"); nameplate.roughness=.8
	var board=MeshInstance3D.new(); board.name="StationNameplate"; var face=BoxMesh.new(); face.size=Vector3(2.35,.58,.06); face.material=nameplate; board.mesh=face; board.position=Vector3(.35,2.63,-.90); stop.add_child(board)
	var label: Label3D=stop.find_children("*","Label3D",true,false)[0]
	label.name="StationName"; label.text="槐荫里站\n应急集合点"; label.position=Vector3(.35,2.63,-.936); label.rotation=Vector3(0,PI,0)
	label.billboard=BaseMaterial3D.BILLBOARD_DISABLED; label.double_sided=false; label.shaded=true; label.no_depth_test=false
	label.font_size=36; label.pixel_size=.006; label.outline_size=0; label.modulate=Color("e9e2ce")
	var target=stop.get_node("Transport"); target.position=Vector3(.35,1.2,-1.10); target.set_meta("approach",Vector3(.35,.04,-2.0))
	target.set_meta("title","槐荫里站 / 全队集合转运")
	for i in 3: stop.get_node("Vehicle"+str(i)).position=Vector3(7+i*7-stop.position.x,-.15,-5.3)
	for i in 6: stop.get_node("Resident"+str(i)).position=Vector3(3.1+(i%3)*.8,.04,-.5-floorf(i/3.0)*.9)
	for i in 8: stop.get_node("Player"+str(i)).position=Vector3(-1.8+(i%4)*1.2,.04,-3.0+floorf(i/4.0)*.9)
	# The two existing sidewalk slabs leave a narrow 31cm-deep seam. Bridge
	# only the actual gap, matching their top and material without coplanar faces.
	var front=map.get_node("Ground/Sidewalks/SIDEWALK_11/ContinuousPaving")
	var rear=map.get_node("Ground/Walkways/PATH_10/ContinuousPaving")
	var a=Frame.relative(map,front)*front.mesh.get_aabb(); var b=Frame.relative(map,rear)*rear.mesh.get_aabb()
	var gap=Rect2(stop.position.x-4,a.end.z,11,b.position.z-a.end.z)
	assert(gap.size.y>0 and gap.size.y<.1)
	Landscape.slab(map.get_node("Ground"),"BusStopPavingJoin",gap,front.get_active_material(0),a.end.y)
	map.set_meta("bus_stop_revision",1)
	map.set_meta("bus_stop_refinement",{"old_position":before,"position":stop.position,"asset":shelter.get_meta("source_asset"),"size":shelter.get_meta("authored_size"),"paving_gap":gap})
static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var region=map.get_node_or_null("Navigation")
	if region and ResourceLoader.exists(NAVIGATION): region.navigation_mesh=load(NAVIGATION)
