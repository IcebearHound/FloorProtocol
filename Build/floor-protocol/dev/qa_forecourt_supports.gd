extends "./qa_forecourt_yard.gd"
## Daylight B02. Compare the AM dairy views and AB walking views on the
## same installed pumps, barriers and transverse joints. No vehicle route.
const Trim=preload("res://scripts/campaign/forecourt_islands.gd")
var life
var barriers: StaticBody3D
var probes=0
var peak=0.

func contact(part: MeshInstance3D,mesh: TriangleMesh,at: Vector3):
	# Ray the underside of the new visible foot, then the actual island
	# under it. A hit on the enclosing service barrier is not concrete.
	var sole=mesh.intersect_segment(at-Vector3.UP*.03,at+Vector3.UP*.07)
	var pin=part.to_global(at)
	var space=game.local_player.get_world_3d().direct_space_state
	var slab=space.intersect_ray(PhysicsRayQueryParameters3D.create(pin+Vector3.UP*.071,pin-Vector3.UP*.07,1,[barriers.get_rid()]))
	var cover=space.intersect_ray(PhysicsRayQueryParameters3D.create(pin+Vector3.UP*1.38,pin+Vector3.UP*.03,1))
	var gap=part.to_global(sole.position).y-slab.position.y if not sole.is_empty() and not slab.is_empty() else INF
	var ok=absf(gap)<.002 and slab.normal.y>.98 and absf(slab.position.y-c.ORIGIN.y-Trim.HIGH)<.002
	if not ok: print("SERVICE_MISS ",part.name," at=",at," foot=",sole," slab=",slab," gap=",gap)
	check(ok,str(part.name)+" visible support within 2 mm of the crown "+str(at))
	check(cover.get("collider")==barriers,str(part.name)+" original barrier covers "+str(at))
	peak=maxf(peak,absf(gap))
	probes+=1

func inspect_apron():
	life=c.five_day.fuel.stage.life
	var apron=c.five_day.fuel.stage.get_node("PublicApron")
	barriers=apron.get_node("BayRails")
	var kit=life.get_node("ServiceKit01")
	var twin=life.get_node("ServiceKit02")
	var faces=kit.mesh.get_faces()
	var geometry=TriangleMesh.new()
	geometry.create_from_faces(faces)
	var count=kit.mesh.get_surface_count()
	var triangles=roundi(faces.size()/3.)
	check(kit.mesh==twin.mesh and count<=4 and triangles<=4000,"one shared service mesh under four finishes and 4k triangles")
	for part in [kit,twin]:
		check(part.is_visible_in_tree() and part.get_child_count()==0 and part.visibility_range_end==49.,
			str(part.name)+" ranged, without new lights or bodies")
		contact(part,geometry,Vector3(.087,0,.608))
		contact(part,geometry,Vector3(-.172,0,-.607))
		for end in [-2.296,2.296]:
			for x in [-.749,.749]: contact(part,geometry,Vector3(x+.018,0,end+.033))
	# Black pail collar, bin plinth and cylinder cups share the same
	# geometry on both islands. Sample inside, away from cap diagonals.
	for z in [-.566,-.772]:
		var top=geometry.intersect_segment(Vector3(.232,.69,z+.008),Vector3(.232,.58,z+.008))
		check(not top.is_empty() and absf(top.position.y-.649)<.001,"extinguisher retained by cup "+str(z))
	var trim=apron.get_node("IslandShoes")
	var coat=trim.get_active_material(1)
	check(trim.mesh.get_surface_count()==2 and trim.visibility_range_end==38. and coat.shader==preload("res://shaders/forecourt_islands.gdshader")
		and apron.get_node("ApronRunoff").material_override.shader==preload("res://shaders/forecourt_runoff.gdshader"),
		"existing two island surfaces and wet pass")
	var shoes=life.milk.cart.get_node("ShoeContact")
	check(shoes.multimesh.instance_count==7 and shoes.material_override.get_shader_parameter("fitted_base")
		and shoes.visibility_range_end<=12.,"sole receivers in the original single batch")
	print("SERVICE_FEET n=",probes," peak_mm=",peak*1000.," surfaces_each=",count," triangles_each=",triangles,
		" delta_surfaces_pair=",2*(count-5)," delta_triangles_pair=",2*(triangles-2448))

func photograph(at: Vector3,toward: Vector3,label: String):
	if label=="milk-count": life.milk.present(3.41,false)
	if label=="milk-return":
		life.milk.present(7.99,false)
		at.y=.33
	if label=="service-edge": at.y=.28
	await super.photograph(at,toward,label)
	print("SERVICE_VIEW ",label," visible_draws=",view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))

func views() -> Array:
	return [
		["milk-count",Vector3(-123.88,0,33.48),Vector3(-123.015,.946,33.932)],
		["milk-return",Vector3(-124.39,0,34.76),Vector3(-122.94,.5,34.19)],
		["islands-entry",Vector3(-113.81,0,48.03),Vector3(-113.01,1.41,35.18)],
		["islands-east",Vector3(-102.46,0,31.97),Vector3(-105.91,.73,31.24)],
		["service-edge",Vector3(-104.49,0,33.89),Vector3(-105.94,.532,33.635)],
		["islands-push",Vector3(-110.,0,30.42),Vector3(-108.87,.93,26.18)],
		["islands-call",Vector3(Sheet.CALL.x,0,Sheet.APPROACH.z),Sheet.CALL+Vector3.UP*1.53]
	]
