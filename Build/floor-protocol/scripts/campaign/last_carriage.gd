extends "res://scripts/campaign/field_hardware.gd"
## A small independent set: the facility and every peer can unload normally.
## The clue comes only from the completed receipt, never the live shift.
const INK_BLEED=preload("res://scripts/campaign/second_circle.gdshader")
const BRASS=Color("d09b58")
const COBALT=Color("1e3d83")
const GLAZE=Color("d6c9aa")
const NAME_FONT=preload("res://scripts/horror_typography.gd").FONT
var kind=""
var prop: Node3D
var other: Node3D
var echo
var call
var hem: Node3D
var details=false
var wet_ink: ShaderMaterial
const PAPER_FIBRES=preload("res://assets/fieldwork/folded_linen.png")
var lean=0.
var examining=false
var elapsed=0.
var view: SubViewport
var camera: Camera3D
var pane: MeshInstance3D

func install(parent: Control,receipt: Dictionary):
	view=SubViewport.new()
	view.size=Vector2i(1440,900); view.own_world_3d=true
	preload("res://scripts/render_quality.gd").closeup(view,Viewport.MSAA_2X)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	parent.add_child(view); view.add_child(self)
	camera=Camera3D.new(); add_child(camera); camera.current=true
	parent.get_viewport().size_changed.connect(fit)
	fit()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("07122e")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("aabfff"); env.ambient_light_energy=.36
	camera.environment=env
	build_compartment()
	build_bag()
	select_prop(receipt.get("keepsake",""),receipt)

# Only one moving object uses the inspection position. Exchanging the two
# genuine receipts does not rebuild the compartment or seek the journey.
func select_prop(which: String,receipt: Dictionary):
	if prop:
		prop.hide(); prop.queue_free()
		if call: call.replay.stop()
		if echo:
			echo.refresh(0.,false,0.)
			pane.material_override.set_shader_parameter("second_exposure",null)
			echo.view.queue_free()
		echo=null; call=null; wet_ink=null; other=null; hem=null
	kind=which
	examining=false; lean=0.
	prop=mount(self,Vector3.ZERO)
	match kind:
		"bowl": build_bowl()
		"stub": build_ticket(str(receipt.get("serial","")))
		"seam": build_seam(receipt.get("finale")=="off_duty")
		"voicemail","office": build_phone()
	if kind in ["office","window"]:
		echo=preload("res://scripts/campaign/carriage_echo.gd").new()
		echo.install(pane,kind=="office")
	place()

# Keep the prop and its clickable silhouette fixed relative to the
# authored center, revealing more of the car instead of cropping it.
func fit():
	var span=view.get_parent().get_viewport_rect().size
	if span.x<=0. or span.y<=0.: return
	var size=span/minf(span.x/1440.,span.y/900.)
	var budget=minf(1.,3072./maxf(size.x,size.y))
	view.size=Vector2i((size*budget).round())
	camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(26.))*size.y/900.))

func rail(base: Node3D,at: Vector3,r: float,length: float,color: Color,across=false):
	var rod=MeshInstance3D.new()
	var tube=CylinderMesh.new(); tube.top_radius=r; tube.bottom_radius=r; tube.height=length
	rod.mesh=tube; rod.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=StandardMaterial3D.new()
	mat.albedo_color=color; mat.roughness=.34; mat.metallic=.42
	rod.material_override=mat; base.add_child(rod); rod.position=at
	if across: rod.rotation.z=PI*.5

func build_compartment():
	var enamel=plate(self,Vector3(0,0,-4.02),Vector3(15.,7.6,.13),COBALT)
	Castings.coat(enamel.material_override,Castings.IRON)
	enamel.material_override.albedo_color=Color("4669b4")
	for side in [-1.,1.]:
		var hinge=mount(self,Vector3(side*3.03,0,-3.885))
		plate(hinge,Vector3.ZERO,Vector3(.16,6.95,.13),TRIM)
		plate(hinge,Vector3(0,0,.069),Vector3(.021,6.95,.012),BRASS)
		var hatch=mount(self,Vector3(side*4.4,0,-3.91))
		plate(hatch,Vector3.ZERO,Vector3(2.41,5.82,.13),INK)
		for i in [-1,1]:
			var leaf=mount(hatch,Vector3(.598*i,0,.08))
			plate(leaf,Vector3.ZERO,Vector3(1.144,5.79,.095),COBALT)
			plate(leaf,Vector3(0,.68,.06),Vector3(.914,2.18,.045),TRIM)
			plate(leaf,Vector3(0,.68,.088),Vector3(.81,2.045,.015),INK)
			for y in [-.23,1.41]: rail(leaf,Vector3(0,y,.135),.031,1.04,TRIM,true)
			plate(leaf,Vector3(0,-.68,.062),Vector3(1.09,.194,.034),Color("88372a"))
			print_on(leaf,Vector3(0,-.68,.082),"请 勿 倚 靠",.079,Color("c6b992"))
	plate(self,Vector3(0,2.09,-3.81),Vector3(14.,.22,.14),TRIM)
	for y in [2.29,2.41,2.53]: rail(self,Vector3(0,y,-3.77),.025,14.,TRIM,true)
	plate(self,Vector3(0,-2.19,-1.85),Vector3(14.,.2,5.),INK)
	var frame=mount(self,Vector3(1.19,.76,-3.78))
	for f in [[3.36,2.57,-.09,CAST],[3.31,2.52,-.07,TRIM],[3.26,2.47,-.05,INK],[3.17,2.38,-.03,BRASS],[3.15,2.36,-.01,INK]]:
		plate(frame,Vector3(0,0,f[2]),Vector3(f[0],f[1],.035),f[3])
	pane=MeshInstance3D.new(); var quad=QuadMesh.new()
	quad.size=Vector2(3.05,2.26); pane.mesh=quad
	var rain=ShaderMaterial.new(); rain.shader=preload("res://scripts/campaign/carriage_glass.gdshader")
	pane.material_override=rain; pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(pane); pane.position.z=.02
	rain.set_shader_parameter("condensation",preload("res://assets/fieldwork/carriage_condensation.png"))
	for y in [-1.237,.791]:
		plate(frame,Vector3(0,y,.035),Vector3(3.41,.085,.15),TRIM)
		plate(frame,Vector3(0,y+.034,.115),Vector3(3.39,.012,.012),BRASS)
	rail(self,Vector3(2.51,0,-3.44),.046,4.2,TRIM)
	for y in [-.57,1.42]: rail(self,Vector3(2.51,y,-3.44),.069,.15,BRASS)
	var post=mount(self,Vector3(-.83,.54,-3.54))
	plate(post,Vector3.ZERO,Vector3(.54,2.96,.22),COBALT)
	# The enamel marker is seated in the riveted header, not over the glass.
	var strip=mount(frame,Vector3(-.39,.964,.074))
	plate(strip,Vector3.ZERO,Vector3(1.78,.249,.038),INK)
	plate(strip,Vector3(-.732,0,.022),Vector3(.27,.216,.008),Color("aa3822"))
	print_on(strip,Vector3(-.732,0,.032),"07",.142)
	print_on(strip,Vector3(.101,0,.03),"槐荫里     ·     南出口",.11,Color("ffda9b"))
	for side in [-1,1]:
		rail(strip,Vector3(side*.861,0,.021),.012,.017,BRASS)
	rail(post,Vector3(.14,0,.18),.042,3.18,BRASS)
	var bench=mount(self,Vector3(0,-.85,-2.56))
	plate(bench,Vector3(0,-.36,.22),Vector3(6.,.32,1.56),COBALT)
	preload("res://scripts/campaign/night_luggage.gd").new().seating(bench)
	var seats=bench.get_node("LastRow")
	for i in seats.mesh.get_surface_count():
		var fabric=seats.get_active_material(i)
		if fabric and fabric.albedo_texture==preload("res://assets/fieldwork/night_seats.png"):
			var blue=fabric.duplicate()
			blue.albedo_color=Color(.93,.78,1.83)
			seats.set_surface_override_material(i,blue)
	rail(bench,Vector3(0,.36,.013),.065,6.,COBALT,true)
	rail(bench,Vector3(0,.465,0),.022,6.,BRASS,true)
	light(self,Vector3(1.42,.53,-2.95),Color("709dff"),1.16,3.4)
	light(self,Vector3(.05,.47,-.88),Color("ffd099"),.78,3.25)
	light(self,Vector3(1.5,.17,-1.31),Color("f9b975"),.31,1.32)

func build_bag():
	var bag=mount(self,Vector3(.63,-.802,-1.89),-.18)
	var case_mesh=preload("res://scripts/campaign/night_luggage.gd")
	case_mesh.new().trunk(bag)
	print_on(bag,Vector3(0,.233,.324),"07   /   槐 荫",.028,Color("fae3b2"))
	var pass_tag=mount(bag,Vector3(-.288,.085,.343))
	pass_tag.rotation.z=-.14
	var card=plate(pass_tag,Vector3.ZERO,Vector3(.152,.185,.005),Color.WHITE)
	card.material_override.albedo_texture=preload("res://assets/fieldwork/shelter_tag.png")
	print_on(pass_tag,Vector3(.005,-.027,.006),"07",.061,Color("6b271c"))
	print_on(pass_tag,Vector3(.011,.06,.006),"随 行",.021)

func ring(base: Node3D,radius: float,thick: float,y: float,color: Color):
	var mesh=TorusMesh.new()
	mesh.inner_radius=radius-thick; mesh.outer_radius=radius+thick
	var rim=MeshInstance3D.new(); rim.mesh=mesh
	var mat=StandardMaterial3D.new(); mat.albedo_color=color; mat.roughness=.27
	rim.material_override=mat; base.add_child(rim); rim.position.y=y

func build_bowl():
	# Same porcelain as the canteen, without the meal or a dependency on
	# the unloaded intake. Dull only this bowl, not the shared mesh glaze.
	var dish=preload("res://scripts/campaign/opposite_setting.gd").porcelain()
	prop.add_child(dish)
	dish.scale=Vector3.ONE*2.89
	dish.material_override=dish.get_active_material(0).duplicate()
	dish.material_override.roughness=.51
	ring(dish,.134,.002,.035,Color("1c3674"))
	ring(dish,.132,.0015,.022,Color("a63e23"))
	ring(dish,.125,.001,.009,Color("284887"))
	ring(dish,.052,.0035,-.036,GLAZE)
	# The outer stroke matches the permanent mark on the security print.
	# Only the second, still wet, stroke moves when the dish is turned.
	var bottom=QuadMesh.new(); bottom.size=Vector2(.128,.128)
	var writing=MeshInstance3D.new(); writing.mesh=bottom
	wet_ink=ShaderMaterial.new(); wet_ink.shader=INK_BLEED
	writing.material_override=wet_ink; writing.rotation.x=PI*.5
	dish.add_child(writing); writing.position.y=-.0355

func half_ticket(sign_x: int) -> Node3D:
	var half=mount(prop,Vector3.ZERO)
	# Both halves use the very same irregular tear, not two mirrored edges.
	var mesh=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for j in 31:
		var y=.175-j*.35/30.
		var x=.009*sin(j*4.3)+.003*cos(j*7.1)+.066*y
		mesh.surface_set_normal(Vector3.BACK)
		var edges=[x+.0007*sign_x,.414*sign_x]
		if sign_x<0: edges.reverse()
		for edge in edges:
			mesh.surface_set_uv(Vector2(.5+edge/.828,float(j)/30.))
			mesh.surface_add_vertex(Vector3(edge,y,0))
	mesh.surface_end()
	var paper=MeshInstance3D.new(); paper.mesh=mesh
	var mat=StandardMaterial3D.new(); mat.albedo_color=Color("f1ce99"); mat.albedo_texture=PAPER_FIBRES
	mat.emission_enabled=true; mat.emission=Color("9b7b4e"); mat.emission_energy_multiplier=.48
	paper.material_override=mat; half.add_child(paper)
	for y in [-.15,.15]:
		plate(half,Vector3(.214*sign_x,y,.002),Vector3(.36,.005,.002),WIRE)
	for i in 10:
		plate(half,Vector3(.035*sign_x,.137-i*.03,.002),Vector3(.006,.013,.002),Color("7d4737"))
	return half

func build_ticket(serial: String):
	var left=half_ticket(-1)
	plate(left,Vector3(-.305,0,.002),Vector3(.179,.289,.002),Color("ae3926"))
	print_on(left,Vector3(-.305,.02,.004),"13",.128)
	print_on(left,Vector3(-.133,.048,.005),"早",.077,INK)
	print_on(left,Vector3(-.133,-.05,.005),"餐",.077,INK)
	other=half_ticket(1)
	print_on(other,Vector3(.219,.069,.005),"SAFE · 07",.053,INK)
	print_on(other,Vector3(.219,-.027,.005),"S-"+serial if not serial.is_empty() else "13",.073,INK)
	for i in 31:
		plate(other,Vector3(.079+i*.009,-.105,.002),Vector3(.003+.002*(i%3),.034,.002),INK)

func build_seam(retired: bool):
	var linen=mount(prop,Vector3.ZERO)
	linen.rotation.x=PI*.5
	linen.scale=Vector3.ONE*2.61
	var tailor=preload("res://scripts/tailor_folds.gd").new()
	tailor.roll(Color("e1d4b6"),Vector3(0,-.008,0),Vector3(.315,.022,.192),.013,2.55,Color("928268"))
	tailor.roll(Color("fff4d9"),Vector3(0,.011,0),Vector3(.303,.022,.18),-.009,1.37,Color("b4a983"))
	tailor.finish(linen,"ReturnedLinen")
	tailor.laundry_mark(linen,Vector3(.10,.024,.057),.088,.051,-.012,true)
	other=mount(prop,Vector3.ZERO)
	var slip=plate(other,Vector3.ZERO,Vector3(.656,.19,.005),Color("fdf5ed"))
	slip.material_override.albedo_texture=preload("res://assets/fieldwork/folded_linen.png")
	var words="明天不用来接班了。" if retired else "红线是我补的。夏禾"
	var note=print_on(other,Vector3(-.004,0,.006),words,.062,INK)
	note.font=NAME_FONT
	# Conceal the writing inside a folded binding. Only the red thread
	# moves with the thumb; no caption reads the note before it clears.
	hem=mount(prop,Vector3(0,.125,.086))
	var binding=plate(hem,Vector3.ZERO,Vector3(.783,.179,.027),Color("c8b68d"))
	binding.material_override.albedo_texture=preload("res://assets/fieldwork/clinic_linen.png")
	binding.material_override.uv1_scale=Vector3(2.,.42,1.)
	for i in 26:
		var stitch=plate(hem,Vector3(-.359+i*.0285,-.047+.007*sin(i*2.9),.016),Vector3(.022,.006,.004),Color("b02313"))
		stitch.rotation.z=.25*sin(i*.94)
	var loose=Castings.new()
	loose.tube([Vector3(.348,-.046,.016),Vector3(.377,-.077,.02),Vector3(.382,-.087,.025),Vector3(.391,-.091,.035),Vector3(.389,-.133,.071),Vector3(.371,-.16,.07),Vector3(.325,-.14,.047)],.0048,Color("c6321b"),loose.PAINT)
	loose.attach(hem,"LooseThread")

func build_phone():
	call=preload("res://scripts/campaign/station_call.gd").new()
	call.install(prop,kind=="office")

func _process(delta):
	var obscured=details or not view.get_parent().is_visible_in_tree()
	if call: call.refresh(examining,lean,obscured)
	if obscured: return
	elapsed+=delta
	if echo: echo.refresh(lean,examining,delta)
	lean=move_toward(lean,1. if examining else 0.,delta*1.26)
	place()

func place():
	var t=smoothstep(0.,1.,lean)
	var bob=.004*sin(elapsed*1.64)
	prop.position=Vector3(.621,-.312+bob,-1.825).lerp(Vector3(.486,-.03+bob,-1.36),t)
	prop.rotation=Vector3(-.35*(1.-t),-.092*(1.-t),-.091+.14*t)
	match kind:
		"bowl":
			prop.rotation.x=lerpf(.246,-1.59,t)
			wet_ink.set_shader_parameter("bleed",smoothstep(.69,1.,lean))
			prop.position.y-=.079*(1.-t)
		"stub":
			prop.position.x+=.196*(1.-t)
			prop.position.y-=.025*(1.-t)
			other.position=Vector3(.853*(1.-t),.39*(1.-t),-.107*(1.-t))
			other.rotation.z=-.37*(1.-t)
		"seam":
			hem.rotation.x=-.78*t
			hem.position.y=.125+.083*t
			other.position=Vector3(.015,.122-.153*t,.073)
			other.rotation.z=.042*t
			other.visible=t>.05
		"voicemail","office":
			prop.rotation.z=-.295+.343*t
			prop.position.y+=.109*(1.-t)
			if kind=="office": prop.position.x-=.194*t
