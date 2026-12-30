extends RefCounted
## Refit the editable floor in place. Label3D remains the authoring / rule
## anchor: its visibility, parent and interaction keys still belong to the
## scene. Only the old glyphs and their separate clip-art leave the render.
const Signs=preload("res://scripts/campaign/safe07_signs.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Trim=preload("res://scripts/campaign/scene_wayfinding.gd")
const Layers=preload("res://scripts/render_layers.gd")
const STEEL=Color("404862")
const STOCK_ROWS=[0,216,434,647,857,1065,1254]
const SECONDS=[
	"主大门·按E抽拉开启","07/夜班入口","电梯前厅·撤离方向","前方接待台/右侧安保室",
	"请勿站在门轨范围内","完成核验后进入观察厅"
]

static func mute(anchor: Label3D):
	Layers.set_mask(anchor,0)
	var old=anchor.get_node_or_null("WayfindingIcon")
	if old: old.hide()

static func fit(map: Node3D,dressing,labels: Dictionary):
	for anchor in map.find_children("*","Label3D",true,false):
		var text=anchor.text.replace(" ","").strip_edges()
		if text in SECONDS or (text.begins_with("07/") and text.substr(3) in [
			"ELEVATOR","RECEPTION","SECURITY","LOUNGE","SUPPLY","HUB","ARCHIVE",
			"HOLDING","POWER","MEDICAL","OFFICE","WARD","DENSE","PUMP"
		]):
			mute(anchor) # Both lines are already on the same piece of enamel.
		elif text=="07/夜班接待":
			var title="夜班接待/主大门" if anchor.basis.z.z>0. else "夜班接待/撤离方向"
			inset(anchor,title,Vector2(2.437,.424),Vector3(0,-.099,.007))
		elif text=="来访登记←" and map.has_node("FacilityJoinery"):
			# Reinstalled across the approach on the directory case. An
			# unbound editor preview still needs the original wall anchor.
			mute(anchor)
		elif text in ["来访登记←","等候区"]:
			fascia(anchor,text)
		elif text=="员工通道" and anchor.position.y<2.7:
			fascia(anchor,"员工通道/核验")
		elif text=="夜间来访登记":
			# Register rack at the back of the glazed admissions booth.
			inset(anchor,"区/"+text,Vector2(2.046,.349),Vector3(-.042,0,-.008))
		elif text=="07/来访登记":
			framed(anchor,"来访登记",Vector2(1.49,.213),Vector3(0,0,.027))
		elif Signs.stock.has("区/"+text):
			lintel(anchor,text)
		elif text=="接待→档案/西线":
			framed(anchor,text,Vector2(1.854,.363),Vector3(0,0,.083))
			straps(anchor,.718,.19,.55,.048)
		elif text in ["配电→病区/东线","循环泵房/回流危险"]:
			# Second rail underneath, not another face through the primary sign.
			framed(anchor,text,Vector2(1.274,.228),Vector3(0,-.508,.284))
			straps(anchor,.486,-.397,-.317,.253)
		elif text=="低姿通行":
			framed(anchor,text,Vector2(1.263,.256),Vector3(0,.061,.015))
			straps(anchor,.43,.185,.244,-.011)
		elif text=="观察对象：空置":
			framed(anchor,text,Vector2(1.16,.201),Vector3(0,-.05,-.082))
		elif text=="请等待复核":
			framed(anchor,text,Vector2(1.46,.289),Vector3(0,0,.012))
		elif text=="静默更衣柜":
			inset(anchor,text,Vector2(.798,.121),Vector3.ZERO)
	if labels.has("archive_label"):
		Press.face(labels.archive_label,Vector3(0,.006,0),Vector2(.298,.227),
			"records/custody",Rect2i(614,840,635,409),Basis(Vector3.RIGHT,-PI*.5))
	# One set of surface materials for the whole floor. Each case keeps
	# its own hinges, number plate and occupancy even on the same finish.
	var stockroom=preload("res://scripts/campaign/night_cast.gd").new()
	for key in dressing.supply_lights:
		var item: Node3D=dressing.collected_nodes[key]
		var anchor: Label3D=dressing.supply_lights[key]
		var stock=int(key.trim_prefix("supply_"))
		mute(anchor)
		if stock not in [6,9]:
			var carrier=preload("res://scripts/campaign/safe07_dispatch_case.gd").new()
			item.get_node("chest").hide()
			item.add_child(carrier)
			var area: Area3D=null if dressing is Dictionary else dressing.world.targets[key].area
			carrier.install(stockroom,stock,area)
			dressing.stock_plates[key]={"face":carrier.label,"cell":stock,"carrier":carrier}
			continue
		# Dedicated fuse stands keep their own mechanics and state plates.
		# Flush into the lid, readable from above. Use the authored chest,
		# not the interaction Area3D, as the datum even on a raised bench.
		var extent: Vector3=item.get_meta("normalized_size")
		var point=anchor.to_local(item.to_global(Vector3.UP*(extent.y+.006)))
		var axes=Basis(Vector3.RIGHT,-PI*.5)
		var face=Press.face(anchor,point,Vector2(extent.x*.86,extent.x*.29),
			"stores",stock_cell(stock),axes,.31)
		dressing.stock_plates[key]={"face":face,"cell":stock,"dim":false}
	stockroom.free()

static func inset(anchor: Label3D,title: String,size: Vector2,at: Vector3):
	mute(anchor)
	Signs.place(anchor,at,size,title)

static func framed(anchor: Label3D,title: String,size: Vector2,at: Vector3):
	Trim.enamel(anchor,at-Vector3.BACK*.032,Vector3(size.x+.045,size.y+.04,.056),STEEL)
	inset(anchor,title,size,at)

static func straps(anchor: Label3D,x: float,low: float,high: float,z: float):
	for side in [-1,1]:
		Trim.enamel(anchor,Vector3(x*side,(low+high)*.5,z),Vector3(.031,high-low,.036),STEEL)

static func fascia(anchor: Label3D,title: String):
	inset(anchor,title,Vector2(2.664,.551),Vector3(0,-.1,0))

static func lintel(anchor: Label3D,text: String):
	# A 2.85 m corridor ceiling clips the baked title. Seat the sign on
	# the lower lip of the rail, in front of its .40 m face and below the
	# live status lamp. The centrelines, travel and collision stay intact.
	var low=anchor.get_parent().name!="Signs" or anchor.get_parent().get_parent().name=="corridor"
	if low:
		var offset=minf(-.1,2.452-anchor.position.y)
		framed(anchor,"区/"+text,Vector2(1.94,.348),Vector3(0,offset,.254))
		straps(anchor,.766,offset+.161,offset+.215,.189)
	else:
		framed(anchor,"区/"+text,Vector2(2.31,.397),Vector3(0,-.031,.255))
		for side in [-1,1]:
			Trim.enamel(anchor,Vector3(side*.87,-.037,.11),Vector3(.039,.167,.231),STEEL)

static func stock_cell(index: int) -> Rect2i:
	return Press.tile([0,627,1254],STOCK_ROWS,index)

static func refresh_stock(plate: Dictionary,opened: bool,fuses: int):
	var dark=opened if fuses<0 else fuses==0
	if fuses>=0:
		var index=10 if fuses>0 else 11
		if plate.cell!=index:
			Press.change(plate.face,"stores",stock_cell(index),.31)
			plate.cell=index
	if plate.dim==dark: return
	plate.dim=dark
	var ink=plate.face.material_override as StandardMaterial3D
	ink.albedo_color=Color("b0b0b5") if dark else Color.WHITE
	ink.emission_energy_multiplier=.04 if dark else .31

static func dropped(anchor: Label3D):
	mute(anchor)
	var beacon=Signs.place(anchor,Vector3.ZERO,Vector2(.97,.137),"出楼档案",Basis.IDENTITY,.55)
	beacon.material_override.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
