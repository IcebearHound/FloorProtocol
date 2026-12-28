extends RefCounted
## In the final street frame, +Z points out of each surveyed wall. Keep
## posters separate from the five-day evidence, triggers and navigation.
const Signs=preload("res://scripts/campaign/shop_signs.gd")
const TRADE=preload("res://assets/fieldwork/street_trade.webp")
const FILM=preload("res://assets/fieldwork/street_film.png")
const GLASS=preload("res://assets/fieldwork/street_glass.webp")
const INK=preload("res://assets/fieldwork/street_ghost.png")
const GLASS_AFTER=preload("res://assets/fieldwork/street_glass_after.png")
const TRADE_AFTER=preload("res://assets/fieldwork/street_trade_after.png")
const MOTION=preload("res://shaders/street_glass.gdshader")
enum { RAIN, WASH, OPTICS, LOCK }
const DEPTH=.087
const POWER=.55

static func plate(sheet: Texture2D,index: int,lamp: Light3D=null) -> ShaderMaterial:
	var front=ShaderMaterial.new()
	front.shader=MOTION
	front.set_shader_parameter("paper",sheet)
	front.set_shader_parameter("backlight",POWER)
	var h=1. if sheet==FILM else .5
	front.set_shader_parameter("crop",Vector4(.5*(index%2),h*floori(index*.5),.5,h))
	if sheet!=FILM:
		front.set_shader_parameter("afterprint",GLASS_AFTER if sheet==GLASS else TRADE_AFTER)
		front.set_shader_parameter("print_id",index if sheet==GLASS else index+4)
		if sheet==GLASS: front.set_shader_parameter("ink",INK)
	if lamp:
		var follow=func(): front.set_shader_parameter("backlight",POWER if lamp.visible else 0.)
		lamp.visibility_changed.connect(follow)
		follow.call()
	return front

static func fit(host: Node3D,key: String,wall: Vector3,yaw: float,width: float,art: Material):
	var at=wall+Vector3.BACK.rotated(Vector3.UP,yaw)*(DEPTH-.012)
	Signs.cabinet(host,key,at,Vector2(width,width*1.5),DEPTH,art)
	var frame=host.get_node(key)
	frame.rotation.y=yaw
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.visibility_range_end=42.
	frame.get_node("Enamel").visibility_range_end=42.

static func install(map: Node3D):
	if map.has_node("StreetAds") or map.get_meta("layout_revision","")!="huaiyin-v6": return
	var host=Node3D.new()
	host.name="StreetAds"
	map.add_child(host)
	# Between the diner blinds, above the laundry bench, and on the left
	# brick pier, clear of both the customer and the opening-hours panel.
	fit(host,"Noodles",Vector3(-98.844,2.07,-77.142),0.,.81,plate(TRADE,0,map.get_node("BreakfastService/Downlight")))
	fit(host,"Laundry",Vector3(-48.67,1.974,-68.913),0.,.955,plate(GLASS,WASH,map.get_node("WashHouse/Downlight")))
	fit(host,"Orange",Vector3(4.05,2.29,-73.65),0.,1.14,plate(TRADE,1))
	fit(host,"Pizza",Vector3(58.308,1.8,-61.868),0.,.78,plate(TRADE,2,map.get_node("BakeHouse/Downlight")))
	# Suspension wires run to the header, clear of both swinging doors.
	var wires=Signs.Metal.new()
	for x in [-.27,.27]:
		wires.rod(Vector3(x,.596,-.049),Vector3(x,1.075,-.049),.008,wires.STEEL,wires.METAL,6)
	wires.mount(host.get_node("Pizza"),"Hangers",1,24.)
	fit(host,"Parcel",Vector3(-36.25,1.757,64.76),PI,1.02,plate(TRADE,3,map.get_node("Dispatch/Downlight")))
	# The side panel of the shelter has a route strip and an original cat
	# photograph. Use the empty wall behind the seat, not the side panel.
	fit(host,"Umbrella",Vector3(21.37,1.83,64.76),PI,1.125,plate(GLASS,RAIN))
	fit(host,"Optician",Vector3(-92.598,1.49,-41.47),PI/2,1.05,plate(GLASS,OPTICS))
	fit(host,"Mirror",Vector3(-108.459,1.82,12.54),PI/2,1.135,plate(FILM,0))
	fit(host,"Portrait",Vector3(-16.93,1.74,-61.935),0.,1.05,plate(FILM,1))
	var keys=plate(GLASS,LOCK)
	fit(host,"Keys",Vector3(-45.18,1.84,-23.375),0.,.742,keys)
	# The hallway has a third (brownout) state besides on and off.
	var hall=map.get_node_or_null("Buildings/NPCResidence/Canopy/FasciaLight")
	if hall:
		hall.set_meta("display_backlight",keys)
		keys.set_shader_parameter("backlight",hall.light_energy)
