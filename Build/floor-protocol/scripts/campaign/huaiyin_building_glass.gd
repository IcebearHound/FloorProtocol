extends RefCounted
## Architectural panes only: appliance glass and mirrors retain their materials.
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
	var clear=ShaderMaterial.new(); clear.shader=preload("res://shaders/building_window.gdshader")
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
