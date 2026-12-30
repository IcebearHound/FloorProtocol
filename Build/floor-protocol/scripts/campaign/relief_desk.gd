extends "res://scripts/campaign/october88_cast.gd"
## The page that took a signature in the seventh-floor office. It lies in
## the space between the two trays, without covering either picking volume.
const Press=preload("res://scripts/campaign/backline_press.gd")
const Steam=preload("res://shaders/registry_glow.gdshader")
const LEAF=Vector3(0,1.239,.274)
const CUP=Vector3(-1.364,1.054,.376)
const LINE=Vector3(1.366,1.057,.241)
var desk: Node3D
var sheet: Node3D
var slip
var steam: ShaderMaterial
var contact: StandardMaterial3D
var last_step=-1

func install(parent: Node3D,counter: Node3D):
	desk=pivot(parent,"PreviousShift",counter.global_position,counter.global_rotation.y)
	desk.scale.x=counter.scale.x
	sheet=pivot(desk,"Original",LEAF)
	sheet.rotation.x=-.54
	var rest=preload("res://scripts/campaign/october88_cast.gd").new()
	rest.casting(Vector3(0,0,-.009),Vector3(.552,.364,.021),.017,COPPER)
	rest.casting(Vector3(0,0,.001),Vector3(.538,.356,.006),.011,IRON,NIGHT)
	rest.attach(sheet,"Easel")
	for side in [-1,1]:
		var here=LEAF+Vector3(side*.208,0,-.026)
		rod(here,here+Vector3(0,-.181,-.108),.013,Color.WHITE,COPPER,14)
		rod(here+Vector3(0,-.181,-.11),here+Vector3(0,-.181,.134),.012,NIGHT,IRON,12)
	cup()
	patch()
	attach(desk,"AfterHours")

func cup():
	# Blue rim, folded white handle, two glaze chips and a tea stain.
	var profile=[Vector2(.0,.004),Vector2(.076,.004),Vector2(.081,.012),
		Vector2(.084,.156),Vector2(.079,.158),Vector2(.076,.009),Vector2(.0,.009)]
	turn(CUP,profile,CREAM,GLAZE,48)
	turn(CUP,[Vector2(.084,.148),Vector2(.088,.154),Vector2(.088,.159),
		Vector2(.081,.162),Vector2(.077,.156),Vector2(.078,.15)],BLUE,GLAZE,48)
	for i in 2:
		var path=PackedVector3Array()
		for j in 21:
			var a=PI*j/20.
			path.append(CUP+Vector3(-.081-.063*sin(a),.084+.048*cos(a),-.006+i*.012))
		sweep(path,.009,CREAM,GLAZE,12)
	for x in [.036,-.018]:
		var chip=CUP+Vector3(x,.156,sqrt(.086*.086-x*x))
		rod(chip,chip+Vector3.BACK*.003,.0049 if x>0 else .0026,NIGHT,IRON,7)
	turn(CUP,[Vector2(.078,.126),Vector2(.075,.123),Vector2(.0,.123)],Color("76361c"),GLAZE,44)
	turn(CUP+Vector3(.091,.0,-.014),[Vector2(.069,.0013),Vector2(.071,.0014),Vector2(.074,.001)],Color("91562d"),WOOD,40)
	letters(desk,CUP+Vector3(0,.08,.086),"07",.044,BLUE)
	# Same heat distortion and cadence as the actual mug on the main menu.
	steam=ShaderMaterial.new()
	steam.shader=Steam; steam.set_shader_parameter("kind",2)
	var vapour=MeshInstance3D.new()
	var card=QuadMesh.new()
	card.size=Vector2(.194,.287); card.material=steam
	vapour.mesh=card
	vapour.position=CUP+Vector3(0,.28,0)
	vapour.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk.add_child(vapour)

func patch():
	# The town service has been pulled. The haunted duplicate still has
	# a patch cord. The two terminals never share the same indicator.
	casting(LINE+Vector3(0,.14,0),Vector3(.342,.279,.153),.032,IRON,BLUE)
	casting(LINE+Vector3(0,.136,.078),Vector3(.316,.248,.012),.017,COPPER)
	casting(LINE+Vector3(0,.136,.086),Vector3(.301,.234,.008),.012,IRON,NIGHT)
	for i in 2:
		var x=-.073+.146*i
		var socket=LINE+Vector3(x,.12,.092)
		rod(socket,socket+Vector3.BACK*.018,.033,Color.WHITE,COPPER,20)
		rod(socket+Vector3.BACK*.018,socket+Vector3.BACK*.021,.022,Color("120b17"),RUBBER,20)
		var pilot=jewel(desk,socket+Vector3.UP*.087,.017,SILK if i==0 else GOLD)
		pilot.emission_energy_multiplier=0.
		if i==1: contact=pilot
		letters(desk,socket+Vector3(0,-.065,.002),"101" if i==0 else "101 乙",.0315)
	var plug=LINE+Vector3(.073,.12,.114)
	rod(plug,plug+Vector3.BACK*.043,.018,SILK,IRON,18)
	for j in 4:
		var ring=plug+Vector3.BACK*(.016+.006*j)
		rod(ring,ring+Vector3.BACK*.0025,.019,Color.WHITE,COPPER,12)
	var cable=PackedVector3Array()
	for i in 33:
		var u=PI*i/32.
		cable.append(plug+Vector3(.094*(1.-cos(u)),.092*sin(u),.043+.083*sin(u)))
	sweep(cable,.007,SILK,IRON,9)
	var tumbler=pivot(desk,"Echo101",LINE+Vector3(.261,.12,.086))
	var phone=preload("res://scripts/campaign/october88_cast.gd").new()
	phone.rod(Vector3(0,0,-.041),Vector3(0,0,.076),.019,Color.WHITE,COPPER,18)
	phone.rod(Vector3(0,0,-.085),Vector3(0,0,-.031),.029,SILK,IRON,20)
	phone.attach(tumbler,"Sleeve")
	# The return jack goes down through the desk, not into empty space.
	rod(LINE+Vector3(.261,0,.013),LINE+Vector3(.261,.12,.013),.018,SILK,IRON)
	rod(LINE+Vector3(.261,0,.013),LINE+Vector3(.261,.011,.013),.033,Color.WHITE,COPPER,20)

func present(game,file: Dictionary):
	if not file.has("at_desk") or DisplayServer.get_name()=="headless": return
	var now=game.state.elapsed
	var age=maxf(0.,now-file.at_desk)
	var cut=now-file.get("filed",INF) if file.get("choice")=="retire" else -INF
	# The time mark on a real first pass is not the 64-second stair reset.
	var lap=fposmod(age,120.)
	var fade=1.-smoothstep(.08,1.77,cut)
	steam.set_shader_parameter("seconds",lap)
	steam.set_shader_parameter("power",(.86+.14*sin(lap*2.))*fade)
	contact.emission_energy_multiplier=fade*(.33+1.64*(1.-smoothstep(.0,.106,fposmod(lap,.74))))
	if not is_instance_valid(slip):
		slip=Press.new()
		slip.receipt(sheet,.539)
		slip.name="SeventhFloorBook"
		slip.sheet.prepare("measure:relief_book",game.campaign.public,game.state)
	var step=12 if file.has("choice") else floori(12.*smoothstep(.88,2.7,lap))
	if last_step!=step:
		last_step=step
		slip.sheet.signed_part=step/12.
		slip.imprint.queue_redraw()
		slip.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	var audio=game.world.imprint
	audio.play(game,file.at_desk+.91,"desk_pen",desk.to_global(LEAF),-6.)
	audio.play(game,file.at_desk+2.8,"desk_mug",desk.to_global(CUP),-8.)
	if cut>=0. and cut<1.8:
		audio.play(game,file.filed+.104,"bed_ring",desk.to_global(LINE),-7.)
		audio.play(game,file.filed+.319,"bed_ring",desk.to_global(-Vector3.RIGHT*2.15+Vector3.UP*1.5),-12.)
		audio.play(game,file.filed+.654,"handset",desk.to_global(LINE),-6.)
