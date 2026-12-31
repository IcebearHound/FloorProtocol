extends RefCounted
## Shared by the map author and runtime repair of already baked packages.
const Library=preload("res://scripts/asset_library.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const Radio=preload("res://scripts/radio_prop.gd")

static func local_bounds(g: Node3D,node: MeshInstance3D) -> AABB:
	return g.global_transform.affine_inverse()*node.global_transform*node.mesh.get_aabb()

static func interaction(g: Node3D,house: String,key: String,box: AABB,approach: Vector3):
	for area in g.find_children("*","Area3D",true,false):
		if area.get_meta("campaign_target","")!=Layout.scoped(house,key): continue
		area.position=box.get_center(); area.set_meta("approach",approach)
		for shape in area.get_children():
			if shape is CollisionShape3D:
				shape.shape=BoxShape3D.new(); shape.shape.size=box.size+Vector3(.04,.06,.04); shape.position=Vector3.ZERO

# The original frame and fridge door use a common 60 cm trigger. On a
# television it sits in front of the radio; on the fridge it misses the
# top freezer. Resolve the authored meshes for both fresh and paged maps.
# The computer's station doubles as its HUD pin; move it with the glass.
static func fit_sights(c):
	if c.map.get_meta("layout_revision","")!="huaiyin-v6": return
	var terminal: Area3D=c.targets.computer
	var monitor: Node3D=c.map.get_node("Buildings/HouseA/HomeComputer/Monitor")
	# In the office CRT mesh the glass spans Y=.1126–.4921 at Z=.2518.
	# Include its bezel, but don't keep the old cube over the desk.
	terminal.global_transform=Transform3D(monitor.global_basis.orthonormalized(),monitor.to_global(Vector3(0,.30235,.2518)))
	var face=Vector3(.6022,.49,.07)*monitor.global_basis.get_scale()
	fit_surface(terminal,AABB(-face*.5,face))
	# Walking routes end behind the backrest, not on the chair or the desk.
	var seat=local_bounds(terminal.get_parent(),c.map.get_node("Buildings/A02/Chair_11"))
	terminal.set_meta("approach",Vector3(seat.end.x+.58,seat.position.y+.03,terminal.position.z))
	var set_box=c.targets.get("television")
	var screen=c.map.get_node_or_null("Buildings/A02/TV_03")
	if set_box and screen:
		var bounds=local_bounds(set_box,screen)
		fit_surface(set_box,bounds.grow(.019))
	var cold=c.targets.get("fridge")
	var hinge=c.map.get_node_or_null("Buildings/HouseA/Gameplay/FridgeDoor")
	if cold and hinge:
		# This station always operates at the opening, not on a leaf
		# that may still be swinging back from an earlier interaction.
		var closed=hinge.get_parent().global_transform*Transform3D(Basis.IDENTITY,hinge.position)
		var frozen: AABB
		for door in ["Refrigerator_Door_001","Refrigerator_Door_01_001"]:
			var leaf=hinge.get_node(door)
			var piece=cold.global_transform.affine_inverse()*closed*leaf.transform*leaf.get_aabb()
			frozen=piece if not frozen.has_volume() else frozen.merge(piece)
		fit_surface(cold,frozen.grow(.044))

static func fit_surface(target: Area3D,box: AABB):
	var sensor=preload("res://scripts/interaction_reach.gd").first_box(target)
	if not sensor: return
	var shape=BoxShape3D.new()
	shape.size=box.size
	sensor.transform=Transform3D(Basis.IDENTITY,box.get_center())
	sensor.shape=shape

static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	for house in Layout.HOUSES:
		apply_house(map.get_node("Buildings/"+house),map.get_node("Buildings/"+("A02" if house=="HouseA" else "A03")))
	Radio.refresh_baked(map)

static func apply_house(home: Node3D,visual: Node3D):
	if home.name=="HouseA": preload("res://scripts/campaign/yard_receiver.gd").face_house(visual)
	var g=home.get_node("Gameplay")
	var revision=int(g.get_meta("home_props_revision",0))
	if revision>=3:
		preload("res://scripts/campaign/radio_controls.gd").fit(g.get_node("PortableRadio"))
		return
	var lib=Library.new()
	# Seat the receiver on the free front strip of the TV cabinet. The
	# cabinet and TV are original meshes; never infer support from old markers.
	var cabinet=local_bounds(g,visual.get_node("Table_35"))
	var at=Vector3(cabinet.position.x+.10,cabinet.end.y,cabinet.position.z+.30)
	var old=g.get_node("PortableRadio"); old.free()
	var radio=Radio.place(g,at,-PI/2); radio.name="PortableRadio"
	preload("res://scripts/campaign/radio_controls.gd").fit(radio)
	radio.set_meta("bathroom_yaw",PI/2)
	g.get_node("RadioLiving").position=at
	var box=Radio.body_bounds(radio)
	interaction(g,str(home.name),"portable_radio",box,Vector3(cabinet.position.x-.85,.57,at.z))
	# Use the existing washing-machine lid instead of the floating box shelf.
	var shelf=local_bounds(g,visual.get_node("Washing_machine_d_02"))
	g.get_node("RadioBathroom").position=Vector3(shelf.get_center().x,shelf.end.y,shelf.get_center().z)
	var bath_box=box; bath_box.position=g.get_node("RadioBathroom").position-Vector3(box.size.x*.5,0,box.size.z*.5)
	interaction(g,str(home.name),"pipe",bath_box,Vector3(shelf.end.x+.65,.57,shelf.get_center().z))
	for area in g.find_children("*","Area3D",true,false):
		if area.get_meta("campaign_target","")==Layout.scoped(str(home.name),"pipe"):
			area.set_meta("title","水管与无线联络点")
	# These old solid-colour placeholders are not the interaction areas.
	for key in ["RadioShelf","VentFrame"]:
		var placeholder=g.get_node_or_null(key)
		if placeholder: placeholder.free()
	g.set_meta("home_props_revision",3)
	if revision>=2: return
	# Lay the archive case flat on the existing magazines instead of leaving
	# the old placeholder floating over the table.
	var journal=g.get_node_or_null("Journal")
	if journal: journal.free()
	var pages=local_bounds(g,visual.get_node("Magazines"))
	journal=preload("res://scripts/campaign/psx_case.gd").model(); journal.name="Journal"; g.add_child(journal)
	journal.rotation_degrees=Vector3(-90,0,8)
	var journal_box=lib.bounds(journal)
	journal.position=Vector3(pages.get_center().x,pages.end.y,pages.get_center().z)-Vector3(journal_box.get_center().x,journal_box.position.y,journal_box.get_center().z)
	interaction(g,str(home.name),"journal",lib.bounds(journal),Vector3(pages.end.x+.65,.57,pages.get_center().z))
	g.set_meta("home_props_revision",3)
