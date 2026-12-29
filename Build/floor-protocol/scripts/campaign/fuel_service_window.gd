extends "res://scripts/campaign/route_objects.gd"
## B02's walk-up counter. The hatch origin is on the sill, directly behind
## five_fuel_counter. Keep all stock in this frame even when V8 moves the lots.
const SILL=Vector3(-110.8,1.30,15.59)
const Livery=preload("res://scripts/campaign/petrol_eaves.gd")
const LACQUER=Livery.OXIDE
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")

static func install(map: Node3D,offset: Vector3):
	# The station is a street landmark even outside the collection shift.
	Livery.install(map)
	var b=new()
	b.joinery()
	var host=b.mount(map,"CashWindow",1,0.)
	host.position=SILL+offset
	b.glazing(map,host)
	b.counter(map,host)
	b.workstation(map,host)
	preload("res://scripts/campaign/till_boom.gd").install(map,host)

# Reuse imported vertices, atlases and finishes, never the donor's collision,
# scripts or shop-specific visibility. Centre before fitting to a new rebate.
func stock(map: Node3D,host: Node3D,path: String,key: String,center: Vector3,size: Vector3,rotation=Basis.IDENTITY) -> MeshInstance3D:
	var source=map.get_node("Buildings/"+path) as MeshInstance3D
	var instance=MeshInstance3D.new()
	instance.name=key
	instance.mesh=source.mesh
	for i in source.mesh.get_surface_count():
		instance.set_surface_override_material(i,source.get_active_material(i))
	var basis=map.global_basis.inverse()*source.global_basis
	var bounds=Transform3D(basis,Vector3.ZERO)*source.get_aabb()
	basis=rotation*basis.scaled(size/bounds.size)
	instance.transform=Transform3D(basis,center-basis*source.get_aabb().get_center())
	host.add_child(instance)
	return instance

func glazing(map: Node3D,host: Node3D):
	# The original sheet keeps its body, so neither line-of-sight rules nor
	# player collision change. Separate panes leave the hand-off clear.
	map.get_node("Buildings/B02/Glass_003").hide()
	var glass=ShaderMaterial.new()
	glass.shader=preload("res://shaders/building_window.gdshader")
	glass.set_shader_parameter("opacity",.092)
	glass.set_shader_parameter("weathering",.19)
	# Recess the two fixed panes into slim timber liners. The raised sash
	# rides on the customer side, forward of the original glazing plane.
	var liner=map.get_node("Buildings/B03/Window_frame_03").get_active_material(0).duplicate()
	liner.albedo_color=Color("a9a5a0")
	for row in [
		["Till",Vector3(-.815,.595,0),Vector2(.60,1.19)],
		["Radio",Vector3(1.33,.595,0),Vector2(1.616,1.19)],
		["Raised",Vector3(.003,.98,.073),Vector2(1.04,.42)],
		["Transom",Vector3(.513,1.714,0),Vector2(3.248,1.066)]
	]:
		var key=row[0]; var center=row[1]; var size=row[2]
		match key:
			"Transom":
				stock(map,host,"B09/Frame_Windows_10","TransomFrame",center,Vector3(size.x,size.y,.117))
			"Raised":
				stock(map,host,"B09/Frame_Windows_06","RaisedFrame",center,Vector3(.095,size.y,size.x),Basis(Vector3.UP,PI/2))
			_:
				var frame=stock(map,host,"B03/Window_frame_03",key+"Frame",center,Vector3(size.x,size.y,.13))
				frame.material_override=liner
		var pane=stock(map,host,"B02/Glass_003",key+"Pane",center,Vector3(size.x-.014,size.y-.03,.014))
		pane.material_override=glass
		pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stock(map,host,"B03/Blinds_03_001","Slats",Vector3(.513,1.79,-.112),Vector3(3.216,.855,.001))

func counter(map: Node3D,host: Node3D):
	# The laundry till faces opposite ways in the two layouts. Its keys
	# should face the attendant inside, not the customer behind the glass.
	var till=map.get_node("Buildings/B04/Cash_register")
	var yaw=(map.global_basis.inverse()*till.global_basis).orthonormalized().get_euler().y
	stock(map,host,"B04/Cash_register","Till",Vector3(-.823,.269,-.355),Vector3(.39,.342,.43),Basis(Vector3.UP,1.81-yaw))
	stock(map,host,"B03/Tray","ChangeTray",Vector3(-.127,.018,.189),Vector3(.403,.036,.283))
	stock(map,host,"B05/Payment_Terminal","CardReader",Vector3(.316,.083,.245),Vector3(.246,.025,.146),Basis(Vector3.RIGHT,.32)*Basis(Vector3.UP,PI/2))
	var sign=Label3D.new()
	sign.name="ServiceSign"; sign.font=FONT; sign.font_size=80; sign.pixel_size=.00116
	sign.text="值 班 窗 口"; sign.outline_size=0; sign.modulate=PAPER
	sign.position=Vector3(0,.991,.148)
	host.add_child(sign)
	var lamp=task_light(host,Vector3(-.29,1.136,-.108),2.36,1.62)
	lamp.spot_angle=65
	lamp.light_specular=.48

func workstation(map: Node3D,host: Node3D):
	# The old monitor was at the attendant's head. Face the original screen
	# and keyboard down the length of the bench, behind the hand-off point.
	# Move intact nodes so each collider follows its own tabletop prop.
	for item in [
		["Management_009",Vector2(-.10,-1.874),-PI/2],
		["Management_006",Vector2(-.184,-1.575),0.],
		["Management_007",Vector2(.143,-1.586),0.],
		["Management_002",Vector2(.045,-1.147),0.],
		# Shelf and backing move together, clear of the clerk's shoulder.
		["Candy_002",Vector2(-.444,-1.032),0.],
		["Candy_005",Vector2(-.435,-1.2346),0.],
		["Candy_003",Vector2(-.389,-.535),0.]
	]:
		var node=map.get_node("Buildings/B02/"+item[0])
		var local=host.global_transform.affine_inverse()*node.global_transform
		var original=(local*node.get_aabb()).get_center()
		local.basis=Basis(Vector3.UP,item[2])*Basis(Vector3.RIGHT,-PI/2)*Basis.from_scale(local.basis.get_scale())
		local.origin=Vector3(item[1].x,original.y,item[1].y)-local.basis*node.get_aabb().get_center()
		node.global_transform=host.global_transform*local

func joinery():
	# Flush return on the inside for the register. The battery and tester
	# already occupy the centre of the interior bench in D2-03.
	soft(Vector3(-.813,-.034,-.406),Vector3(.60,.068,.537),.018,LACQUER)
	soft(Vector3(-.816,.049,-.353),Vector3(.583,.098,.531),.014,RUBBER)
	soft(Vector3(-.284,-.033,.139),Vector3(1.687,.066,.553),.026,STEEL,METAL)
	soft(Vector3(-.284,-.029,.149),Vector3(1.69,.031,.551),.027,LACQUER)
	box(Vector3(-.284,-.011,.416),Vector3(1.635,.006,.003),BRASS,METAL)
	# Sight stripes on the fixed panes; the forecourt intercom sits in front.
	for span in [[-.815,.58],[1.33,1.576]]:
		box(Vector3(span[0],.514,.009),Vector3(span[1],.037,.002),LACQUER)
		box(Vector3(span[0],.481,.009),Vector3(span[1],.014,.002),Livery.WHITE)
	# Pair of sash channels and a bent steel pull on the raised leaf.
	for side in [-1,1]:
		var x=.517*side
		box(Vector3(x,.595,.059),Vector3(.053,1.19,.149),LACQUER)
		box(Vector3(x,.595,.134),Vector3(.012,1.18,.007),STEEL,METAL)
		for y in [.077,1.118]: rod(Vector3(x,y,.136),Vector3(x,y,.143),.012,STEEL)
		rod(Vector3(side*.197,.81,.104),Vector3(side*.197,.81,.207),.013,STEEL)
	rod(Vector3(-.21,.81,.196),Vector3(.21,.81,.196),.015,STEEL)
	rod(Vector3(-.147,.81,.196),Vector3(.147,.81,.196),.018,RUBBER,PAINT)
	soft(Vector3(0,.99,.125),Vector3(.677,.03,.168),.019,Livery.RED,PAINT,FACE)
	for side in [-1,1]:
		rod(Vector3(side*.304,.99,.078),Vector3(side*.304,.99,.145),.009,BRASS)
	box(Vector3(.513,1.189,-.108),Vector3(3.23,.075,.149),LACQUER)
	box(Vector3(-.29,1.143,-.108),Vector3(1.44,.026,.088),IVORY)
	# Non-slip insert on the floor of the metal tray and a cabled POS cradle.
	soft(Vector3(-.127,.014,.189),Vector3(.366,.004,.248),.017,LACQUER)
	for i in 3:
		var at=Vector3(-.214+.064*i,.016,.136+.031*(i%2))
		rod(at,at+Vector3.UP*.004,.018,BRASS if i==1 else STEEL,METAL,20)
	soft(Vector3(.316,.013,.245),Vector3(.133,.026,.19),.023,RUBBER)
	soft(Vector3(.316,.057,.226),Vector3(.131,.04,.191),.019,RUBBER,PAINT,Basis(Vector3.RIGHT,.32))
	tube([Vector3(.316,.11,.134),Vector3(.316,.107,.092),Vector3(.321,.065,.054),Vector3(.385,.016,.056),Vector3(.472,.01,.055),Vector3(.505,.01,.062)],.006,INK,PAINT)
