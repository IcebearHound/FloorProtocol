extends Node3D
## Display only. Two always-readable rows; the host still owns every state.
const TYPE = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const BODY_CENTER := Vector3(.402, 1.490, -.182)
const BODY_SIZE := Vector3(.350, .112, .074)
const FOOT_BOTTOM := 1.409
const FOOT_TOP := 1.438
const FOOT_Z := -.182
const FOOT_X := [.312, .492]
const INK := Color("#e2d9bc")
const KEY_INK := Color("#b1aba0")
const FACE_Z := -.223
const VALUE_LEFT := .091 # Front faces -Z; its viewer's right is world -X.
const VALUE_CAPACITY := .248
const VALUE_FONT_SIZE := 42
const VALUE_PIXEL_SIZE := .00069
const VALUE_UP := .021
const VALUE_DOWN := -.021

var electrical: Label3D
var sighting: Label3D

func install(props: Node3D, bench: Vector3) -> void:
	name = "WellStatusInstrument"
	props.add_child(self)
	position = bench + BODY_CENTER

	var enclosure := material(Color("#3e4140"), .42, .72)
	var casting := material(Color("#60605b"), .50, .59)
	var seal := material(Color("#292b28"), .08, .94)
	var glass := material(Color("#222420"), .16, .49)
	var silkscreen := material(Color("#4d4b40"), .2, .78)
	var screw := material(Color("#827d68"), .69, .61)
	var slot := material(Color("#32312d"), .33, .8)

	# Die-cast instrument with stepped, chamfered face, gasket, and two inset windows.
	chassis("Enclosure", Vector3.ZERO, BODY_SIZE, .010, enclosure)
	chassis("FaceBezel", Vector3(0,0,-.033), Vector3(.346,.107,.016), .008, casting)
	chassis("DustGasket", Vector3(0,0,-.0405),Vector3(.318,.090,.005),.004,seal)
	part("KeyStrip", Vector3(.125,0,-.041), Vector3(.054,.086,.005), silkscreen)
	for row in [VALUE_UP, VALUE_DOWN]:
		part("Recess", Vector3(-.028,row,-.042), Vector3(.259,.036,.004), glass)
	# Two short steel hold-downs; the pads extend 1 mm below the actual mesh top.
	for x in FOOT_X:
		var dx: float = x - BODY_CENTER.x
		part("MountFoot", Vector3(dx,FOOT_BOTTOM+.004-BODY_CENTER.y,FOOT_Z-BODY_CENTER.z), Vector3(.050,.008,.065), casting)
		part("FootUpright", Vector3(dx,(FOOT_BOTTOM+.008+FOOT_TOP)/2.0-BODY_CENTER.y,.010), Vector3(.036,FOOT_TOP-FOOT_BOTTOM-.008,.036), enclosure)
		bolt("MountBolt",Vector3(dx,FOOT_BOTTOM+.011-BODY_CENTER.y,-.020),Vector3.UP,screw,slot,.005)
	# Flush captive fasteners in the faceplate corners, separate from the status windows.
	for x in [-.163,.163]:
		for y in [-.040,.040]:
			bolt("BezelScrew",Vector3(x,y,-.042),Vector3.FORWARD,screw,slot,.004)

	var z := FACE_Z - BODY_CENTER.z - .0035
	word("ElectricalKey", "旁路",Vector3(.126,VALUE_UP,z),38,.00061,KEY_INK)
	word("SightKey", "井口",Vector3(.126,VALUE_DOWN,z),38,.00061,KEY_INK)
	electrical = word("ElectricalValue","",Vector3(VALUE_LEFT,VALUE_UP,z),VALUE_FONT_SIZE,VALUE_PIXEL_SIZE, INK)
	sighting = word("SightValue","",Vector3(VALUE_LEFT,VALUE_DOWN,z),VALUE_FONT_SIZE,VALUE_PIXEL_SIZE, INK)
	update_state({})

func update_state(s: Dictionary) -> void:
	var lock_text := "失电 · 模块待装"
	if s.get("latched",false):
		lock_text = "闭锁 · 待撤离核验"
	elif s.get("inserted",false):
		lock_text = "有电 · 末段未闭锁"
	# The camera is delayed. The hard-wired instrument only knows its power.
	var visible_text := "延时影像可用" if s.get("inserted",false) else "影像离线"
	write_value(electrical, lock_text)
	write_value(sighting, visible_text)

func write_value(label: Label3D, message: String) -> void:
	if label.text == message:
		return
	label.text = message
	label.position.x = VALUE_LEFT - .5 * TYPE.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,VALUE_FONT_SIZE).x * VALUE_PIXEL_SIZE

func word(part_name: String, contents: String, center: Vector3, size: int, pixel: float, ink: Color) -> Label3D:
	var label := Label3D.new()
	label.name = part_name
	label.font = TYPE
	label.text = contents
	label.font_size = size
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = ink
	label.rotation.y = PI
	label.position = center
	label.render_priority = 0
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.alpha_scissor_threshold = .45
	# Indicator characters remain legible in low light; geometry itself is lit.
	label.shaded = false
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.no_depth_test = false
	add_child(label)
	return label

func chassis(part_name: String, center: Vector3, dimensions: Vector3, bevel: float, surface: StandardMaterial3D) -> void:
	# Eight corner-clipped points on four rings give real face/edge highlights.
	var x := dimensions.x*.5
	var y := dimensions.y*.5
	var z := dimensions.z*.5
	var depth := minf(bevel*.60, z*.60)
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = [
		ring(x-depth,y-depth,-z,bevel),
		ring(x,y,-z+depth,bevel),
		ring(x,y,z-depth,bevel),
		ring(x-depth,y-depth,z,bevel),
	]
	for r in range(rings.size()-1):
		for i in 8:
			var j := (i+1)%8
			triangle(shape,rings[r][i],rings[r+1][i],rings[r+1][j])
			triangle(shape,rings[r][i],rings[r+1][j],rings[r][j])
	for i in 8:
		var j := (i+1)%8
		triangle(shape,Vector3(0,0,-z),rings[0][i],rings[0][j])
		triangle(shape,Vector3(0,0,z),rings[3][j],rings[3][i])
	shape.generate_normals()
	mesh_node(part_name,center,shape.commit(),surface)

func ring(x: float, y: float, z: float, b: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-x+b,-y,z),Vector3(x-b,-y,z),Vector3(x,-y+b,z),Vector3(x,y-b,z),Vector3(x-b,y,z),Vector3(-x+b,y,z),Vector3(-x,y-b,z),Vector3(-x,-y+b,z)])

func triangle(shape: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	shape.set_smooth_group(-1)
	shape.add_vertex(a); shape.add_vertex(b); shape.add_vertex(c)

func part(part_name: String, center: Vector3, size: Vector3, surface: StandardMaterial3D) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return mesh_node(part_name, center, box, surface)

func bolt(part_name: String, center: Vector3, facing: Vector3, surface: StandardMaterial3D, groove: StandardMaterial3D, radius: float) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius*.82
	cylinder.bottom_radius = radius
	cylinder.height = .003
	cylinder.radial_segments = 10
	var head := mesh_node(part_name, center, cylinder, surface)
	head.basis = Basis(Quaternion(Vector3.UP,facing))
	var strike := part(part_name+"Slot",center+facing*.0016,Vector3(radius, .0005, .001),groove)
	strike.basis = head.basis * Basis(Vector3.UP,.58)

func mesh_node(part_name: String, center: Vector3, mesh: Mesh, surface: StandardMaterial3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.material_override = surface
	node.position = center
	add_child(node,true)
	return node

func material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.metallic = metallic
	surface.roughness = roughness
	return surface
