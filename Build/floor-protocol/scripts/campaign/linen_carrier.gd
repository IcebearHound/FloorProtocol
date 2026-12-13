extends "res://scripts/campaign/field_hardware.gd"
## The visitor carries the same tote into view, leaves it on the step and
## collects it after the last resident is back inside. No duplicate parcel.
const BOTTOM=Vector3(-.565,-.099,1.14)
const HANDS=Vector3(0,1.125,.419)
const LOWER=.91
const LIFT=.95
var tote: Node3D
var label: Label3D
var linen: Node3D
var porch: Transform3D
var guard: StaticBody3D
var settle: AudioStreamPlayer3D
var fabric: AudioStreamPlayer3D
var lid: Node3D
var step_lamp: OmniLight3D
var light_face: OmniLight3D
var last=""
var grip

func build(at: Vector3):
	name="LinenCollection"
	porch=Transform3D(Basis(Vector3.UP,PI),at+BOTTOM)
	tote=mount(self,porch.origin,PI)
	plate(tote,Vector3(0,.012,0),Vector3(.389,.024,.289),CAST)
	for side in [-1,1]:
		plate(tote,Vector3(.186*side,.118,0),Vector3(.019,.215,.275),TEAL)
		plate(tote,Vector3(.19*side,.217,0),Vector3(.021,.019,.307),CAST)
		plate(tote,Vector3(.203*side,.112,.013),Vector3(.025,.052,.165),INK)
		plate(tote,Vector3(.21*side,.137,.013),Vector3(.036,.02,.16),PAINT)
		plate(tote,Vector3(0,.105,.136*side),Vector3(.368,.202,.015),TEAL)
		plate(tote,Vector3(0,.214,.141*side),Vector3(.399,.023,.022),CAST)
		for i in 7:
			plate(tote,Vector3((i-3)*.055,.098,.145*side),Vector3(.022,.111,.006),CAST)
		for x in [-.169,.169]: plate(tote,Vector3(x,.122,.151*side),Vector3(.012,.191,.016),TRIM)
	# Clipped, water-stained work order. The number can be matched before
	# calling the switchboard; nothing here marks the visitor safe or unsafe.
	var card=mount(tote,Vector3(-.018,.148,.169))
	card.rotation.z=-.075
	plate(card,Vector3.ZERO,Vector3(.249,.146,.005),PAPER)
	plate(card,Vector3(-.112,0,.003),Vector3(.011,.143,.002),PAINT)
	plate(card,Vector3(.016,.027,.004),Vector3(.194,.002,.001),TEAL)
	print_on(card,Vector3(-.017,.047,.006),"物 资 领 取 单",.023,CAST)
	label=print_on(card,Vector3(.004,-.009,.006),"H03-17",.054,INK)
	for i in 27:
		plate(card,Vector3(-.086+i*.0046,-.051,.005),Vector3(.001+(i%3)*.00055,.019,.001),CAST)
	for x in [-.078,.08]:
		plate(card,Vector3(x,.071,-.013),Vector3(.04,.013,.04),INK)
		plate(card,Vector3(x,.065,.006),Vector3(.039,.019,.009),TRIM)
	for stain in [Vector3(.104,-.057,.021),Vector3(.088,-.062,.012),Vector3(.099,-.037,.006),Vector3(.074,-.049,.004),Vector3(.068,-.054,.002)]:
		var spot=MeshInstance3D.new(); var drop=CylinderMesh.new()
		drop.radial_segments=7; drop.top_radius=stain.z; drop.bottom_radius=stain.z; drop.height=.0007
		spot.mesh=drop; spot.rotation.x=PI/2
		var tint=StandardMaterial3D.new(); tint.albedo_color=Color("782f22"); tint.roughness=.84
		spot.material_override=tint; card.add_child(spot); spot.position=Vector3(stain.x,stain.y,.0055+stain.z*.032)
	lid=mount(tote,Vector3(0,.226,-.151))
	plate(lid,Vector3(0,0,.151),Vector3(.398,.022,.302),TEAL)
	plate(lid,Vector3(0,.012,.151),Vector3(.342,.014,.225),CAST)
	for sign in [-1,1]:
		plate(lid,Vector3(.155*sign,0,.3),Vector3(.044,.042,.013),GOLD)
	plate(lid,Vector3(0,-.017,.094),Vector3(.266,.012,.092),PAPER)
	print_on(lid,Vector3(0,-.026,.094),"H03-17",.062,INK).rotation.x=PI/2
	linen=preload("res://scripts/linen_bundle.gd").create()
	tote.add_child(linen); linen.position=Vector3(0,.078,0); linen.hide()
	guard=StaticBody3D.new(); add_child(guard); guard.position=porch.origin; guard.collision_layer=0
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(.394,.224,.3); shape.position.y=.112; guard.add_child(shape)
	step_lamp=light(self,porch.origin+Vector3(.28,.86,-.26),Color("ffedc9"),.5,1.95)
	light_face=light(self,at+Vector3(.35,1.87,-.57),Color("ffebce"),.78,2.8)
	settle=AudioStreamPlayer3D.new(); add_child(settle); settle.position=porch.origin
	settle.bus="SFX"; settle.volume_db=-20.; settle.unit_size=2.; settle.max_distance=12.
	settle.stream=preload("res://assets/five-day/authored/linen-crate.wav")
	fabric=AudioStreamPlayer3D.new(); add_child(fabric); fabric.position=porch.origin
	fabric.bus="SFX"; fabric.volume_db=-16.; fabric.unit_size=1.65; fabric.max_distance=9.
	fabric.stream=preload("res://assets/five-day/authored/linen-fold.wav")
	hide()

func refresh(body,state: Dictionary,s: Dictionary,now: float):
	visible=is_instance_valid(body) and not s.is_empty() and state.get("phase","left")!="left"
	if not visible:
		guard.collision_layer=0; last=""; return
	if not is_instance_valid(grip) or grip.actor!=body.avatar:
		grip=preload("res://scripts/campaign/linen_grip.gd").new()
		grip.bind(body.avatar)
	var phase=str(state.phase)
	var drop=clampf((now-float(s.get("put_at",-10.)))/LOWER,0.,1.) if s.donated else 0.
	var lift=clampf((now-float(s.get("lift_at",now)))/LIFT,0.,1.) if not s.collected else 1.
	var grounded=smoothstep(0.,1.,drop)*(1.-smoothstep(0.,1.,lift))
	var carry=body.transform*Transform3D(Basis.IDENTITY,HANDS)
	tote.transform=carry.interpolate_with(porch,grounded)
	lid.rotation.x=-1.88*smoothstep(.5,.99,drop)*(1.-smoothstep(.0,.38,lift))
	linen.visible=s.placed
	if s.placed:
		var t=clampf((now-float(s.get("packed_at",-10.)))/.28,0.,1.)
		linen.position.y=.078+.28*(1.-t*t)
		linen.rotation.z=(1.-t)*.18
	grip.carried=1.-grounded
	var resting=grounded>.993
	guard.collision_layer=1 if resting else 0
	light_face.visible=phase in ["arriving","waiting","backing_off","collecting"]
	step_lamp.visible=grounded>.12
	var pose="loaded" if resting and s.placed else "open" if resting else "carried"
	if pose!=last and not last.is_empty():
		if pose=="loaded": fabric.play()
		elif pose=="open" or lift>.0: settle.play()
	last=pose
