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
# The shopkeeper circles the same pair the player marked. Print landmarks
# over the surveyed footprints; the paper does not invent a walkable path.
static func street_print() -> String:
	const Stencil=preload("res://scripts/campaign/wayfinding.gd")
	const Scale=1.60
	const Origin=Vector2(284,349)
	var atlas=preload("res://scripts/campaign/phone_map.gd").atlas
	var plan=""
	var stamps=""
	var pigments={"road":"#fffef4","park":"#98b38e","paving":"#cec2ac"}
	for surface in atlas.surfaces:
		if not pigments.has(surface.kind): continue
		var points=PackedStringArray()
		for point in surface.points:
			var at=Origin+Vector2(point[0],point[1])*Scale
			points.append("%.2f,%.2f"%[at.x,at.y])
		plan+='<polygon points="'+" ".join(points)+'" stroke="none" fill="'+pigments[surface.kind]+'"/>'
	for b in atlas.buildings:
		var span=Vector2(b.bounds_size[0],b.bounds_size[2])*Scale
		if span.x<=0 or span.y<=0 or b.id=="residents": continue
		var corner=Origin+Vector2(b.bounds_min[0],b.bounds_min[2])*Scale
		var center=corner+span*.5
		var tone="#aec0ae" if Stencil.SITES.has(b.id) else "#ccc6b5"
		plan+='<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="%s" stroke="#697873" stroke-width="1.6"/>'%[corner.x,corner.y,span.x,span.y,tone]
		if b.id in ["A02","B05","B01","B07"]:
			var circled=b.id in ["A02","B05"]
			var paint="#ad4332" if circled else "#335558"
			stamps+='<g transform="translate(%.2f %.2f)">'%[center.x,center.y]
			if circled: stamps+='<path d="M20 16C54 -32 -28 -40 -29 1C-32 34 24 37 29 7" stroke="'+paint+'" stroke-width="4"/>'
			stamps+='<circle r="21" fill="'+paint+'" stroke="none"/><path transform="translate(-15 -15) scale(1.25)" d="'+Stencil.PATHS[Stencil.SITES[b.id]]+'" stroke="#fff4d7" stroke-width="2.1"/></g>'
	return plan+stamps+'<path d="M539 147l-12 40 12-7 12 7z" stroke="none" fill="#345459"/>'

static func art(key: String) -> Texture2D:
	if textures.has(key): return textures[key]
	var ink="#36535a"; var marks=""
	match key:
		"blueprint":
			# Same junctions as the production five_day_blueprint control. These
			# are a schematic, with no invented metric distances or identifiers.
			marks='<path d="M65 230H415V140H535M65 230V140M415 230V330"/><rect x="54" y="129" width="22" height="22"/><rect x="455" y="130" width="12" height="22"/><rect x="404" y="285" width="22" height="12"/><circle cx="110" cy="230" r="12"/><circle cx="415" cy="230" r="8"/><g stroke-width="3.8" transform="translate(98 380) scale(2.05)">'+Blueprint.HATCH_VIEW_MARKS+'</g>'
		"paper_map":
			marks=street_print()
		"plate_rubbing":
			textures[key]=preload("res://assets/fieldwork/frottage.png")
			return textures[key]
		"laundry_ticket":
			textures[key]=preload("res://assets/fieldwork/washer_stub.png")
			return textures[key]
	var stock='<rect width="600" height="760" fill="#d9d1b8"/><path d="M0 380H600V760H0Z" fill="#d4caae"/>'
	if key=="paper_map":
		stock='<rect width="600" height="760" fill="#f2ecdc"/><rect x="20" y="22" width="560" height="714" fill="none" stroke="#446260" stroke-width="4"/>'
	elif key=="blueprint":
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
	image.generate_mipmaps()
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
	var print_material=StandardMaterial3D.new()
	print_material.albedo_texture=art(key)
	print_material.roughness=.96
	print_material.detail_enabled=key in ["paper_map","blueprint"]
	print_material.detail_albedo=preload("res://assets/fieldwork/folded_linen.png")
	print_material.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
	print_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.material_override=print_material
	# The ticket is its own front print. Do not set another title on top.
	if key=="laundry_ticket": return root
	label(root,"DocumentTitle",TYPES[key],Vector3(0,.11,.0015),.00048)
	if key=="blueprint":
		var stamp=label(root,"SegmentMark","",Vector3(-.043,.034,.0015),.00079)
		stamp.modulate=Color("993d27"); stamp.rotation.z=.09
		label(root,"HatchOrientation","卫生间盖板 · 从门口看",Vector3(0,.007,.0015),.00036)
	var note={"paper_map":"六一二便利店   /   A 栋住所","blueprint":"线路示意 · 非等比例","plate_rubbing":"检修段号   /   旁路模块"}
	label(root,"DocumentDetail",note.get(key,"原件"),Vector3(0,-.112 if key=="blueprint" else -.081,.0015),.00033)
	if key=="plate_rubbing":
		var section=label(root,"SectionIdentifier","区段 / 旁路",Vector3(0,0,.0015),.00078)
		section.modulate=Color("302e30"); section.rotation.z=-.017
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
