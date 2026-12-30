extends RefCounted
## Architectural panes only: appliance glass and mirrors retain their materials.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const WINDOW=preload("res://shaders/building_window.gdshader")
const ROOTS=["A04","B01","B02","B03","B04","B05","B06","Diner","Laundry","SixTwelve","GasStation"]
static func is_pane(root: String,mesh: MeshInstance3D,material: Material) -> bool:
	var name=str(mesh.name); var title=material.resource_name
	if root=="A04": return title=="Vidrio.001" and (name.begins_with("Ventana") or name.begins_with("Marco_V"))
	if root=="B01": return title=="Window"
	if title!="Glass": return false
	if root=="B10": return name in ["Glass","Glass_01"]
	if root in ["Diner","Laundry","SixTwelve","GasStation"]: return name.begins_with("Door")
	return name.begins_with("Glass") or name.begins_with("Door")
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("transparent_building_windows"): return
	var clear=ShaderMaterial.new(); clear.shader=WINDOW
	clear.resource_name="District clear weathered architectural glass"
	var weathered=clear.duplicate(); weathered.resource_name="Abandoned house weathered architectural glass"
	weathered.set_shader_parameter("weathering",.85); weathered.set_shader_parameter("opacity",.19)
	weathered.set_shader_parameter("glass_tint",Color(.68,.73,.68,1))
	var sheet=clear.duplicate(); sheet.resource_name="Two-sided hospital window glass"; sheet.set_shader_parameter("single_surface",true)
	var rows=[]; var roots=[]
	for key in ROOTS:
		var n=map.get_node_or_null("Buildings/"+key)
		if n: roots.append(n)
	var kiosk=map.get_node_or_null("Underground/B10")
	if kiosk: roots.append(kiosk)
	for group in roots:
		for mesh in group.find_children("*","MeshInstance3D",true,false):
			if not mesh.mesh: continue
			for i in mesh.mesh.get_surface_count():
				var source=mesh.get_active_material(i)
				if not source or not is_pane(str(group.name),mesh,source): continue
				mesh.set_surface_override_material(i,weathered if str(group.name)=="A04" else sheet if str(group.name)=="B01" else clear)
				rows.append({"path":str(map.get_path_to(mesh)),"surface":i,"source_material":source.resource_name})
	map.set_meta("transparent_building_windows",rows)

# Bind after the size budget, including when the map came from prepared pages.
# The 81 imported pane surfaces remain a separate inventory from the
# woven screens and park glazing. Register materials once, ranges per pane.
static func street_windows(map: Node3D) -> Array:
	if map.get_meta("layout_revision","")!="huaiyin-v6": return []
	var buildings=map.get_node("Buildings")
	var finishes=[]
	for row in map.get_meta("transparent_building_windows",[]):
		if not str(row.path).begins_with("Buildings/"): continue
		var pane=map.get_node_or_null(row.path) as MeshInstance3D
		# The diner hinge is fitted after the original pane survey.
		if not pane and row.path=="Buildings/B03/Door_03":
			pane=buildings.get_node_or_null("Diner/Door_service_Diner_Door_03/Door_03")
			if pane:
				row.source_path=row.path
				row.path=str(map.get_path_to(pane))
		if not pane: continue
		var finish=pane.get_active_material(row.surface) as ShaderMaterial
		if not finish or finish.shader!=WINDOW: continue
		# Only B01 has an opaque distant backing. Blend out the glass
		# before the 75 m tile's 4 m hysteresis band.
		var backed=str(row.path).begins_with("Buildings/B01/")
		if not backed: Street.landmark(pane)
		if finish in finishes: continue
		if backed: finish.set_shader_parameter("pane_end",70.)
		finishes.append(finish)
	screened_windows(buildings,finishes)
	for key in ["A02","A03","B02","B03","B04"]:
		for frame in buildings.get_node(key).find_children("Window_frame*","MeshInstance3D",false,false):
			Street.landmark(frame)
	park_windows(buildings,finishes)
	return finishes

static func screened_windows(buildings: Node,finishes: Array):
	var screens=ShaderMaterial.new()
	screens.shader=WINDOW
	screens.set_shader_parameter("flyscreen",true)
	screens.set_shader_parameter("screen_mask",preload("res://huaiyin_v6/assets/trailer/Mesh.png"))
	var fabrics={}
	for part in buildings.get_node("B09").get_children():
		if not part is MeshInstance3D or not part.mesh: continue
		var key=str(part.name)
		if key.begins_with("Frame_Windows") or key.begins_with("Frame_Door"):
			Street.landmark(part)
		elif key.begins_with("Curtain"):
			dressing(part,fabrics)
		elif key.begins_with("Mesh") or key.begins_with("Door_Mesh"):
			# The screen door also holds a timber rail and metal fittings.
			for i in part.mesh.get_surface_count():
				var original=part.mesh.surface_get_material(i) as BaseMaterial3D
				if not original or original.resource_name!="Mesh": continue
				part.set_surface_override_material(i,screens)
				Street.landmark(part)
	for blind in buildings.get_node("B03").find_children("Blinds*","MeshInstance3D",false,false):
		dressing(blind,fabrics)
	finishes.append(screens)

static func park_windows(buildings: Node,finishes: Array):
	var park=buildings.get_node_or_null("ParkLodges")
	if not park: return
	var garden=ShaderMaterial.new()
	garden.shader=WINDOW
	garden.set_shader_parameter("single_surface",true)
	garden.set_shader_parameter("glass_tint",Color(.68,.86,.90))
	garden.set_shader_parameter("opacity",.16)
	for pair in [["BoardingHouse","Terracotta"],["PottingHouse","SeedHouse"]]:
		var house=park.get_node(pair[0])
		var glazing=house.get_node("Glazing")
		glazing.material_override=garden
		Street.landmark(glazing)
		Street.landmark(house.get_node(pair[1]))
	finishes.append(garden)

static func dressing(part: MeshInstance3D,fabrics: Dictionary):
	Street.landmark(part)
	# Resolve cutout cloth before street air and the clear pane in front.
	# Never change the source atlas material used by another scene.
	var source=part.mesh.surface_get_material(0) as BaseMaterial3D
	if not source or source.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS: return
	if not fabrics.has(source):
		var fabric=source.duplicate()
		fabric.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-1
		fabrics[source]=fabric
	part.set_surface_override_material(0,fabrics[source])
