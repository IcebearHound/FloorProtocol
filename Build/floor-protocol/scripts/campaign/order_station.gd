extends RefCounted
## Printed on the housings. Live values are supplied by the registry;
## the original switches still own all selector motion and colour.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const SERVICE="records/service"
const PUNCH="records/punch"
const ROWS=[0,222,432,646,853,1063,1268,1536]
const KEYS=[1,210,420,628,837,1045,1253]
enum { EXEMPT=6, FINISHED, PENDING, COPIED, MISSING, RESET, BLANK, DISPLAY }
const TEAL=Color("38685f")
const PALE=Color("ede0b8")
const FRAME=Color("142722")
const METAL_EDGE=Color("b0b5a3")
const MINT=Color("77efc9")
const AMBER=Color("ffc161")
const COOL=Color("ff8350")
const STANDBY=Color("50645c")
var dies={}
var lenses={}
var panels={}

func stock(part: String,variant=0) -> ArrayMesh:
	var key=part+str(variant)
	if not dies.has(key):
		var b=Die.new()
		match part:
			"record": b.record(variant)
			"meter": b.meter(variant==1)
			"rotor": b.rotor()
			"pointer": b.pointer()
			"lamp": b.signal_glass(variant)
		dies[key]=b.bake()
	return dies[key]

func lens(tint: Color) -> StandardMaterial3D:
	if not lenses.has(tint):
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=tint
		lenses[tint]=mat
	return lenses[tint]

func selectors(switches: Dictionary):
	# FieldDevices still drives knob.get_child(0).rotation.y in quarter
	# turns. A radial pointer rather than a centred stripe distinguishes
	# 0 from 2 and 1 from 3. Positive turns read clockwise from twelve.
	for knob in switches.knobs:
		knob.mesh=stock("rotor")
		knob.rotation.x=-PI*.5
		knob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		knob.visibility_range_end=9.
		var needle=knob.get_child(0)
		needle.mesh=stock("pointer")
		needle.position.y=-.044
		needle.visibility_range_end=9.
		needle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func stock_rect(index: int) -> Rect2i:
	return Press.tile([0,512,1024],ROWS,index).grow(-4)

func fit(label: Label3D,index: int,note: bool,switches: Dictionary):
	var body=MeshInstance3D.new()
	body.name="ServiceRecord" if note else "Calibration"
	if note:
		# The first record is cantilevered off the reception jamb; the
		# last is on the shallower return outside the verification room.
		body.mesh=stock("record",index if index in [0,5] else 1)
	else:
		body.mesh=stock("meter",index%2)
		selectors(switches)
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.visibility_range_end=16.
	label.add_child(body)
	if not note: body.global_transform=switches.root.global_transform
	label.font_size=34
	label.pixel_size=.00154
	label.line_spacing=-2.
	label.double_sided=false
	label.visibility_range_end=15.
	# Retain the complete caption as the registry's text and visibility
	# anchor. Only the readout embedded in the panel renders its values.
	label.layers=0
	var lamp=MeshInstance3D.new()
	lamp.name="Witness"
	lamp.position=Vector3(.215,.26,.015) if note else Vector3(-.221,.26,.015)
	lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.visibility_range_end=14.
	body.add_child(lamp)
	var panel={"lamp":lamp}
	var ink=Label3D.new()
	ink.font=label.font; ink.font_size=48; ink.outline_size=0
	ink.line_spacing=-6; ink.double_sided=false
	ink.visibility_range_end=15.
	ink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(ink)
	panel.ink=ink
	if note:
		Press.number(body,Vector3(-.137,.145,.002),Vector2(.112,.074),index)
		Press.face(body,Vector3(.060,.145,.002),Vector2(.261,.094),PUNCH,Rect2i(632,824,614,230))
		panel.field=Press.face(body,Vector3(0,-.010,.001),Vector2(.389,.199),SERVICE,stock_rect(BLANK),Basis.IDENTITY,.32)
		panel.status=Press.face(body,Vector3.ZERO,Vector2(.209,.081),SERVICE,stock_rect(PENDING))
		ink.position=Vector3(0,-.010,.0025)
		ink.modulate=Color("202e2b")
		ink.pixel_size=(.049 if index%2==0 else .039)/48.
	else:
		Press.face(body,Vector3(0,.161,.001),Vector2(.362,.1),SERVICE,stock_rect(index))
		for i in 3:
			var legend=Press.tile(KEYS,[683,815],i+3*(index%2))
			Press.face(body,Vector3((i-1)*.15,-.25,-.005),Vector2(.085,.052),PUNCH,legend)
		panel.status=Press.face(body,Vector3(0,.047,.001),Vector2(.303,.105),SERVICE,stock_rect(MISSING))
		panel.field=Press.face(body,Vector3(0,.047,.001),Vector2(.316,.103),SERVICE,stock_rect(DISPLAY),Basis.IDENTITY,.38)
		panel.reset=Press.face(body,Vector3(.163,.047,.001),Vector2(.14,.059),SERVICE,stock_rect(RESET))
		if index%2==0:
			panel.contacts=Press.face(body,Vector3.ZERO,Vector2(.142,.047),PUNCH,Rect2i(6,1072,610,172))
		ink.pixel_size=.043/48.
		ink.modulate=PALE
	for part in body.get_children():
		if part!=lamp: part.visibility_range_end=15.
	panels[label]=panel

func readout(panel: Dictionary,note: bool,job: Dictionary,cooling: bool,value: String):
	var active=job.active and job.seen and not job.done
	var status=EXEMPT if not job.active else FINISHED if job.done else MISSING if not note else COPIED if job.seen else PENDING
	panel.status.visible=note or not active
	if panel.status.visible: Press.change(panel.status,SERVICE,stock_rect(status),.32)
	panel.field.visible=active
	panel.ink.text=value if active else ""
	if note:
		panel.status.position=Vector3(0,-.159 if active else -.045,.002)
		panel.status.scale=Vector3.ONE*(1. if active else 1.5)
		return
	panel.reset.visible=active and cooling
	var x=-.074 if cooling else 0.
	panel.field.position.x=x
	if panel.has("contacts"):
		panel.contacts.visible=active
		panel.contacts.position=Vector3(x-.065,.047,.002)
		x+=.08
	panel.ink.position=Vector3(x,.047,.0025)

func update(label: Label3D,index: int,note: bool,job: Dictionary,cooling: bool,switches: Dictionary,value: String):
	if not panels.has(label): fit(label,index,note,switches)
	var panel=panels[label]
	readout(panel,note,job,cooling,value)
	var lamp=panel.lamp
	var tint=STANDBY if not job.active else MINT if job.done else AMBER if not job.seen else COOL if cooling and not note else MINT
	# A balance bank reports only actual dial positions. Never display the
	# requested settings, or count coincidental matches as accepted progress.
	var steps=0
	if not note and index%2==0 and job.active and job.seen:
		steps=3 if job.done else job.step
	lamp.mesh=stock("lamp",steps)
	lamp.material_override=lens(tint)

class Die extends "res://scripts/campaign/casting_surface.gd":
	const TICKET=GLAZE

	func surface(finish: int) -> StandardMaterial3D:
		var m=super.surface(finish)
		if finish==TICKET:
			# The pale sheet lies over a low-output reader.
			m.roughness=.86
			m.emission_enabled=true
			m.emission=PALE
			m.emission_energy_multiplier=.36
		return m

	func fasten(at: Vector3,angle: float):
		rod(at,at+Vector3.BACK*.004,.008,METAL_EDGE,ZINC,10)
		box(at+Vector3.BACK*.004,Vector3(.011,.002,.001),FRAME,PAINT,Basis(Vector3.BACK,angle))

	func casework(mount_kind: int):
		# Local zero is the existing label surface, 45 mm ahead of the
		# baked block. The block stays intact for the sealed story shift.
		if mount_kind==0:
			box(Vector3(-.245,0,-.148),Vector3(.084,.503,.12),TEAL,IRON)
			for side in [-1,1]:
				box(Vector3(-.047,.189*side,-.114),Vector3(.454,.06,.035),METAL_EDGE,ZINC)
		else:
			var wall=-.157 if mount_kind==5 else -.257
			box(Vector3(0,0,(wall-.082)*.5),Vector3(.539,.544,-.082-wall),TEAL,IRON)
			box(Vector3(0,0,wall+.007),Vector3(.566,.566,.016),FRAME)
		casting(Vector3(0,0,-.061),Vector3(.601,.604,.104),.026,IRON,TEAL)
		for side in [-1,1]:
			box(Vector3(side*.297,0,-.045),Vector3(.009,.528,.012),METAL_EDGE,ZINC)
			fasten(Vector3(side*.274,-.272,-.01),side*.58)
			fasten(Vector3(side*.274,.272,-.01),side*1.23)

	func record(variant: int):
		casework(variant)
		# A perforated duplicate feeds under the spring clip into the
		# serrated lower lip. Keep a clear 400 x 420 mm writing field.
		box(Vector3(0,0,-.009),Vector3(.511,.464,.008),FRAME)
		box(Vector3(0,0,-.003),Vector3(.468,.457,.004),PALE,TICKET)
		for side in [-1,1]:
			box(Vector3(.203*side,0,-.0008),Vector3(.0017,.449,.0008),Color("b37750"))
			for i in 14:
				box(Vector3(.22*side,(i-6.5)*.031,-.0006),Vector3(.009,.012,.00085),FRAME)
			rod(Vector3(.135*side,.242,.009),Vector3(.16*side,.242,.009),.023,METAL_EDGE,ZINC,14)
			box(Vector3(.153*side,.263,-.001),Vector3(.053,.052,.039),TEAL,IRON)
			box(Vector3(.148*side,.216,.018),Vector3(.022,.037,.009),METAL_EDGE,ZINC,Basis(Vector3.RIGHT,.24))
		rod(Vector3(-.146,.244,.015),Vector3(.146,.244,.015),.014,METAL_EDGE,ZINC,14)
		box(Vector3(0,.226,.026),Vector3(.252,.028,.018),METAL_EDGE,ZINC,Basis(Vector3.RIGHT,-.31))
		box(Vector3(0,-.229,.013),Vector3(.52,.032,.056),FRAME)
		box(Vector3(0,-.254,.042),Vector3(.466,.029,.006),PALE,TICKET,Basis(Vector3.RIGHT,-.33))
		for j in 22:
			box(Vector3((j-10.5)*.021,-.242,.043),Vector3(.012,.012,.005),METAL_EDGE,ZINC,Basis(Vector3.BACK,.785))
		box(Vector3(.215,.26,.002),Vector3(.065,.037,.024),FRAME)

	func meter(balance: bool):
		casework(1)
		casting(Vector3(0,.099,-.01),Vector3(.533,.266,.01),.018,ZINC)
		box(Vector3(0,.099,-.002),Vector3(.502,.246,.002),Color("0d201e"))
		# Return the bezel around, not across, the actual text plane.
		for x in [-.255,.255]:
			box(Vector3(x,.098,.006),Vector3(.016,.246,.019),FRAME)
		for y in [-.023,.221]:
			box(Vector3(0,y,.005),Vector3(.5,.013,.019),FRAME)
		box(Vector3(-.221,.26,.002),Vector3(.066,.037,.024),FRAME)
		for i in 3:
			var p=Vector3((i-1)*.15,-.15,.002)
			turn(p,[Vector2(.066,-.014),Vector2(.066,.001),Vector2(.062,.005),Vector2(.036,.005),Vector2(.036,-.013)],FRAME,PAINT,24,FACE)
			for j in (16 if balance else 8):
				var a=j*TAU/(16 if balance else 8)
				var major=j%(4 if balance else 2)==0
				var axis=Basis(Vector3.BACK,-a)
				box(p+axis.y*.054+Vector3.BACK*.005,Vector3(.005 if major else .002,.012 if major else .007,.002),PALE,PAINT,axis)
			if not balance:
				box(Vector3((i-1)*.065,.26,.001),Vector3(.058,.03,.022),FRAME)
		for j in 7: box(Vector3(.14+.016*j,.26,-.008),Vector3(.008,.036,.005),FRAME)

	func rotor():
		turn(Vector3.ZERO,[Vector2(0,-.043),Vector2(.029,-.043),Vector2(.036,-.036),Vector2(.036,-.014),Vector2(.039,-.011),Vector2(.039,.001),Vector2(0,.001)],Color.WHITE,PAINT,16)
		for i in 12:
			var axis=Basis(Vector3.UP,i*PI/6.)
			box(axis.z*.036-Vector3.UP*.025,Vector3(.004,.02,.004),Color.WHITE,PAINT,axis)

	func pointer():
		box(Vector3(0,0,.016),Vector3(.006,.004,.031),Color.WHITE)
		box(Vector3(0,0,.029),Vector3(.011,.004,.005),Color.WHITE)

	func signal_glass(steps: int):
		box(Vector3.ZERO,Vector3(.051,.021,.006),Color.WHITE)
		for i in steps:
			box(Vector3(.221+(i-1)*.065,0,0),Vector3(.049,.019,.006),Color.WHITE)
