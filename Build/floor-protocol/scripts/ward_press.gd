extends "res://scripts/campaign/casting_surface.gd"
## Shared moving castings. Mirrored on Z for the master pair and on X for
## the two approach faces; no new collider, traversal or interactable.
const Signs=preload("res://scripts/campaign/safe07_signs.gd")
const Routes=preload("res://scripts/ward_routes.gd")
const PRINT=preload("res://shaders/ward_press.gdshader")
const PALETTE={
	"elevator":"bbb9b7","hub":"61728c","holding":"944439",
	"power":"d69730","supply":"af7735","pump":"9f5041",
	"ward":"829fcc","medical":"bccce0","archive":"936b48",
	"dense":"965839","security":"455f86","office":"806150",
	"reception":"59729c","lounge":"b89c7a",
}
const BRONZE=Color("e7d7b9")
const CHARCOAL=Color("383e3e")
const COLD=Color("bec3ce")

func press(half_width: float,travel: float):
	for outward in [-1,1]:
		pose=Transform3D(Basis(Vector3.UP,outward*PI*.5),Vector3.ZERO)
		var swing=-travel*outward
		var grip=-swing*(half_width-.213)
		var inset=half_width-.103
		var label=.043*swing
		# Fold the two stile edges into the kick plate.
		for side in [-1.,1.]:
			box(Vector3(side*(half_width-.018),0,.0715),Vector3(.029,2.531,.006),CHARCOAL,ZINC)
			box(Vector3(side*inset,0,.075),Vector3(.021,2.368,.012),COLD,ZINC)
			box(Vector3(0,side*1.155,.074),Vector3(2.*inset,.022,.011),COLD,ZINC)
			box(Vector3(label,.427+side*.14,.073),Vector3(1.093,.009,.008),BRONZE,COPPER)
			box(Vector3(label+side*.543,.427,.073),Vector3(.008,.287,.008),BRONZE,COPPER)
			for x in [label-.508,label+.508]:
				rod(Vector3(x,.427+side*.108,.070),Vector3(x,.427+side*.108,.076),.007,BRONZE,COPPER,7)
		# Square satin backplate with a hand-polished tubular pull.
		var P=Vector3(grip,-.049,.073)
		box(P,Vector3(.158,.624,.009),CHARCOAL,ZINC)
		box(P+Vector3.BACK*.005,Vector3(.137,.602,.007),BRONZE,COPPER)
		box(P+Vector3.BACK*.009,Vector3(.116,.521,.006),CHARCOAL,ZINC)
		for side in [-1.,1.]:
			for x in [-.045,.045]:
				var bolt=P+Vector3(x,side*.281,.008)
				rod(bolt,bolt+Vector3.BACK*.0045,.009,COLD,ZINC,8)
				box(bolt+Vector3.BACK*.0045,Vector3(.012,.00195,.0017),CHARCOAL,ZINC,Basis(Vector3.BACK,side*.357))
			var pad=P+Vector3(0,side*.204,.011)
			rod(pad,pad+Vector3.BACK*.012,.046,BRONZE,COPPER,16)
			rod(pad+Vector3.BACK*.012,pad+Vector3.BACK*.043,.021,BRONZE,COPPER,12)
		var center=P+Vector3.BACK*.053
		rod(center+Vector3.DOWN*.219,center+Vector3.UP*.219,.019,Color.WHITE,COPPER,16)
		for y in [-.172,-.16,.16,.172]:
			rod(center+Vector3.UP*y,center+Vector3.UP*(y+.005),.021,CHARCOAL,ZINC,12)
		# Slim punched intake. Stay within the original brass pull's envelope.
		var vent=Vector3(.168*swing,-.712,.074)
		box(vent,Vector3(.73,.292,.011),COLD,ZINC)
		box(vent+Vector3.BACK*.005,Vector3(.687,.252,.006),Color("161a1a"),ZINC)
		for slot in 6:
			box(vent+Vector3(0,.102-slot*.039,.015),Vector3(.673,.017,.031),SHADE,ZINC,Basis(Vector3.RIGHT,.459))
		for x in [-.351,.351]:
			for y in [-.122,.122]:
				var bolt=vent+Vector3(x,y,.0047)
				rod(bolt,bolt+Vector3.BACK*.0065,.008,BRONZE,COPPER,6)

# The route indices remain stable for gameplay; the physical enamel sheet
# has an additional 员工通道 cell between the lift and reception.
static func trim_box(index: int) -> Vector4:
	var title=Routes.PLATES.values()[index][0]
	var crop: Rect2i=Signs.stock["区/"+title][1]
	return Vector4(crop.position.x+.5,crop.position.y+.5,crop.size.x-1,crop.size.y-1)

static func fit(world):
	var masters={}
	var stock=StandardMaterial3D.new()
	coat(stock,ZINC)
	stock.albedo_color=Color("b9bcc3")
	stock.uv1_scale=Vector3.ONE*.89
	var title=load("res://assets/safe07/printing/zones.png")
	var transfers=load("res://assets/safe07/printing/doorway.png")
	for portal in world.layout.portals:
		if portal.key=="door_reception": continue # twin pneumatic leaves with glazing
		var frames=Routes.faces(portal)
		if frames.x<0 or frames.y<0: continue
		var door=world.doors[portal.key]
		for piece in ["JambLeft","JambRight","FlushThreshold","OverheadSlideRail"]:
			var surround=door.root.get_node_or_null(piece)
			if surround: surround.material_override=stock
		for leaf in door.leaves:
			var half_width=leaf.get_aabb().size.z*.5
			var sense=signf(leaf.get_meta("slide_offset").z)
			var shape=Vector2(half_width,sense)
			if not masters.has(shape):
				var factory=new()
				factory.press(half_width,sense)
				masters[shape]=factory.bake()
			var m=ShaderMaterial.new()
			m.shader=PRINT
			m.set_shader_parameter("route",frames)
			m.set_shader_parameter("half_width",half_width)
			m.set_shader_parameter("travel",sense)
			m.set_shader_parameter("vestibule",portal.key=="door_entry")
			m.set_shader_parameter("paint",Color(PALETTE.get(portal.zone,"a2a2a5")))
			m.set_shader_parameter("offset",fposmod(portal.pos.x*.423+portal.pos.z*.139+sense*.233,1.))
			m.set_shader_parameter("stamps",title)
			m.set_shader_parameter("front_crop",trim_box(int(frames.x)))
			m.set_shader_parameter("back_crop",trim_box(int(frames.y)))
			m.set_shader_parameter("transfers",transfers)
			m.set_shader_parameter("metal",preload("res://assets/fieldwork/old_zinc.png"))
			m.set_shader_parameter("grain",preload("res://assets/library/residential_surfaces/Concrete033_2K_Normal.jpg"))
			m.set_shader_parameter("deposit",preload("res://assets/cast_detail/night_ward/wick.res"))
			leaf.material_override=m
			# Remove only the old crop of trim, not the rollers or slide body.
			for part in leaf.get_children():
				if part is MeshInstance3D and part.position.y<1.26 and part.name.begins_with("Baked_MeshInstance3D_"):
					part.hide()
			var pull=MeshInstance3D.new()
			pull.name="PlatedPull"
			pull.mesh=masters[shape]
			pull.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pull.visibility_range_end=21.
			leaf.add_child(pull)
