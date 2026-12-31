extends "res://scripts/campaign/field_hardware.gd"
## B10, in map metres. The standing surface is the actual station mesh, not
## a second deck: the inlay, grout and footprints all cross the bay joints.
const Mason=preload("res://scripts/campaign/station_masonry.gd")
const Signs=preload("res://scripts/campaign/station_signs.gd")
const Screens=preload("res://scripts/campaign/station_screens.gd")
const Lightboxes=preload("res://scripts/campaign/station_lightboxes.gd")
const FLOOR=-10.07639
const AISLE=-75.05
const COUNTER=Vector3(19.68,FLOOR,-71.95)
var deck: ShaderMaterial
var lining: ShaderMaterial
var soffit: ShaderMaterial
var shutter: MeshInstance3D
var shutter_body: StaticBody3D
var previous=[]
var lettering=[]
var upper_return={}
var infill: MeshInstance3D
var infill_home: Vector3
var screens: Screens.Pair
var adverts: Lightboxes.Reel

func install(c,station: Node3D,enclosure: Node3D,portal: MeshInstance3D):
	name="HuaiyinTerminus"
	deck=ShaderMaterial.new()
	deck.shader=preload("res://shaders/yellow_line.gdshader")
	deck.resource_name="Tiles"
	deck.set_shader_parameter("site_origin",c.ORIGIN)
	deck.set_shader_parameter("desk",Vector2(COUNTER.x,COUNTER.z))
	deck.set_shader_parameter("aisle",AISLE)
	var wash=preload("res://assets/fieldwork/rain_limewash.png")
	deck.set_shader_parameter("wear",wash)
	deck.set_shader_parameter("stone",preload("res://assets/fieldwork/huaiyin_aggregate.png"))
	lining=ShaderMaterial.new()
	lining.shader=preload("res://shaders/station_enamel.gdshader")
	lining.resource_name="tile_tile"
	lining.set_shader_parameter("site_origin",c.ORIGIN)
	lining.set_shader_parameter("wear",wash)
	lining.set_shader_parameter("porcelain",preload("res://assets/fieldwork/jade_porcelain.png"))
	soffit=lining.duplicate()
	soffit.resource_name="ConcreteBare"
	soffit.set_shader_parameter("ceiling",true)
	upper_return=preload("res://scripts/campaign/huaiyin_underground_grades.gd").fit_upper_return(c.map,enclosure.get_node("StairSideWall"))
	for key in ["St","St_01","St_03","Stairs","Stairs_01","Column","Estruc_001"]:
		finish(station.get_node(key))
	finish(portal)
	# Include cut panels from the prepared map, not just the named parts
	# of the original shell. An unlabelled stair cheek survives the cuts.
	for part in enclosure.get_children():
		if part is MeshInstance3D and part.name not in ["MaintenanceLanding","TunnelServiceLedge","ServiceToPlatformGrade"]:
			finish(part)
	for key in ["ServiceToPlatformGrade","TunnelServiceLedge","MaintenanceLanding"]:
		finish(enclosure.get_node(key),deck)
	var study=c.map.get_node("Underground/MetroLayoutStudy")
	if study.has_node("ConcourseSign"): refit_packed_landing(study)
	# Decommission the old floating work lamps above the new circuits.
	for x in [28,44,60]:
		for suffix in ["","Fixture"]:
			var part=study.get_node_or_null("PlatformLamp"+str(x)+suffix)
			if part:
				lettering.append([part,part.visible])
				part.hide()
	# The discarded connector was sealed in the middle of the service
	# walk. Seat its solid closure in the actual cut, flush with the liner.
	infill=study.get_node("RetiredTrackSidePortalInfill")
	infill_home=infill.position
	infill.position.z=-78.13
	for key in ["ServiceGallery","StairApproach","ServiceLanding"]:
		for part in study.get_node(key).get_children():
			if not part is MeshInstance3D: continue
			match str(part.name):
				"Floor": finish(part,deck)
				"Roof": finish(part,soffit)
				_: finish(part,lining)
	var jamb=study.get_node("SewerPortalJamb").get_active_material(0)
	for part in study.get_children():
		if not part is MeshInstance3D: continue
		var key=str(part.name)
		if key in ["PlatformBed","SewerPortalThreshold"] or key.begins_with("ServiceStep"): finish(part,deck)
		elif key=="SewerPortalLintel" or key.begins_with("ServiceStairRoof"): finish(part,soffit)
		elif key in ["GalleryWestEnd","ServiceReturn"] or key.begins_with("ServiceStairWall"): finish(part,lining)
		# The two portal jambs share a source name; the second name is
		# assigned by the engine and changes when the map is packed.
		elif part.get_active_material(0)==jamb and absf(c.map.to_local(part.global_position).z+55.5)<1.6: finish(part,lining)
	shutter=Mason.structure(self)
	shutter_body=solid(self,"ShutterStop",Mason.GATE,Vector3(.185,4.704,8.492))
	concourse()
	directories(study)
	luminaires()
	adverts=Lightboxes.install(self,station)

func fit_doors(axis: float):
	deck.set_shader_parameter("turn",axis)
	deck.set_shader_parameter("door_pitch",Screens.PITCH)
	screens=Screens.install(self,axis)

func finish(part: MeshInstance3D,force: Material=null):
	for k in part.mesh.get_surface_count():
		var source=part.get_active_material(k)
		if not source: continue
		var chosen=force
		if not chosen:
			match source.resource_name:
				"Tiles","TactilePaving": chosen=deck
				"tile_tile","metal_02": chosen=lining
				"ConcreteBare": chosen=soffit
				_: continue
		if part.material_override:
			previous.append([part,-1,part.material_override])
			part.material_override=chosen
			return
		previous.append([part,k,part.get_surface_override_material(k)])
		part.set_surface_override_material(k,chosen)

func restore():
	for row in previous:
		if not is_instance_valid(row[0]): continue
		if row[1]<0: row[0].material_override=row[2]
		else: row[0].set_surface_override_material(row[1],row[2])
	previous.clear()
	if is_instance_valid(upper_return.get("wall")): upper_return.wall.mesh=upper_return.mesh
	if is_instance_valid(upper_return.get("collider")): upper_return.collider.shape=upper_return.shape
	upper_return.clear()
	if is_instance_valid(infill): infill.position=infill_home
	infill=null
	for row in lettering:
		if is_instance_valid(row[0]): row[0].visible=row[1]
	lettering.clear()

func gate(open: bool,dawn: bool):
	shutter.visible=not open
	shutter_body.collision_layer=0 if open else 1
	deck.set_shader_parameter("staffed",float(dawn))
	deck.set_shader_parameter("inspection",open and not dawn)

# The previous aisle went through the new booth. Rescue old feet or a dropped
# case at the public side only. A train, another floor or a held case is untouched.
static func clear_window(p: Vector3) -> Vector3:
	var d=p-COUNTER
	if d.y< -.55 or d.y>2.5: return p
	if p.x>=Screens.EAST and p.x<=Screens.WEST and absf(p.z-Screens.EDGE)<.42:
		p.z=Screens.EDGE+.75
	if absf(d.x)<3.04 and d.z>-.58 and d.z<1.92:
		p.z=COUNTER.z-1.34
	elif p.x>22.857 and p.x<24.98 and p.z> -72.077 and p.z< -70.09:
		p.z=-72.5
	elif absf(p.x-26.87)<1.77 and p.z> -71.466 and p.z< -70.09:
		p.z=-71.934
	return p

static func solid(parent: Node3D,key: String,at: Vector3,size: Vector3) -> StaticBody3D:
	var body=StaticBody3D.new()
	parent.add_child(body); body.name=key; body.position=at
	var collision=CollisionShape3D.new()
	body.add_child(collision); collision.shape=BoxShape3D.new()
	collision.shape.size=size
	return body

static func service_window(parent: Node3D) -> StaticBody3D:
	preload("res://scripts/campaign/station_office.gd").install(parent)
	# One low sill, not a wall between the players' eyes and the personnel.
	var body=solid(parent,"ServiceSill",Vector3(0,.386,-.793),Vector3(5.30,.772,1.888))
	for side in [-1,1]:
		var jamb=CollisionShape3D.new()
		body.add_child(jamb); jamb.shape=BoxShape3D.new()
		jamb.shape.size=Vector3(.622,3.84,1.919)
		jamb.position=Vector3(2.342*side,2.306,0)
	return body

static func waiting_area(parent: Node3D) -> Array:
	var seat=Mason.new()
	seat.waiting_area()
	seat.mount(parent,"WaitingBay",1,0.)
	return [solid(parent,"WaitingSeats",Vector3(26.87,FLOOR+.33,-70.775),Vector3(2.876,.66,.69)),
		solid(parent,"VendorAccess",Vector3(23.914,FLOOR+1.143,-70.637),Vector3(1.475,2.286,.875))]

func concourse():
	# Nothing in the stair throat. The lower landing is framed by a full
	# depth tiled portal and a flush exit band, visible on the return.
	Signs.fit(self,Signs.EXIT_A,Vector3(11.723,-6.954,-73.614),Vector2(4.328,.782),PI*.5)
	Signs.fit(self,Signs.ARRIVAL,Vector3(11.063,-6.954,-73.614),Vector2(4.328,.782),-PI*.5)
	Signs.fit(self,Signs.KEEP_OUT,Vector3(8.822,-8.092,-77.167),Vector2(1.642,.351),PI)
	Signs.fit(self,Signs.MAINTENANCE,Vector3(6.606,FLOOR+1.867,-77.894),Vector2(.858,.227),PI*.5)
	for x in [13.97,26.52]:
		var lamp=light(self,Vector3(x,-7.46,-71.519),Color("edbb85"),.41,3.96)
		lamp.omni_attenuation=1.16; lamp.light_specular=.29
	# The return closes the east end of the platform screen line.
	solid(self,"EastAbutment",Vector3(6.27,-8.26,-77.99),Vector3(.42,6.16,1.998))

# Pre-fitted maps skip the source layout builder. Both hangers were
# siblings of the housing, one with a generated name. Match the sockets
# before moving the housing, including the trim attached by street dressing.
func refit_packed_landing(study: Node3D):
	const Metro=preload("res://scripts/campaign/huaiyin_metro_layout.gd")
	Metro.seat_landing(study)
	var panel=study.get_node("ConcourseSignPanel")
	for part in study.get_children():
		if not part is MeshInstance3D: continue
		var offset=part.position-panel.position
		if offset.abs().distance_to(Vector3(0,.45,.9))<.001:
			part.position=Metro.PORTAL_SIGN+offset
	panel.position=Metro.PORTAL_SIGN
	study.get_node("ConcourseSign").free()
	Metro.concourse_prints(panel)

func directories(study: Node3D):
	# These two boards may come from a prepared map. Keep the original
	# brackets, back sheets, parent transforms and their lifetimes. Change
	# only the replaceable print, not any guide in the streets above.
	# Street dressing may run later or already be packed into the map.
	# In the latter case replace both the old paint and its blue backlight.
	const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
	var panel=study.get_node("StationSignPanel")
	if panel.material_override: finish(panel,Wayfinding.finish(Wayfinding.METRO))
	Signs.fit(self,Signs.EXIT_STREET,Vector3(-11.,3.25,-60.405),Vector2(1.847,.568),PI)
	for row in [["StationName",Signs.NORTH,Vector2(3.069,.581)],
			["ServiceSign",Signs.ACCESS,Vector2(2.501,.445)]]:
		var legacy=study.get_node(row[0])
		lettering.append([legacy,legacy.visible]); legacy.hide()
		var sign=Signs.fit(self,row[1],Vector3.ZERO,row[2])
		sign.global_transform=legacy.global_transform
		if row[1]==Signs.NORTH: Wayfinding.Street.landmark(sign)
		else: sign.visibility_range_end=75.
	# Returning from the station, read the destination behind each
	# junction instead of looking at the blank back of the inward plate.
	Signs.fit(self,Signs.WALKWAY,Vector3(-4.097,-6.85553,-55.5),Vector2(2.431,.44),-PI*.5)
	# Upstand and sheet fit inside the opposite wall's 187 mm clearance.
	for x in Mason.NAMES:
		Signs.fit(self,Signs.ADJACENT,Vector3(x,-8.065,-83.321),Vector2(5.644,1.707))
	Signs.fit(self,Signs.STAFF_ONLY,Mason.RETURN_END*Mason.RESTRICTED,Vector2(1.154,.466),-PI*.5)
	Signs.fit(self,Signs.HYDRANT,Mason.RETURN_END*Mason.FIRE,Vector2(.535,.219),-PI*.5)
	var spill=light(self,Mason.RETURN_END*Vector3(.551,2.381,.796),Color("e3f5eb"),.76,4.32)
	spill.light_specular=.28
	spill.distance_fade_enabled=true
	spill.distance_fade_begin=18.
	spill.distance_fade_length=5.

func luminaires():
	# Soft spill beneath the fittings. No environment, sun, or exposure
	# changes: the platform can be seen from the street, and vice versa.
	for i in 8:
		var x=13.95+i*7.99
		var service=i in [0,1]
		var a=light(self,Vector3(x,-6.51,-75.88),Color("b6d8d2") if service else Color("71a9aa"),.62 if service else .32,5.65)
		a.omni_attenuation=1.15; a.light_specular=.45
		a.distance_fade_enabled=true; a.distance_fade_begin=30.; a.distance_fade_length=10.
		var b=light(self,Vector3(x,-7.182,-81.84),Color("719899"),.29,4.7)
		b.omni_attenuation=1.08; b.light_specular=.29
		b.distance_fade_enabled=true; b.distance_fade_begin=31.; b.distance_fade_length=10.
	for x in [8.14,69.71]:
		light(self,Vector3(x,-7.81,-77.762),Color("ffb56d"),.62,4.38)
