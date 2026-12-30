extends RefCounted
## Three pairs of wedding lamps lean out on their own cords. The last
## bow travels all the way to the door; the silk in our hand stays red.
const Craft=preload("res://scripts/campaign/seventh_craft.gd")
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const EYE=preload("res://shaders/seventh_lantern.gdshader")
var bays=[]
var lamps=[]
var shade=Craft.new()
var paper: ArrayMesh
var braid: ArrayMesh
var surface: int
var canopy
var runner
var lights=[]
var sashes=[]
var joy: MeshInstance3D
var grief: Label3D
var quiet=0.
var toll=false

func shades():
	# Only the shade gets a private print. The six frames, knots and
	# tassels share one mesh, with the rod hidden inside the top cap.
	shade.lantern(Vector3.ZERO,.295)
	paper=shade.bake()
	shade.mourning(false)
	for i in paper.get_surface_count():
		if paper.surface_get_material(i)==shade.dyes[Craft.LAMP]: surface=i
	var cord=Craft.new()
	cord.rod(Vector3.ZERO,Vector3.DOWN,.012,Craft.OXBLOOD,Craft.PAINT,6)
	braid=cord.bake()

func hang(parent: Node3D,key: String,mesh: ArrayMesh) -> MeshInstance3D:
	var n=MeshInstance3D.new()
	n.name=key
	n.mesh=mesh
	n.set_meta("optical_only",true)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

func bay(stage,width: float,z: float,lit: bool):
	var cloth=Craft.new()
	cloth.beam(2,width,z,false)
	var arch=cloth.finish_at(stage,"BowingBay")
	var row={"arch":arch,"cloth":cloth,"z":z,"lean":0.,"wash":0.}
	bays.append(row)
	if not lit: return
	if not paper: shades()
	for side in [-1.,1.]:
		var bulb=hang(stage,"Witness",paper)
		var dye=ShaderMaterial.new()
		dye.shader=EYE
		bulb.set_surface_override_material(surface,dye)
		# The last two hang beyond the rail, from the ceiling joists.
		var altar=z< -8.
		var hook=Vector3(1.964*side,3.47,-9.736) if altar else Vector3(side*(width-.369),3.036,z+.136)
		bulb.position=hook+Vector3.DOWN*(1.39 if altar else .78)
		bulb.scale=Vector3.ONE*(.74 if width<2. else .94)
		lamps.append({"bulb":bulb,"dye":dye,"cord":hang(stage,"Braid",braid),
			"hook":hook,"bay":row,"altar":altar,"lid":0.,"shy":0.,"warm":0.,"lit_at":bulb.position,"woke":false})

func fit(stage,shell,end):
	runner=shell
	canopy=end
	var cut=Craft.new()
	cut.double_joy()
	joy=cut.finish_at(stage,"DoubleJoy")
	joy.position.z=-11.23
	grief=stage.inscription(stage,Vector3(0,2.309,-11.058),"奠",.93,Craft.NIGHT)
	grief.hide()
	for child in stage.get_children():
		if child is OmniLight3D: lights.append([child,child.light_color])

func pale(stage):
	var t=stage.since
	if t>.28 and not toll:
		toll=true
		if t<.48: stage.cue("lung_joists",Vector3(0.,2.8,-4.6),-14.)
	joy.visible=t<.45
	joy.scale.x=maxf(.01,1.-smoothstep(.13,.45,t))
	grief.visible=not joy.visible
	grief.scale.x=maxf(.01,smoothstep(.45,.81,t))
	# The backs of the wedding couplets carry tomorrow's instructions.
	for sash in sashes:
		sash[0].scale.x=joy.scale.x if joy.visible else grief.scale.x
		if grief.visible and sash[0].text!=sash[1]:
			sash[0].text=sash[1]
			sash[0].modulate=Craft.NIGHT
	var wash=smoothstep(.12,1.03,t)
	canopy.bleach(smoothstep(.02,.5,t))
	shade.bleach(wash)
	runner.bleach(wash)
	for lamp in lights:
		var delay=clampf((lamp[0].position.z+10.)*.049,0.,1.19)
		lamp[0].light_color=lamp[1].lerp(Color("abdaea"),smoothstep(delay,delay+.44,t))

func answer(stage,eye: Camera3D,torch: bool,dt: float):
	var at=stage.to_local(eye.global_position)
	var aim=stage.global_basis.inverse()*-eye.global_basis.z
	var white=stage.beat==Rite.RELEASED
	var t=stage.time
	quiet-=dt
	if white and bays[0].wash<1.: pale(stage)
	for bay in bays:
		var delay=(bay.z+11.)*.049
		var bow=0.
		if stage.beat==Rite.ANSWER: bow=smoothstep(delay,delay+.48,stage.since)
		if stage.beat==Rite.CLAIM: bow=1.-smoothstep(delay,delay+.38,stage.since)
		if white and bay.wash<1.:
			bay.wash=smoothstep(delay,delay+.4,stage.since)
			bay.cloth.bleach(bay.wash)
		# Shear only the scenery about the sill, never the collision shapes.
		var distance=at.z-bay.z
		var near=1.-smoothstep(1.1,5.4,absf(distance))
		var lean=.37*near*clampf(distance,-1.,1.)+.064*sin(t*2.+delay*5.)*near
		bay.lean=lerpf(bay.lean,(lean+bow*.76)*(1.-bay.wash),1.-exp(-dt*6.))
		var frame=Basis.IDENTITY
		frame.y.z=bay.lean/3.036
		bay.arch.basis=frame
	for i in lamps.size():
		var lamp=lamps[i]
		var bulb=lamp.bulb
		var rope=lamp.cord
		var hook=lamp.hook if lamp.altar else lamp.hook+Vector3.BACK*lamp.bay.lean
		var side=signf(hook.x)
		var wave=sin(t*2.24-i*.97)
		# Keep the lid shut while the beam covers the spot it fled from,
		# even after the shade has pulled itself clear of the cone.
		var lit=torch and not white and (in_beam(aim,bulb.position-at) or (lamp.shy>0. and in_beam(aim,lamp.lit_at-at)))
		lamp.warm=move_toward(lamp.warm,1. if lit else 0.,dt*6.)
		lamp.shy=maxf(0.,lamp.shy-dt)
		if lamp.warm>.78:
			if lamp.shy<=0.:
				lamp.lit_at=bulb.position
				if quiet<=0.:
					stage.cue("lung_shutter",bulb.position,-16.)
					quiet=.72
			lamp.shy=1.22
		var shrink=smoothstep(.0,.57,lamp.shy)
		var reach=1.-smoothstep(2.45 if lamp.altar else 1.04,4.65,absf(at.z-hook.z))
		reach*=smoothstep(.24,.89,t)*(1.-shrink)*(1.-lamp.bay.wash)
		# Make space before the visitor passes under the low tassels.
		var middle=not lamp.altar and i>=2
		var x=hook.x-side*reach*(1.27 if middle else .29 if lamp.altar else .25)
		var z=hook.z+.37*reach*clampf(at.z-hook.z,-1.,1.)
		if middle: z-=1.01*reach*smoothstep(.0,.97,at.z-hook.z)
		var clear=smoothstep(.43,1.07,Vector2(x-at.x,z-at.z).length())
		var low=1.36+.54*reach if lamp.altar else .78+.72*reach
		var drop=lerpf(.48,low+.082*wave*reach,clear)*(1.-shrink*.42)
		var dest=Vector3(x+.068*wave,hook.y-drop,z)
		bulb.position=bulb.position.lerp(dest,1.-exp(-dt*(11. if lamp.shy>0. else 5.7)))
		var to=at-bulb.position
		bulb.rotation.y=lerp_angle(bulb.rotation.y,atan2(to.x,to.z),1.-exp(-dt*5.))
		bulb.rotation.z=.048*wave-side*.21*reach
		bulb.rotation.x=.4*lamp.bay.lean+.113*wave
		var tie=bulb.transform*(Vector3.UP*.282)-hook
		rope.position=hook
		rope.basis=Basis(Quaternion(Vector3.DOWN,tie.normalized())).scaled_local(Vector3(1.,tie.length(),1.))
		var lid=reach*clear*(1.-smoothstep(.0,.28,lamp.shy))
		lid*=smoothstep(.028,.137,absf(fposmod(t+.84*i,4.62)-2.31))
		lamp.lid=move_toward(lamp.lid,lid,dt*(12. if lid<lamp.lid else 4.4))
		if lamp.lid>.47 and not lamp.woke:
			lamp.woke=true
			if quiet<=0. and not white:
				stage.cue("strike_silk",bulb.position,-17.)
				quiet=.57
		var glance=bulb.basis.inverse()*to.normalized()
		lamp.dye.set_shader_parameter("glance",Vector2(glance.x,glance.y).limit_length(1.))
		lamp.dye.set_shader_parameter("open_eye",lamp.lid)
		lamp.dye.set_shader_parameter("breath",wave)
		lamp.dye.set_shader_parameter("mourning",lamp.bay.wash)

func in_beam(aim: Vector3,line: Vector3) -> bool:
	return line.length_squared()<5.8*5.8 and aim.dot(line.normalized())>.963
