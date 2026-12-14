extends RefCounted
## Printed inventory copies describe the existing documents; never grant facts.
const Blueprint=preload("res://scripts/campaign/five_day_blueprint.gd")
const Medical=preload("res://scripts/campaign/five_day_medical_card.gd")
const TYPES={"paper_map":"纸质街区简图","blueprint":"旧检修图纸","plate_rubbing":"区段铭牌拓印","medical_card":"医院图示卡","medical_record":"伤情交接记录","laundry_ticket":"4 号取衣票"}
static var textures={}
static func prepare(loading,ticket: int):
	if ticket!=loading.generation: return
	# Decode/upload printed surfaces while the existing loading screen owns
	# input, yielding between documents; first equip only instantiates the asset.
	var library=preload("res://scripts/asset_library.gd").new()
	var source="res://assets/library/office/paper_single_sheet.glb"
	if not library.cache.has(source): library.cache[source]=load(source)
	for key in TYPES:
		if ticket!=loading.generation: return
		if key in ["medical_card","medical_record"]: Medical.prepare_diagram()
		else: art(key)
		await loading.get_tree().process_frame
static func supports(key: String) -> bool: return TYPES.has(key)
static func label(parent: Node3D,name_tag: String,text: String,at: Vector3,pixel: float=.00023) -> Label3D:
	var node=Label3D.new(); node.name=name_tag; parent.add_child(node)
	node.text=text; node.position=at; node.pixel_size=pixel; node.font_size=28; node.outline_size=0
	node.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); node.modulate=Color("263c43")
	node.billboard=BaseMaterial3D.BILLBOARD_DISABLED; node.no_depth_test=false; return node
static func art(key: String) -> Texture2D:
	if textures.has(key): return textures[key]
	var ink="#36535a"; var marks=""
	match key:
		"blueprint":
			# Same junctions as the production five_day_blueprint control. These
			# are a schematic, with no invented metric distances or identifiers.
			marks='<path d="M65 230H415V140H535M65 230V140M415 230V330"/><rect x="54" y="129" width="22" height="22"/><rect x="455" y="130" width="12" height="22"/><rect x="404" y="285" width="22" height="12"/><circle cx="110" cy="230" r="12"/><circle cx="415" cy="230" r="8"/><g stroke-width="3.8" transform="translate(98 380) scale(2.05)">'+Blueprint.HATCH_VIEW_MARKS+'</g>'
		"paper_map":
			# Reuse the same existing cartography asset as the offline phone map.
			var atlas=preload("res://scripts/campaign/phone_map.gd").atlas
			var scale_factor=minf(520.0/float(atlas.bounds[2]),410.0/float(atlas.bounds[3]))
			for surface in atlas.surfaces:
				if surface.kind not in ["road","paving","park"]: continue
				var points=[]
				for point in surface.points: points.append("%.2f,%.2f"%[40+(point[0]-atlas.bounds[0])*scale_factor,145+(point[1]-atlas.bounds[1])*scale_factor])
				marks+='<polygon points="'+" ".join(points)+'" stroke="none" fill="'+("#c2d4bc" if surface.kind=="park" else "#d5d5c8")+'"/>'
			for building in atlas.buildings:
				var pos=building.bounds_min; var dimensions=building.bounds_size
				marks+='<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="#94aaa0" stroke="#6a8077" stroke-width="1"/>'%[40+(pos[0]-atlas.bounds[0])*scale_factor,145+(pos[2]-atlas.bounds[1])*scale_factor,dimensions[0]*scale_factor,dimensions[2]*scale_factor]
		"plate_rubbing":
			marks='<rect x="65" y="165" width="470" height="220" rx="8"/><path d="M80 180L520 370M80 220L470 380M130 165L530 330M80 290L320 385" stroke="#c6c6b9" stroke-width="3"/><path d="M100 205H500M100 345H500"/>'
		"laundry_ticket":
			marks='<rect x="100" y="160" width="400" height="240" stroke-dasharray="16 12"/><path d="M220 210L185 315H335M300 205V355" stroke-width="18"/><path d="M370 215H445M370 245H445M370 275H445"/>'
	var stock='<rect width="600" height="760" fill="#d9d1b8"/><path d="M0 380H600V760H0Z" fill="#d4caae"/>'
	if key=="blueprint":
		ink="#1e495a"
		stock='<rect width="600" height="760" fill="#c0cebf"/><path d="M0 380H600V760H0Z" fill="#b3c4b9"/>'
		var grid=""
		for u in range(30,580,30): grid+="M%d 30V730"%u
		for v in range(30,740,30): grid+="M30 %dH570"%v
		stock+='<path d="'+grid+'" stroke="#8faca9" stroke-width="1"/><rect x="21" y="22" width="558" height="712" fill="none" stroke="#537477" stroke-width="4"/><path d="M38 55H137V97H38ZM470 55H556V65H470ZM470 78H526V88H470Z" fill="#35595f"/>'
	stock+='<path d="M289 0L301 760M0 377L600 379" stroke="#483d32" opacity=".15" stroke-width="6"/><path d="M293 0L305 760M0 381L600 383" stroke="#fff8dd" opacity=".53" stroke-width="4"/><path d="M600 0L545 0L600 59Z" fill="#a9a48d"/>'
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="600" height="760" viewBox="0 0 600 760">'+stock+'<path d="M38 112H562M38 '+('645' if key=="blueprint" else '570')+'H562" stroke="#a4afa5" stroke-width="3"/><g fill="none" stroke="'+ink+'" stroke-width="7" stroke-linejoin="round" stroke-linecap="round">'+marks+'</g>'+('' if key=="blueprint" else '<path d="M60 650H540M60 680H420" fill="none" stroke="#b3b9ad" stroke-width="4"/>')+'</svg>'
	var image=Image.new(); var error=image.load_svg_from_string(svg)
	if error!=OK: push_error("Cannot rasterize printed document: "+key); return null
	textures[key]=ImageTexture.create_from_image(image); return textures[key]
static func create(key: String,library) -> Node3D:
	var root=Node3D.new(); root.name="Printed_"+key; root.set_meta("document_key",key)
	if key in ["medical_card","medical_record"]:
		var provider=Medical.new(); provider.setup(root); provider.paper.rotation.x=PI/2
		provider.paper.name="OriginalIllustratedMedicalCard"; root.set_meta("medical_document_provider",provider)
		root.set_meta("asset_source","res://assets/library/office/paper_single_sheet.glb")
		if key=="medical_record": provider.labels[0].text=TYPES[key]
		return root
	# Preserve the indexed sheet's authored vertices, folds and material.
	# Only its orientation/footprint and the functional print decal are fitted.
	var source=library.instantiate("office/paper_single_sheet"); source.name="OriginalPaperSheet"
	var body=Node3D.new(); body.name="PaperAssetFit"; root.add_child(body); body.add_child(source)
	var bounds=library.bounds(source)
	body.scale=Vector3(.22/maxf(.001,bounds.size.x),.0015/maxf(.001,bounds.size.y),.28/maxf(.001,bounds.size.z))
	body.rotation.x=PI/2; source.position-=bounds.get_center()
	root.set_meta("asset_source","res://assets/library/office/paper_single_sheet.glb")
	var face=MeshInstance3D.new(); face.name="PrintedFace"; root.add_child(face)
	var plane=QuadMesh.new(); plane.size=Vector2(.215,.275); face.mesh=plane; face.position.z=.0011
	var print_material=StandardMaterial3D.new(); print_material.albedo_texture=art(key); print_material.roughness=.96; face.material_override=print_material
	label(root,"DocumentTitle",TYPES[key],Vector3(0,.11,.0015),.00048)
	if key=="blueprint":
		var stamp=label(root,"SegmentMark","",Vector3(-.043,.034,.0015),.00079)
		stamp.modulate=Color("993d27"); stamp.rotation.z=.09
		label(root,"HatchOrientation","卫生间盖板 · 从门口看",Vector3(0,.007,.0015),.00036)
	label(root,"DocumentDetail","线路示意 · 非等比例" if key=="blueprint" else "原件随行 · 展开核对",Vector3(0,-.112 if key=="blueprint" else -.10,.0015),.00031 if key=="blueprint" else .00019)
	if key=="plate_rubbing": label(root,"SectionIdentifier","区段 / 旁路",Vector3(0,.015,.0015),.00038)
	return root
static func update(root: Node3D,view: Dictionary):
	var key=str(root.get_meta("document_key",""))
	if key in ["medical_card","medical_record"]:
		var provider=root.get_meta("medical_document_provider",null)
		var record=view.get("five_day",{}).get("world",{}).get("medical_care",{}).get("record",{})
		if provider!=null and not record.is_empty(): provider.update_record(record)
	elif key=="blueprint":
		var story=view.get("five_day",{})
		root.get_node("SegmentMark").text=str(story.get("codes",{}).get("section","")) if story.get("items",{}).get("plate_rubbing",false) else ""
	elif key=="plate_rubbing":
		var section=str(view.get("five_day",{}).get("codes",{}).get("section",""))
		if section.is_empty(): return
		var expected=int(section.trim_prefix("M-"))%3+1
		root.get_node("SectionIdentifier").text=section+"\nBP-"+str(expected)
static func reading_basis(actor: Node3D) -> Basis:
	return actor.global_basis.orthonormalized()*Basis(Vector3.UP,PI)*Basis.from_euler(Vector3(-.37,-.21,.085))

static func pinch() -> Basis:
	# Across the lower outside corner, leaving the notes and diagram clear.
	var digits=Vector3(-.86,.48,-.18).normalized()
	var face=Vector3.FORWARD.slide(digits).normalized()
	return Basis(face,digits,face.cross(digits))

static func present(equipment,item: Node3D,key: String):
	var wrist=equipment.world_pose(equipment.chains.right.hand)
	var face=wrist.basis.orthonormalized()*equipment.palms.right.frame*pinch().inverse()
	var size=Medical.SIZE if key in ["medical_record","medical_card"] else Vector2(.22,.28)
	var corner=Vector3(size.x*.5,-size.y*.5,0)
	# Use the lowest pad inside the actual sheet footprint, not a bounding
	# box centre. On the mitten rigs only one articulated digit is present.
	var seat=corner+Vector3(.104,-.012,0)
	var depth=INF
	for offset in equipment.palm_points("right",face):
		var digit=seat+offset
		if digit.x<=corner.x and digit.y>=corner.y: depth=minf(depth,digit.z)
	if not is_finite(depth):
		item.hide()
		return
	seat.z=.002-depth
	item.global_transform=Transform3D(face,wrist.origin-face*seat)

static func first_person_pose() -> Transform3D:
	# Printed +Z faces the reader. Generic props use a 180-degree turn, which
	# hid these sheets' printed side and reduced horizontal paper to an edge.
	return Transform3D(Basis.from_euler(Vector3(-.25,-.21,.086)),Vector3(.263,-.118,-.613))
