extends "res://scripts/campaign/casting_surface.gd"
## An installer clips this tester to the top rail, outside the walking line.
## The glass and lamps follow the same order as the Q/R coverage strip.
const PANEL_WIDTH=.462
const SCREEN=Vector3(-.043,.01,.073)
const FACEPLATE=Transform3D(Basis(Vector3.RIGHT,-.35),Vector3(0,.02,.006))

func fix_to(parent: Area3D) -> MultiMeshInstance3D:
	bracket()
	pose=FACEPLATE
	casework()
	var tester=mount(parent,"CoverageTester",1,15.)
	tester.rotation.y=PI
	var indicators=MultiMeshInstance3D.new()
	indicators.name="Channels"
	indicators.transform=FACEPLATE
	indicators.visibility_range_end=15.
	indicators.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plastic=StandardMaterial3D.new()
	plastic.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	plastic.vertex_color_use_as_albedo=true
	plastic.vertex_color_is_srgb=true
	var lens=BoxMesh.new()
	lens.material=plastic
	lens.size=Vector3(.036,.008,.005)
	var cells=MultiMesh.new()
	cells.transform_format=MultiMesh.TRANSFORM_3D
	cells.use_colors=true
	cells.mesh=lens
	cells.instance_count=3*preload("res://scripts/campaign/camera_watch_posts.gd").NAMES.size()
	cells.visible_instance_count=0
	indicators.multimesh=cells
	tester.add_child(indicators)
	return indicators

static func show_channels(indicators: MultiMeshInstance3D,rows: Array):
	var cells=indicators.multimesh
	var index=0
	for i in rows.size():
		var row=rows[i]
		var bars=3 if row[2] else 2 if row[3] else 1
		var tint=Color("75ffd2") if row[2] else Color("ffb648") if row[3] else Color("92a2b0")
		for level in bars:
			var spacing=minf(.052,.26/rows.size())
			var x=(i-(rows.size()-1)*.5)*spacing
			var pos=SCREEN+Vector3(x,-.008+.016*level,0)
			cells.set_instance_transform(index,Transform3D(Basis.from_scale(Vector3(spacing/.052,1,1)),pos))
			cells.set_instance_color(index,tint)
			index+=1
	cells.visible_instance_count=index

func casework():
	casting(Vector3(0,0,-.011),Vector3(PANEL_WIDTH,.248,.121),.032,JADE)
	casting(Vector3(0,0,.036),Vector3(.465,.25,.011),.027,ORANGE)
	casting(Vector3(0,0,.046),Vector3(PANEL_WIDTH,.246,.014),.027,IRON)
	for x in [-.207,.207]:
		for y in [-.098,.098]: stud(Vector3(x,y,.053),.8)
	casting(Vector3(-.043,.028,.055),Vector3(.304,.135,.024),.014,ZINC)
	casting(Vector3(-.043,.028,.066),Vector3(.29,.122,.012),.012,RUBBER)
	# Enamel camera symbol, a short bus below the meter, and speaker grille.
	casting(Vector3(-.151,.059,.073),Vector3(.026,.016,.003),.002,PAINT,BELT)
	box(Vector3(-.133,.059,.073),Vector3(.006,.012,.003),BELT)
	for i in 11:
		box(Vector3(-.108+i*.017,.056,.073),Vector3(.011,.0025,.002),IVORY)
	for i in 9:
		box(Vector3(-.166+i*.016,-.076,.054),Vector3(.007,.037,.005),INK,RUBBER,Basis(Vector3.BACK,-.24))
	casting(Vector3(.042,-.075,.055),Vector3(.113,.027,.006),.008,RUBBER)
	for i in 3:
		casting(Vector3(.005+i*.037,-.075,.062),Vector3(.03,.018,.014),.004,ORANGE if i==0 else ZINC)
	var dial=Vector3(.164,.025,.055)
	rod(dial,dial+Vector3.BACK*.012,.047,SHADE,RUBBER,28)
	rod(dial+Vector3.BACK*.012,dial+Vector3.BACK*.023,.037,Color.WHITE,ZINC,28)
	rod(dial+Vector3.BACK*.023,dial+Vector3.BACK*.036,.033,Color.WHITE,JADE,28)
	box(dial+Vector3(-.006,.014,.037),Vector3(.005,.029,.003),IVORY,PAINT,Basis(Vector3.BACK,.38))
	for i in 9:
		var angle=(i-4)*.52
		box(dial+Vector3(sin(angle),cos(angle),0)*.055,Vector3(.003,.009,.003),IVORY,PAINT,Basis(Vector3.BACK,-angle))
	rod(Vector3(.163,-.071,.053),Vector3(.163,-.071,.064),.021,Color.WHITE,ZINC,18)
	rod(Vector3(.163,-.071,.064),Vector3(.163,-.071,.074),.014,Color.WHITE,ORANGE,18)

func bracket():
	# A02 handrail: 100 mm wide, 23 mm high; the working face looks
	# back across the upstairs landing, not down the open stairs.
	for sign_x in [-1,1]:
		var x=sign_x*.129
		for y in [-.687,-.642]:
			soft(Vector3(x,y,.532),Vector3(.088,.024,.15),.011,Color.WHITE,IRON)
		for z in [.47,.594]:
			rod(Vector3(x,-.704,z),Vector3(x,-.626,z),.006,Color.WHITE,ZINC)
			stud(Vector3(x,-.63,z),.96,Basis.IDENTITY)
		var foot=Vector3(x,-.581,.532)
		var head=Vector3(x,-.075,-.019)
		box(foot-Vector3.UP*.022,Vector3(.045,.066,.06),IVORY,IRON)
		rod(foot,head,.017,Color.WHITE,ZINC,12)
		rod(foot,foot.lerp(head,.33),.023,Color.WHITE,JADE,12)
		rod(foot.lerp(head,.33),foot.lerp(head,.365),.025,Color.WHITE,ORANGE,12)
		for pivot in [foot,head]:
			rod(pivot-Vector3.RIGHT*.032,pivot+Vector3.RIGHT*.032,.038,SHADE,IRON,20)
			rod(pivot-Vector3.RIGHT*.034,pivot+Vector3.RIGHT*.034,.021,Color.WHITE,ZINC,20)
			stud(pivot+Vector3.RIGHT*.034*sign_x,.95,Basis(Vector3.FORWARD,PI*.5*sign_x))
	tube([Vector3(-.17,-.021,-.052),Vector3(-.17,-.157,-.08),Vector3(-.16,-.242,-.012),Vector3(-.14,-.531,.345),Vector3(-.13,-.587,.506)],.007,SHADE,RUBBER)
