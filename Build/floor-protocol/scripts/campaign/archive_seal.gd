extends "res://scripts/campaign/field_hardware.gd"
## The viewer and the cover of the folder share a serial. Only an actual
## exposure retracts the restraint, even if the rollers already line up.
const Pair=preload("res://scripts/campaign/double_entry.gd")
const Clearance=preload("res://scripts/campaign/clearance_relief.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const DIALS=[Rect2i(647,1048,187,196),Rect2i(852,1048,187,196),Rect2i(1058,1048,187,196)]
var projection=preload("res://scripts/campaign/archive_projection.gd").new()
var screen: MeshInstance3D
var face: Node3D
var knobs=[]
var roller_band=CollisionShape3D.new()
const ROLLER_Y=-.327
const SIDE=.522
const GATE_HEIGHT=.041
var lamps=[]
var restraint: Node3D
var folder
var bulb: OmniLight3D
var lock_lamp: StandardMaterial3D
var live=false

func disk(root: Node3D,at: Vector3,radius: float,color: Color,depth: float):
	var obj=MeshInstance3D.new()
	var shape=CylinderMesh.new()
	shape.top_radius=radius; shape.bottom_radius=radius; shape.height=depth; shape.radial_segments=24
	obj.mesh=shape
	obj.material_override=palette[color]
	root.add_child(obj); obj.position=at; obj.rotation.x=PI/2.

func build(g):
	add_child(projection); projection.setup()
	var station=g.world.targets[Pair.STATION]
	face=mount(self,station.position,station.area.global_rotation.y)
	# The old square hit area ends just above the new rollers. Add a
	# second shape on the same station so both authority rays see it.
	roller_band.shape=BoxShape3D.new()
	roller_band.shape.size=Vector3(.60,.20,.18)
	roller_band.position=Vector3(0,ROLLER_Y,.115)
	roller_band.disabled=true
	station.area.add_child(roller_band)
	# Extend only the back of the optical gate into its wall recess.
	# Keep the lens and roller planes registered with the picking ray.
	plate(face,Vector3(0,.003,-.018),Vector3(.78,.906,.174),CAST)
	plate(face,Vector3(0,0,.065),Vector3(.74,.866,.035),INK)
	plate(face,Vector3(0,.37,.09),Vector3(.632,.099,.015),Clearance.BLUE)
	plate(face,Vector3(0,.508,.008),Vector3(.064,.209,.049),TRIM)
	Clearance.fit(face,Vector3(0,.58,.033),.278)
	Press.face(face,Vector3(0,.37,.099),Vector2(.632,.099),"records/desk",Rect2i(8,686,1237,187))
	plate(face,Vector3(0,GATE_HEIGHT,.092),Vector3(.548,.548,.03),TRIM)
	screen=MeshInstance3D.new(); face.add_child(screen)
	screen.position=Vector3(0,GATE_HEIGHT,.111)
	var paper=QuadMesh.new(); paper.size=Vector2.ONE*SIDE
	var surface=StandardMaterial3D.new()
	surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_texture=projection.get_texture(); paper.material=surface
	screen.mesh=paper; screen.hide()
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1,1]:
		for tick in 25:
			var y=GATE_HEIGHT+(tick-12)*.021
			plate(face,Vector3(.307*side,y,.093),Vector3(.034 if tick%4==0 else .017,.002,.01),TRIM)
		var mark=plate(face,Vector3(.291*side,GATE_HEIGHT+SIDE*.035,.099),Vector3(.038,.008,.036),WIRE)
		lit(mark,Color("ff7743"))
		for y in [-.381,.38]: disk(face,Vector3(.342*side,y,.092),.013,TRIM,.022)
	for i in 3:
		var x=(i-1)*SIDE/3.
		disk(face,Vector3(x,ROLLER_Y,.095),.069,TRIM,.031)
		var knob=mount(face,Vector3(x,ROLLER_Y,.128))
		knobs.append(knob)
		disk(knob,Vector3.ZERO,.057,CAST,.053)
		plate(knob,Vector3(0,.041,.029),Vector3(.01,.023,.007),PAPER)
		# Keep each number upright as the index mark rotates around it.
		Press.face(face,Vector3(x,ROLLER_Y,.162),Vector2(.045,.047),"records/desk",DIALS[i])
		lamps.append(lit(plate(face,Vector3(x,-.239,.095),Vector3(.13,.014,.03),WIRE),GOLD))
	light(face,Vector3(0,.23,.49),Color("f9eacb"),.42,1.48)
	var desk=mount(self,g.world.labels.archive_box.global_position+Vector3.DOWN*.008,g.world.layout.frames.seal.global_rotation.y)
	plate(desk,Vector3.ZERO,Vector3(.59,.095,.475),CAST)
	plate(desk,Vector3(0,.14,-.072),Vector3(.47,.233,.13),Clearance.BLUE)
	plate(desk,Vector3(0,.182,.014),Vector3(.446,.35,.022),INK).rotation.x=-.53
	restraint=mount(desk,Vector3(0,.267,.012))
	plate(restraint,Vector3.ZERO,Vector3(.442,.053,.039),TRIM)
	plate(restraint,Vector3(.0,0,.022),Vector3(.412,.028,.006),WIRE)
	lock_lamp=lit(plate(desk,Vector3(0,0,.241),Vector3(.262,.021,.011),WIRE),WIRE)
	folder=preload("res://scripts/facility_dossier.gd").new()
	desk.add_child(folder); folder.build(); folder.scale=Vector3.ONE*1.32
	bulb=light(desk,Vector3(.18,.53,.45),Color("ffe8b5"),.7,1.55)
	hide()

func strip(p) -> int:
	# The aim ray hits the volume in front of the panel. Project onto the
	# emulsion itself to select the right wheel from an oblique angle.
	var from=face.to_local(p.camera.global_position)
	var ray=face.global_basis.inverse()*-p.camera.global_basis.z
	if ray.z>=-.001: return -1
	var point=from+ray*((screen.position.z-from.z)/ray.z)
	if point.y<GATE_HEIGHT-SIDE*.5:
		point=from+ray*((knobs[0].position.z-from.z)/ray.z)
		if absf(point.y-ROLLER_Y)>.10: return -1
	elif point.y>GATE_HEIGHT+SIDE*.5: return -1
	if absf(point.x)>SIDE*.5: return -1
	return clampi(floori((point.x/SIDE+.5)*3.),0,2)

func sync(g,delta):
	var s=g.state
	var ready=Pair.active(s)
	visible=ready
	if ready!=live:
		live=ready
		roller_band.disabled=not live
		var wall=g.world.targets[Pair.STATION]
		if live:
			wall.reach=1.95; wall.front=Vector3.LEFT
			g.world.targets.archive.reach=1.9
		else:
			projection.clear()
			wall.erase("reach"); wall.erase("front")
			g.world.targets.archive.erase("reach")
	if not live: return
	var job=s.orders[Pair.LOCK]
	projection.sync(g,job,delta)
	screen.visible=s.power_done and s.reception_done and job.seen
	for i in 3:
		knobs[i].rotation.z=lerp_angle(knobs[i].rotation.z,-job.values[i]*PI/2.,minf(1.,delta*18.))
		var col=Clearance.VFD if job.done or (screen.visible and job.values[i]==job.code[i]) else GOLD if screen.visible else CAST
		lamps[i].albedo_color=col; lamps[i].emission=col
	var pull=0.
	for member in g.players.values():
		if member.hold_key=="archive": pull=maxf(pull,smoothstep(0.,Pair.DRAW_TIME,member.hold_progress))
	var sealed=not Pair.sealed(s)
	folder.visible=not s.archive_done
	folder.serial.text=s.double_entry.stamp
	folder.position=Vector3(0,.235+.13*pull,.079+.15*pull)
	folder.rotation.x=-.53+.18*pull
	restraint.position.y=move_toward(restraint.position.y,.267 if sealed else .072,delta*.51)
	lock_lamp.emission=WIRE if sealed else Clearance.VFD
	lock_lamp.albedo_color=lock_lamp.emission
	bulb.light_energy=.17 if sealed or s.archive_done else .45
