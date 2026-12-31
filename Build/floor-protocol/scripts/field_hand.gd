extends RefCounted
## Close-up rig only. The actor's skeleton still owns the world item and triggers
## the final display callback. The view rig never inherits its finger topology.
const MODEL=preload("res://assets/fieldwork/field_hand.glb")
const FINISH=preload("res://shaders/field_hand.gdshader")
const Document=preload("res://scripts/story_document_model.gd")
const Gear=preload("res://scripts/campaign/issued_gear.gd")
const GRIPS={
	"flashlight":"Torch", "battery":"Cell", "fuse":"Fuse", "water":"Bottle", "rattle":"Bottle",
	"energy_drink":"Bottle", "electrolyte":"Bottle", "red_bean_milk":"Bottle",
	"detector":"Reader", "powerbank":"Bottle", "phone":"Paper", "lure":"Recorder", "tool":"Meter", "repair_pliers":"Pliers",
	"hatch_bar":"Bar", "hatch_brace":"Brace"
}
# Height of the actual underside in the prop frame (metres), palm yaw (radians),
# and grip. Bent dishes, feet and straps often sit well above the lowest vertex.
const SUPPORTS={
	"food":[-.0258,.63,"Bowl"], "curry":[-.0258,.63,"Bowl"], "noodle_soup":[-.0258,.63,"Bowl"],
	"energy_bar":[-.027,.43,"Carry"], "chocolate":[-.027,.43,"Carry"], "compressed_biscuit":[-.027,.43,"Carry"],
	"dumplings":[-.028,.63,"Carry"], "muffin":[-.0285,.63,"Cup"],
	"sandwich":[-.02205,.79,"Bowl"], "bread":[-.0286,.73,"Bowl"],
	"aid":[.0043,-.265,"Carry"], "revival":[0.,-.30,"Carry"], "defibrillator":[-.03,-.35,"Carry"],
	"parts":[-.019,-.65,"Carry"], "tester":[-.048,.43,"Carry"], "wedge":[-.0366,.43,"Carry"],
	"spiderbot":[-.06268,-1.23,"Carry"], "camera":[-.0544,.63,"Carry"], "fixed_alarm":[-.105,.39,"Carry"], "radio":[-.07937,.56,"Carry"],
	"sealed_file":[-.096,-.23,"Carry"], "strap":[-.057,-.555,"Carry"], "clinic_crate":[-.118,-.57,"Carry"],
	"repair_stock":[-.039,-.30,"Carry"], "dirty_sheet":[-.0437,-.29,"Carry"], "returned_coat":[-.0437,-.29,"Carry"],
	"dirty_laundry":[-.069,-.26,"Carry"], "clean_laundry":[-.059,-.26,"Carry"],
	"cloth":[-.043,-.26,"Carry"], "portable_power":[-.13,PI-.44,"Carry"]
}

var model: Node3D
var mesh: MeshInstance3D
var rig: Skeleton3D
var poses: AnimationPlayer
var finish: ShaderMaterial
var socket: int
var forearm: int
var wrist: int
var sleeve: int
var tailored=false
var regular_skin: Skin
var coat_skin: Skin
var costume=0
var clip=""
var curl=-1.
var slider=0.

func supports(key: String) -> bool:
	return GRIPS.has(key) or SUPPORTS.has(key) or Document.supports(key) or Gear.supports(key)

static func fitted_model() -> Node3D:
	var instance=MODEL.instantiate()
	var material=ShaderMaterial.new()
	material.shader=FINISH
	instance.get_node("Skeleton3D/FieldHand").material_override=material
	return instance

func build(player):
	mount(player.held_arms)
	player.prepare_viewmodel(model)
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON

# The close-up in the drum has its own World3D and light, not the HUD layer.
func mount(parent: Node3D):
	model=fitted_model()
	parent.add_child(model)
	rig=model.get_node("Skeleton3D")
	mesh=rig.get_node("FieldHand")
	poses=model.get_node("AnimationPlayer")
	socket=rig.find_bone("Socket")
	forearm=rig.find_bone("Forearm")
	wrist=rig.find_bone("Wrist")
	sleeve=rig.find_bone("UpperSleeve")
	finish=mesh.material_override

func visible() -> bool:
	return is_instance_valid(mesh) and mesh.is_visible_in_tree()

func bone_pose(bone: int) -> Transform3D:
	return mesh.global_transform*rig.get_bone_global_pose(bone)

# Only the local prop interpolates. Its light and tail indicator still answer
# the input immediately; the thumb pad travels the slider's 6 mm in sync.
func update_torch(shown: Node3D,lit: bool,delta: float):
	preload("res://scripts/campaign/inspection_light.gd").indicate(shown,lit)
	var goal=1. if lit else 0.
	slider=move_toward(slider,goal,delta*9.) if clip=="Torch" else goal
	shown.get_node("Slider").position.z=lerpf(-.014,-.020,smoothstep(0.,1.,slider))

func carry(key: String,shown: Node3D,lowered: float) -> float:
	var target=shown.global_transform
	var grip=GRIPS.get(key)
	# Fit in prop space. The handset rests on the little finger; the thumb
	# slides down the thicker stack so the full LED ring stays readable.
	if key=="powerbank":
		var link=shown.get_node_or_null("Tether")
		if link and link.visible:
			target*=Transform3D(Basis.from_euler(Vector3(.067,-.026,-.057)),Vector3(.0103,-.048,-.0019))
		else:
			target*=Transform3D(Basis.from_euler(Vector3(-.121,-.062,-.114)),Vector3(.007,-.033,-.0033))
	elif key=="phone":
		target=target.orthonormalized()
		if target.basis.z.z<0.: target.basis*=Basis(Vector3.UP,PI)
		target*=Transform3D(Basis.from_euler(Vector3(.01,-.016,.035)),Vector3(.0364,-.0745,.0014))
	elif Gear.supports(key):
		target=target.translated_local(Gear.GRIP[Gear.kind(key)])
		grip="Paper"
	elif Document.supports(key):
		var size=Document.Medical.SIZE if key in ["medical_card","medical_record"] else Vector2(.22,.28)
		target=target.translated_local(Vector3(size.x,-size.y,0)*.5)
		grip="Paper"
	elif SUPPORTS.has(key):
		var seat=SUPPORTS[key]
		var contact=Vector3.UP*seat[0]
		if key=="sealed_file": contact+=Vector3(.066,0,.064)
		if preload("res://scripts/held_prop_factory.gd").BUNDLES.has(key):
			contact=shown.get_child(0).transform*contact
		target=target.translated_local(contact)
		target.basis*=Basis(Vector3.UP,seat[1])
		grip=seat[2]
	# The fingers finish closing as the hand comes up, even if the draw reverses.
	var squeeze=1.-smoothstep(.02,.87,lowered)
	# Torch: 0–200 ms closes from below; 200–300 ms slides just the thumb.
	if key=="flashlight": squeeze*=(2.+smoothstep(0.,1.,slider))/3.
	if key=="powerbank": squeeze*=.935
	if key=="phone": squeeze*=.83
	if key=="terminal": squeeze*=.66
	if key=="tapes": squeeze*=.86
	return place(target,grip,squeeze)

func reach(age: float,handle: Vector3,overhand: bool) -> float:
	var raised=smoothstep(0.,.095,age)*(1.-smoothstep(.18,.38,age))
	var bounce=sin((age-.1)*31.)*exp(-maxf(age-.1,0.)*12.) if age>.1 else 0.
	var pos=Vector3(.25,-.43,-.39).lerp(Vector3(.073,-.016,-.61),raised)+Vector3(.01,-.014,.078)*bounce
	var direction=Vector3(-.32,.46-bounce*.12,-.89).normalized()
	var normal=Vector3(-1,.16,-.91).slide(direction).normalized()
	var grip="Knock"
	var squeeze=smoothstep(.0,.08,age)*(1.-smoothstep(.23,.36,age))
	if handle.is_finite():
		grip="Clutch"
		var extension=smoothstep(0.,.08,age)*(1.-smoothstep(.2,.37,age))
		pos=Vector3(.27,-.46,-.36).lerp(handle,extension)
		direction=Vector3(-.3,.72,-.59).normalized()
		normal=(Vector3(-.14,-.45,-.81) if overhand else Vector3(-.96,.02,-.18)).slide(direction).normalized()
		squeeze=smoothstep(.04,.105,age)*(1.-smoothstep(.20,.29,age))
	return place(Transform3D(Basis(normal.cross(direction),direction,-normal),pos),grip,squeeze)

# Clutch has a transverse bore along +X. Turn the wrist about that bore,
# not the elbow or a camera-space offset from the handle. Work in the
# right-hand frame; the second rig is reflected only after fitting.
func clutch(at: Vector3,across: Vector3,extension: float,pressure: float,roll: float) -> float:
	var lead=Vector3(-.37,.67,-.68).slide(across).normalized()
	var fingers=lead.rotated(across,roll+.23*(1.-pressure))
	var socket_frame=Basis(across,fingers,across.cross(fingers))
	var arc=sin(PI*extension)
	var center=Vector3(.26,-.49,-.325).lerp(at,extension)+Vector3(.042,.015,.063)*arc
	return place(Transform3D(socket_frame,center),"Clutch",pressure,true)

# The second view hand wears the same outfit. Copy the three sampled
# swatches instead of reading the original meshes and textures twice.
func match_sleeve(other):
	if costume==other.costume: return
	for key in [&"skin",&"jacket",&"glove"]:
		finish.set_shader_parameter(key,other.finish.get_shader_parameter(key))
	costume=other.costume

# Cut a fuller sleeve across the forearm's two radial axes only. Scaling
# the bone non-uniformly would shear the counter-rotating wrist and move
# the pads. A private inverse bind keeps the fingers and shared GLB intact.
func fit_coat():
	if coat_skin==null:
		regular_skin=mesh.skin
		coat_skin=regular_skin.duplicate()
		for i in coat_skin.get_bind_count():
			if coat_skin.get_bind_bone(i)!=forearm and coat_skin.get_bind_name(i)!=&"Forearm": continue
			var bind=coat_skin.get_bind_pose(i)
			bind.basis=Basis.from_scale(Vector3(1.14,1.,1.23))*bind.basis
			coat_skin.set_bind_pose(i,bind)
	if mesh.skin!=coat_skin: mesh.skin=coat_skin

# A new grip can inherit this hand before the previous gesture retires.
# Restore its proportions once on handover, not between successive frames
# of the same loaded pose (where the forearm translation is still scaled).
func restore_sleeve():
	if not tailored: return
	if regular_skin!=null and mesh.skin==coat_skin:
		mesh.skin=regular_skin
		finish.set_shader_parameter("lever_projection",Vector4.ZERO)
	for bone in [forearm,wrist,sleeve]:
		rig.set_bone_pose_scale(bone,Vector3.ONE)
	tailored=false

func pose_grip(target: Transform3D,grip: String,squeeze: float):
	model.global_transform=target
	if grip!=clip or not is_equal_approx(curl,squeeze):
		if grip!=clip:
			restore_sleeve()
			# This corrective restores volume lost as the palm cups the barrel.
			# Its contact shading is baked for this pose only, not the open hand.
			var power_grip=1. if grip=="Torch" else 0.
			mesh.set_blend_shape_value(mesh.find_blend_shape_by_name("PowerGrip"),power_grip)
			finish.set_shader_parameter("grip",power_grip)
			poses.play(grip)
			clip=grip
		curl=squeeze
		poses.seek(poses.get_animation(grip).length*curl,true)
		poses.pause()

func place(target: Transform3D,grip: String,squeeze: float,braced: bool=false) -> float:
	pose_grip(target,grip,squeeze)
	# Socket is the wrist target baked into each grip in prop coordinates.
	# Bend from the elbow and counterrotate the wrist, leaving all contacts
	# fixed. Fold the upper sleeve back out of frame on high/central reaches.
	var aim=target*rig.get_bone_global_pose(socket)
	var forward=aim.basis.y
	var rest=(Vector3(-.23,.91,-.38) if grip=="Torch" else Vector3(-.44,.71,-.55)).normalized()
	# A loaded ratchet needs room to swing the elbow out, not just a
	# change of wrist angle. All carrying and open-hand poses stay relaxed.
	if braced: rest=Vector3(-.64,.66,-.42).normalized()
	var bend_limit=.60 if braced else .42
	var direction=forward.slerp(rest,minf(.82 if braced else .7,bend_limit/maxf(.001,forward.angle_to(rest))))
	var bend=Quaternion(Vector3.UP,aim.basis.inverse()*direction)
	rig.set_bone_pose_position(forearm,bend*rig.get_bone_rest(forearm).origin)
	rig.set_bone_pose_rotation(forearm,bend)
	rig.set_bone_pose_rotation(wrist,bend.inverse())
	var elbow=bone_pose(forearm)
	var shoulder=Vector3(.28,minf(-.43,elbow.origin.y-.19),.04)
	var back=elbow.basis.inverse()*(shoulder-elbow.origin).normalized()
	rig.set_bone_pose_rotation(sleeve,Quaternion(Vector3.DOWN,back))
	return bone_pose(wrist).origin.distance_to(aim.origin)

# Sample the original glove/skin and cuff once per costume, never once per frame.
# Hand-bone UVs are often exactly on the edge of the shirt in the PSX atlases;
# include the finger bones, and sample the inside of their triangles instead.
func dress(equipment):
	var actor=equipment.actor
	if costume==actor.model.get_instance_id(): return
	costume=actor.model.get_instance_id()
	var meshes=[]
	actor.Motion.collect_meshes(actor.model,meshes)
	var swatches=[[],[]]
	var chain=equipment.chains.right
	for node in meshes:
		if not node.skin or not node.mesh or node.get_node_or_null(node.skeleton)!=equipment.rig: continue
		var slots={}
		for i in node.skin.get_bind_count():
			var bone=node.skin.get_bind_bone(i)
			if bone<0: bone=equipment.rig.find_bone(node.skin.get_bind_name(i))
			while bone!=-1 and bone!=chain.forearm and bone!=chain.hand: bone=equipment.rig.get_bone_parent(bone)
			if bone>=0: slots[i]=0 if bone==chain.hand else 1
		if slots.is_empty(): continue
		# Use the same garment surfaces as the grip fitter. Do not read back
		# the head, hair and glasses just to tint a sleeve.
		for surface in equipment.arm_surface_count(node.mesh):
			var mat=node.get_active_material(surface)
			if not mat is BaseMaterial3D or not mat.albedo_texture: continue
			var a=node.mesh.surface_get_arrays(surface)
			var uv=a[Mesh.ARRAY_TEX_UV]; var bones=a[Mesh.ARRAY_BONES]
			if uv==null or bones==null: continue
			var stride=int(bones.size()/uv.size())
			var pixels=mat.albedo_texture.get_image()
			if not pixels or (pixels.is_compressed() and pixels.decompress()!=OK): continue
			var weights=a[Mesh.ARRAY_WEIGHTS]
			var ix=a[Mesh.ARRAY_INDEX]
			if ix==null: ix=range(uv.size())
			for i in range(0,ix.size(),3):
				var first=ix[i]*stride
				if not slots.has(bones[first]) or weights[first]<.55: continue
				var group=slots[bones[first]]
				if slots.get(bones[ix[i+1]*stride])!=group or slots.get(bones[ix[i+2]*stride])!=group: continue
				var pos=(uv[ix[i]]+uv[ix[i+1]]+uv[ix[i+2]])/3.
				swatches[group].append(pixels.get_pixelv(Vector2i(pos.posmod(1.)*Vector2(pixels.get_size())))*mat.albedo_color)
	var skin=swatch(swatches[0],Color("d89b77"))
	var coat=swatch(swatches[1],skin)
	var glove=skin.v<.39 and skin.s<.30
	var same=absf(coat.r-skin.r)+absf(coat.g-skin.g)+absf(coat.b-skin.b)<.28
	finish.set_shader_parameter("skin",skin.lerp(Color("cea08c"),.20) if not glove else skin.lightened(.095))
	finish.set_shader_parameter("glove",1.0 if glove else 0.0)
	finish.set_shader_parameter("jacket",Color("46564f") if same else coat.lerp(Color("49504a"),.32))

func swatch(samples: Array,base: Color) -> Color:
	if samples.is_empty(): return base
	samples.sort_custom(func(a,b): return a.get_luminance()<b.get_luminance())
	return samples[samples.size()*3/5]
