extends "res://scripts/campaign/field_hardware.gd"
## The same security camera and recorded double, developed on one loose print.
## No second inventory entry, cutaway, input lock, or suspension of the shift.
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Hand=preload("res://scripts/campaign/intake_band.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const EXPOSURE=1.85
var still
var hand
var card: Node3D
var home: Transform3D
var stub: Node3D
var serial: Digits
var bed: Digits
var held=false
var layer_items=[]
var lift=0.

func install(game,folder: Node3D):
	var c=game.campaign
	name="TransferPrint"
	card=mount(folder,Vector3(.201,.056,.013),-.048)
	card.rotation.x=-PI*.5
	home=card.transform
	plate(card,Vector3.ZERO,Vector3(.338,.254,.003),Color("e9dbb8"))
	var clip=mount(card,Vector3(-.119,.119,.003),0.)
	clip.rotation.z=.076
	plate(clip,Vector3.ZERO,Vector3(.057,.028,.004),WIRE)
	plate(clip,Vector3(0,.005,.003),Vector3(.022,.003,.002),PAPER)
	var resident=Tape.Replacement.public_card(c.public)
	var index=mount(card,Vector3(.059,.126,.001))
	var stock=Castings.new()
	stock.casting(Vector3.ZERO,Vector3(.186,.039,.003),.01,Castings.GLAZE,Color("153e87"))
	stock.attach(index,"NameTab")
	print_on(index,Vector3(0,.003,.002),resident.name if resident.name.length()<=9 else resident.name.left(8)+"…",.017,PAPER)
	# Only the time is preprinted. The exposure and both identification
	# fields still belong to this guest, including after a reconnect.
	Press.face(card,Vector3(0,-.100,.0025),Vector2(.314,.039),"records/desk",Rect2i(6,889,1242,139))
	serial=Digits.put(card,Vector3(-.091,-.100,.0035),resident.serial,.018,INK)
	if c.public.evidence.has("morning_stub"):
		stub=mount(card,Vector3(.065,-.149,.006))
		stub.rotation.z=-.071
		plate(stub,Vector3.ZERO,Vector3(.175,.063,.002),Color("e4b475"))
		Press.face(stub,Vector3(0,0,.0016),Vector2(.175,.063),"records/desk",Rect2i(7,1044,624,201))
		bed=Digits.put(stub,Vector3(.029,0,.0026),"",.022,INK,.09)
	for item in card.find_children("*","GeometryInstance3D",true,false): layer_items.append(item)
	card.hide()
	# The desk lamp spills onto the loose print and carbon copy.
	var beam=light(folder,Vector3(.13,.394,.064),Color("ffdda2"),.15,.83)
	beam.light_specular=.09

func expose(game):
	var c=game.campaign
	hand=Hand.new(); add_child(hand); hand.setup_hand(c)
	var set_dressing=preload("res://scripts/campaign/safe07_fittings.gd").new()
	still=Tape.new(); add_child(still)
	still.prepare(c,set_dressing); set_dressing.free()
	still.seek(Tape.LAST)
	if is_instance_valid(bed):
		var slot=Tape.Replacement.public_card(c.public).bed
		bed.text="%02d  床"%(slot+1) if slot>=0 else serial.text
	# Crop the controls and the overlay, not the face or the ink mark.
	var image=MeshInstance3D.new()
	var paper=QuadMesh.new(); paper.size=Vector2(.314,.186)
	image.mesh=paper; card.add_child(image); image.position=Vector3(0,.018,.002)
	image.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink=ShaderMaterial.new(); ink.shader=Shader.new()
	ink.shader.code="""shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D exposure : source_color, filter_linear;
void fragment() {
	vec2 pos = UV * vec2(.61,.74) + vec2(.193,.108);
	vec3 recorded = texture(exposure,pos).rgb;
	float silver = dot(recorded,vec3(.29,.59,.12));
	float grain = fract(sin(dot(floor(UV*vec2(615.,364.)),vec2(17.13,91.87)))*43758.);
	ALBEDO = vec3(.014,.024,.057) + vec3(.92,.86,.75)*(silver+.015*grain) + recorded*.087;
}"""
	ink.set_shader_parameter("exposure",still.get_texture())
	image.material_override=ink; layer_items.append(image)

func inspect_print(game,done: bool,delta: float):
	var p=game.local_player
	if not is_instance_valid(p): return
	var can_look=game.phase=="playing" and not game.ui_block and not p.captured and not p.downed and not p.hidden and not p.monitor and p.camera.current and not p.dev_third_person
	var reading=can_look and p.hold_key=="campaign_manifest" and (done or p.hold_progress>0.)
	if not is_instance_valid(still):
		if not done and not reading and p.position.distance_squared_to(card.global_position)>49: return
		expose(game)
	if reading!=held:
		held=reading
		for item in layer_items: item.layers=2 if held else 1
		if held: game.sound.spatial("cloth",card.global_position,-14)
		else:
			lift=0.; hand.hide_view()
			card.transform=home
	card.visible=held or done
	if not held: return
	lift=minf(lift+delta,.51)
	var t=smoothstep(.02,.49,lift)
	var palm=hand.raise_evidence(game.campaign,p.camera,t,true)
	var lifted=palm*Transform3D(Basis(Vector3.RIGHT,-.33)*Basis(Vector3.BACK,.038),Vector3(-.162,.12,.031))
	card.global_transform=(card.get_parent().global_transform*home).interpolate_with(lifted,t)
