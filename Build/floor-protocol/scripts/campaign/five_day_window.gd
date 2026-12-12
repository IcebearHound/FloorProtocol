extends RefCounted
## Presentation follows host-owned damage. Original pane and collision are
## restored on checkpoint reload; structural window frames are never replaced.
var c
var pane: MeshInstance3D
var collision: StaticBody3D
var boards: Node3D
var shards: Node3D
var frame_bounds: AABB
var heard_hits=0
var heard_break=false
var heard_face=false
var ready_audio=false
var original_pane: MeshInstance3D
var original_collision: StaticBody3D
var pane_parts: Node3D
var emergency=preload("res://scripts/campaign/five_day_emergency_boards.gd").new()

func setup(chapter,root: Node3D):
	c=chapter; original_pane=c.map.get_node("Buildings/A02/Glass_005")
	original_collision=original_pane.get_node("AssetCollision")
	var frame=c.map.get_node("Buildings/A02/Window_frame_001")
	var frame_box=c.map.global_transform.affine_inverse()*frame.global_transform*frame.mesh.get_aabb()
	var parts=preload("res://scripts/campaign/five_day_glass.gd").parts(original_pane.mesh,c.map.global_transform.affine_inverse()*original_pane.global_transform,frame_box)
	pane_parts=Node3D.new(); pane_parts.name="IndividualSidePanes"; root.add_child(pane_parts)
	var largest=0.0
	for mesh in parts:
		var part=MeshInstance3D.new(); pane_parts.add_child(part); part.mesh=mesh; part.global_transform=c.map.global_transform
		part.material_override=original_pane.get_active_material(0); part.create_trimesh_collision()
		var b=c.map.global_transform.affine_inverse()*part.global_transform*mesh.get_aabb()
		if b.size.z*b.size.y>largest: largest=b.size.z*b.size.y; pane=part
	collision=pane.get_child(0); original_pane.hide(); original_collision.collision_layer=0
	frame_bounds=c.map.global_transform.affine_inverse()*pane.global_transform*pane.mesh.get_aabb()
	emergency.setup(c.five_day,self); boards=emergency.bundle
	shards=Node3D.new(); shards.name="SideWindowFragments"; root.add_child(shards)
	var material=StandardMaterial3D.new(); material.albedo_color=Color(.30,.50,.53,.60); material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; material.cull_mode=BaseMaterial3D.CULL_DISABLED; material.roughness=.1
	# Small fragments derive from this pane's material and remain inside its
	# footprint; they are cosmetic and never block the escape path.
	for i in 18:
		var piece=MeshInstance3D.new(); var mesh=ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		mesh.surface_add_vertex(Vector3(-.07,0,-.04)); mesh.surface_add_vertex(Vector3(.09,.015,-.025)); mesh.surface_add_vertex(Vector3(.01,0,.13)); mesh.surface_end()
		piece.mesh=mesh; piece.material_override=material; shards.add_child(piece)
		piece.position=Vector3(frame_bounds.position.x-.35-float(i%3)*.22,.585,frame_bounds.position.z+.2+float(i)*.24)
		piece.rotation.y=i*1.9
	var state=c.public.five_day.get("world",{}).get("window",{})
	heard_hits=int(state.get("hits",0)); heard_break=state.get("broken",false); heard_face=state.get("face",false)
	ready_audio=true
	if not c.game.sound.samples.has("five_glass"):
		c.game.sound.samples["five_glass"]=load("res://assets/five-day/glass-shatter.wav")
	update()

func restore():
	emergency.restore()
	if is_instance_valid(original_pane): original_pane.show()
	if is_instance_valid(original_collision): original_collision.collision_layer=1
	pane=null; collision=null; boards=null; shards=null; ready_audio=false

func update():
	if not is_instance_valid(pane): return
	var state=c.public.five_day.get("world",{}).get("window",{})
	var broken=bool(state.get("broken",false)) and not c.public.five_day.branches.get("glass_repaired",false)
	pane.visible=not broken; collision.collision_layer=0 if broken else 1
	emergency.visuals(); shards.visible=broken and not state.get("clean",false)
	var hits=int(state.get("hits",0))
	if ready_audio and hits>heard_hits: c.game.sound.spatial("door",c.five_day.station_target("home_door").global_position,-21+hits*2)
	if ready_audio and broken and not heard_break: c.game.sound.spatial("five_glass",pane.global_position,-17)
	if ready_audio and state.get("face",false) and not heard_face: c.game.sound.spatial("attack_breath",pane.global_position,-18)
	heard_hits=hits; heard_break=state.get("broken",false); heard_face=state.get("face",false)
