extends RefCounted
## Original production prop adapt: physical satin transfer plate on the
## existing blue enclosure's upper-front bevel. Gameplay code is not read here.
const CHAMFER=.030
const PLATE=Vector3(.100,.036,.0007)
const TILT=-PI/4.0
const INK=Color("#17262d")
const ENAMEL=Color("#c8c9bd")

static func install(module: Node3D) -> void:
	var shell:=module.get_node("InsulatedHousing") as MeshInstance3D
	var label_plate:=module.get_node("Label") as MeshInstance3D
	var id:=module.get_node("ModuleID") as Label3D
	var code:=id.text.get_slice("\n",0)
	var volts:=id.text.get_slice("\n",1)
	shell.mesh=chamfered_shell(shell.mesh.size)
	preload("res://scripts/campaign/bypass_ferrules.gd").fit(module)
	var normal:=Vector3(0,sin(-TILT),cos(TILT))
	var up:=Vector3(0,cos(TILT),sin(TILT))
	var face_point:=Vector3(0,.09-CHAMFER*.5,.085-CHAMFER*.5)
	label_plate.position=face_point+normal*.00035
	label_plate.rotation=Vector3(TILT,0,0)
	var enamel:=StandardMaterial3D.new()
	enamel.resource_name="Satin transfer - bypass serial"
	enamel.albedo_color=ENAMEL
	enamel.roughness=.90
	enamel.metallic=0.0
	var paper:=BoxMesh.new()
	paper.size=PLATE
	label_plate.mesh=paper
	label_plate.material_override=enamel
	# All ownership numbers stay on the canonical ModuleID node. Voltage is a
	# secondary mark on the same transfer, not a duplicate floating serial.
	id.text=code
	id.position=face_point+normal*.0011+up*.0044+Vector3.LEFT*.011
	id.rotation=label_plate.rotation
	mark_style(id,64,.00046)
	var voltage:=Label3D.new()
	voltage.name="VoltageMark"
	module.add_child(voltage)
	voltage.font=id.font
	voltage.text=volts
	# Use the spare right end of the same pad, clear of the lower release tab.
	voltage.position=face_point+normal*.0011+up*.010+Vector3.RIGHT*.035
	voltage.rotation=label_plate.rotation
	mark_style(voltage,32,.000235)

static func mark_style(node: Label3D,size: int,px: float) -> void:
	node.font_size=size
	node.pixel_size=px
	node.modulate=INK
	node.outline_size=0
	node.shaded=true
	node.no_depth_test=false
	node.billboard=BaseMaterial3D.BILLBOARD_DISABLED
	node.double_sided=false
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func chamfered_shell(size: Vector3) -> ArrayMesh:
	var w:=size.x*.5
	var h:=size.y*.5
	var d:=size.z*.5
	# Counter-clockwise Y/Z section. Remove only the top front corner; keep
	# the exact AABB, base, insulation colour, mount, latch, and terminals.
	var section: PackedVector2Array=PackedVector2Array([Vector2(-h,-d),Vector2(h,-d),Vector2(h,d-CHAMFER),Vector2(h-CHAMFER,d),Vector2(-h,d)])
	var vertices:=SurfaceTool.new()
	vertices.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in section.size():
		var a:=section[i]
		var b:=section[(i+1)%section.size()]
		var l0:=Vector3(-w,a.x,a.y); var l1:=Vector3(-w,b.x,b.y)
		var r0:=Vector3(w,a.x,a.y); var r1:=Vector3(w,b.x,b.y)
		for p in [l0,r0,l1,r0,r1,l1]: vertices.add_vertex(p)
	for x in [-w,w]:
		for i in range(1,section.size()-1):
			var i1:=i if x<0 else i+1
			var i2:=i+1 if x<0 else i
			for idx in [0,i1,i2]:
				var local:=section[idx]
				vertices.add_vertex(Vector3(x,local.x,local.y))
	vertices.generate_normals()
	return vertices.commit()
