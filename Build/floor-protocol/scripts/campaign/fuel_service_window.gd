extends "res://scripts/campaign/route_objects.gd"
## B02's walk-up counter. The hatch origin is on the sill, directly behind
## five_fuel_counter. Keep all stock in this frame even when V8 moves the lots.
const SILL=Vector3(-110.8,1.30,15.59)
const Livery=preload("res://scripts/campaign/petrol_eaves.gd")
const LACQUER=Livery.OXIDE
const Notices=preload("res://scripts/campaign/service_counter_cards.gd")
const SLEEVE=Vector3(-.858,.38,.016)
const PRICES=Vector3(1.302,.38,.016)
const STONE=Color("d3cfc3")
const ALLOY=Color("a6a8a6")
const MAT_TOP=.046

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
	var moving=new()
	moving.sash()
	var leaf=moving.mount(host,"SlidingSash",1,0.)
	var slider=glass.duplicate()
	slider.set_shader_parameter("opacity",.235)
	slider.set_shader_parameter("glass_tint",Color("9ebbc6"))
	slider.set_shader_parameter("weathering",.27)
	# The sliding leaf parks on the shop side of the fixed return. Neither
	# it nor the handle hangs over the employee or the hand-off.
	for row in [
		["Till",Vector3(-.858,.61,0),Vector2(.50,1.13)],
		["Radio",Vector3(1.376,.61,0),Vector2(1.502,1.13)],
		["Sliding",Vector3(1.252,.61,-.064),Vector2(1.25,1.13)],
		["Transom",Vector3(.513,1.714,0),Vector2(3.248,1.066)]
	]:
		var key=row[0]; var center=row[1]; var size=row[2]
		if key=="Transom":
			stock(map,host,"B09/Frame_Windows_10","TransomFrame",center,Vector3(size.x,size.y,.117))
		var pane=stock(map,leaf if key=="Sliding" else host,"B02/Glass_003",key+"Pane",center,Vector3(size.x-.014,size.y-.03,.014))
		pane.material_override=slider if key=="Sliding" else glass
		pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sign=new()
	sign.after_hours()
	var card=sign.mount(leaf,"AfterHours")
	card.position=Vector3(1.252,.352,-.089)
	Notices.plate(card,"Closed",Vector3(0,0,.009),Vector2(.501,.132),Notices.FUEL,Notices.CLOSED)
	leaf.position.x=Notices.SHUT
	stock(map,host,"B03/Blinds_03_001","Slats",Vector3(.513,1.79,-.112),Vector3(3.216,.855,.001))

func counter(map: Node3D,host: Node3D):
	# The donor register faces opposite ways in the two layouts.
	var till=map.get_node("Buildings/B04/Cash_register")
	var yaw=(map.global_basis.inverse()*till.global_basis).orthonormalized().get_euler().y
	stock(map,host,"B04/Cash_register","Till",Vector3(-.909,.201,-.39),Vector3(.325,.322,.388),Basis(Vector3.UP,1.69-yaw))
	stock(map,host,"B05/Payment_Terminal","CardReader",Vector3(1.223,-.034,-.334),Vector3(.205,.026,.123),Basis(Vector3.UP,-PI*.5))
	# Preserve the enquiry plate's centre: it is also the original ray anchor.
	Notices.plate(host,"ServiceSign",SLEEVE+Vector3(0,.045,.008),Vector2(.393,.105),Notices.FUEL,"社区领取")
	Notices.plate(host,"CollectionState",SLEEVE+Vector3(0,-.057,.008),Vector2(.393,.088),Notices.FUEL,Notices.COLLECTION)
	Notices.plate(host,"PriceSign",PRICES+Vector3(0,.045,.008),Vector2(.393,.105),Notices.FUEL,"备件询价")
	Notices.plate(host,"PriceState",PRICES+Vector3(0,-.057,.008),Vector2(.393,.088),Notices.FUEL,"外场结账")
	var lamp=task_light(host,Vector3(-.29,1.136,-.108),2.36,1.62)
	lamp.spot_angle=65
	lamp.light_specular=.48

func workstation(map: Node3D,host: Node3D):
	# The imported 4.4 m checkout used to run straight through the clerk.
	# Shift the bench and its stock as intact nodes (including collisions),
	# leaving the overhead monitor and the pillar's original mount in place.
	var shop=map.get_node("Buildings/B02")
	var frame=host.global_transform.affine_inverse()
	var bench=shop.get_node("Management")
	var shift=.973-(frame*bench.global_transform*bench.get_aabb()).get_center().x
	var centres={
		"Management_009":Vector2(.856,-1.98),
		"Management_002":Vector2(.858,-1.536),
		"Pack_lighters":Vector2(1.214,-2.217),
		"Gadgets_01":Vector2(1.208,-.91)
	}
	for key in ["Management","Management_001","Management_002","Management_003","Management_004","Management_005",
			"Management_006","Management_007","Management_009","Management_010","Management_011","Gadgets","Gadgets_01",
			"Candy","Candy_001","Candy_002","Candy_003","Candy_004","Candy_005","Pack_lighters"]:
		var node=shop.get_node(key)
		var local=frame*node.global_transform
		if centres.has(key):
			var at=centres[key]
			var height=(local*node.get_aabb()).get_center().y
			if key=="Management_009":
				local.basis=Basis(Vector3.RIGHT,-PI/2)*Basis.from_scale(local.basis.get_scale())
			local.origin=Vector3(at.x,height,at.y)-local.basis*node.get_aabb().get_center()
		else:
			local.origin.x+=shift
		node.global_transform=host.global_transform*local

func sash():
	for side in [-1.,1.]:
		var x=1.252+side*.604
		box(Vector3(x,.61,-.064),Vector3(.042,1.14,.046),ALLOY,METAL)
		box(Vector3(x-side*.023,.61,-.064),Vector3(.006,1.09,.027),RUBBER)
	for y in [MAT_TOP+.019,1.153]:
		box(Vector3(1.252,y,-.064),Vector3(1.21,.038,.046),ALLOY,METAL)
	# Continue the safety band across the moving glass. The lock stile
	# laps the jamb; offset the pull into the light, not behind the post.
	box(Vector3(1.252,.61,-.056),Vector3(1.158,.032,.002),LACQUER)
	box(Vector3(1.252,.584,-.056),Vector3(1.158,.009,.002),Livery.WHITE)
	box(Vector3(.699,.456,-.064),Vector3(.066,.291,.042),STEEL,METAL)
	soft(Vector3(.697,.456,-.041),Vector3(.046,.006,.237),.015,RUBBER,PAINT,FACE)
	for y in [.342,.57]:
		rod(Vector3(.703,y,-.088),Vector3(.703,y,-.038),.012,STEEL,METAL,8)
		rod(Vector3(.703,y,-.088),Vector3(.756,y,-.145),.014,STEEL)
	rod(Vector3(.756,.332,-.145),Vector3(.756,.58,-.145),.017,INK,PAINT,12)

func after_hours():
	# A pressed back and two eyelets on the shop side. The hook reaches
	# the inside of the moving pane, not the stationary return beyond it.
	soft(Vector3.ZERO,Vector3(.521,.015,.151),.012,ALLOY,METAL,FACE)
	soft(Vector3(0,0,-.007),Vector3(.493,.005,.122),.01,LACQUER,PAINT,FACE)
	var hook=Vector3(0,.191,-.013)
	rod(hook,hook+Vector3.BACK*.031,.008,STEEL)
	rod(hook+Vector3.BACK*.026,hook+Vector3.BACK*.031,.024,RUBBER,PAINT,16)
	rod(hook-Vector3.BACK*.005,hook+Vector3.BACK*.002,.013,BRASS)
	for x in [-.203,.203]:
		var eye=Vector3(x,.058,-.013)
		rod(eye-Vector3.BACK*.004,eye+Vector3.BACK*.011,.009,BRASS)
		rod(eye,hook,.003,RUBBER,PAINT,6)

func pocket(at: Vector3):
	# Back-to-glass pads, folded side returns and a narrow shelf for the
	# removable lower insert. The screw heads remain visible from the till.
	soft(at,Vector3(.423,.01,.22),.012,ALLOY,METAL,FACE)
	soft(at+Vector3(0,0,.005),Vector3(.405,.004,.21),.007,RUBBER,PAINT,FACE)
	for side in [-1.,1.]:
		var edge=at+Vector3(.204*side,0,0)
		box(edge+Vector3(0,0,.006),Vector3(.01,.201,.009),STEEL,METAL)
		for y in [-.081,.081]:
			var pad=at+Vector3(.166*side,y,0)
			rod(pad+Vector3.FORWARD*.0085,pad,.016,RUBBER,PAINT,12)
			rod(pad+Vector3.FORWARD*.009,pad+Vector3.FORWARD*.008,.008,ALLOY)
			rod(edge+Vector3(0,y,.009),edge+Vector3(0,y,.012),.004,BRASS)
	for y in [-.104,-.01,.101]:
		box(at+Vector3(0,y,.007),Vector3(.401,.004,.007),ALLOY,METAL)

func joinery():
	# One continuous stone sill. The projection stops short of the original
	# outer lip; brackets take it back to the wall rather than a cash slot.
	soft(Vector3(-.176,.008,.142),Vector3(1.87,.064,.542),.023,STONE)
	box(Vector3(-.176,-.016,.412),Vector3(1.814,.009,.006),ALLOY,METAL)
	soft(Vector3(-.118,MAT_TOP-.003,.134),Vector3(.809,.006,.514),.018,Color("697371"))
	for x in [-.849,.503]:
		box(Vector3(x,-.147,.108),Vector3(.043,.25,.022),ALLOY,METAL)
		box(Vector3(x,-.034,.234),Vector3(.044,.021,.277),ALLOY,METAL)
		rod(Vector3(x,-.254,.109),Vector3(x,-.034,.331),.013,ALLOY)
	# Side return closes the gap under the right pane.
	box(Vector3(1.445,.008,.009),Vector3(1.38,.064,.272),STONE)
	for x in [-1.094,-.606,.62,2.119]:
		box(Vector3(x,.608,0),Vector3(.04,1.142,.064),ALLOY,METAL)
	# The lower bead is interrupted by the transfer mat, not a trip rail.
	for span in [[-.85,.51],[1.37,1.525]]:
		for y in [.059,1.153]: box(Vector3(span[0],y,0),Vector3(span[1],.038,.061),ALLOY,METAL)
		box(Vector3(span[0],.61,.009),Vector3(span[1],.032,.002),LACQUER)
		box(Vector3(span[0],.584,.009),Vector3(span[1],.009,.002),Livery.WHITE)
	box(Vector3(.513,1.189,-.073),Vector3(3.23,.075,.206),ALLOY,METAL)
	box(Vector3(-.29,1.143,-.108),Vector3(1.44,.026,.088),IVORY)
	for at in [SLEEVE,PRICES]: pocket(at)
	# Register, terminal and the clerk's cup all live behind glass.
	box(Vector3(-.911,-.582,-.359),Vector3(.373,1.15,.473),Color("878577"))
	soft(Vector3(-.907,.016,-.362),Vector3(.407,.048,.505),.014,STONE)
	soft(Vector3(1.223,-.0585,-.334),Vector3(.134,.023,.212),.013,RUBBER)
	tube([Vector3(1.226,-.043,-.429),Vector3(1.25,-.064,-.484),Vector3(1.396,-.064,-.51),Vector3(1.449,-.102,-.51),Vector3(1.444,-.277,-.51)],.005,INK)
	mug(Vector3(1.019,-.07,-.307),Livery.WHITE,-.86)
