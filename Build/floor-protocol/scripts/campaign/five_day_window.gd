extends RefCounted
## Presentation follows host-owned damage. Original pane and collision are
## restored on checkpoint reload; structural window frames are never replaced.
var c
var pane: MeshInstance3D
var collision: StaticBody3D
var boards: Node3D
const Edges=preload("res://scripts/campaign/sheared_glass.gd")
var edges: Edges.Sill
const Setting=preload("res://scripts/campaign/glazing_yoke.gd")
var press: Setting.Press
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
	var floor_mesh=c.map.get_node("Buildings/A02/Floor_01")
	var floor_box: AABB=c.map.global_transform.affine_inverse()*floor_mesh.global_transform*floor_mesh.get_aabb()
	edges=Edges.make(root,frame_bounds,floor_box.end.y)
	shards=edges.loose
	press=Setting.fit(root,pane,frame_bounds,floor_box.end.y)
	press.update(c)
	emergency.setup(c.five_day,self); boards=emergency.bundle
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
	pane=null; collision=null; boards=null; shards=null; edges=null; press=null; ready_audio=false

func update():
	if not is_instance_valid(pane): return
	var state=c.public.five_day.get("world",{}).get("window",{})
	var broken=bool(state.get("broken",false)) and not c.public.five_day.branches.get("glass_repaired",false)
	pane.visible=not broken; collision.collision_layer=0 if broken else 1
	press.update(c)
	emergency.visuals()
	# On a checkpoint or a late join, settle instantly. An actual new break
	# follows the host clock until the shards have bounced inside the room.
	var fresh=ready_audio and broken and not heard_break
	edges.update(broken and press.progress<.426,state.get("clean",false),fresh,Edges.FALL if state.get("face",false) else float(state.get("elapsed",0)))
	var hits=int(state.get("hits",0))
	if ready_audio and hits>heard_hits: c.game.sound.spatial("door_knock",c.five_day.station_target("home_door").global_position,-21+hits*2)
	if fresh: c.game.sound.spatial("five_glass",edges.impact,-17)
	if ready_audio and state.get("face",false) and not heard_face: c.game.sound.spatial("attack_breath",edges.impact,-18)
	heard_hits=hits; heard_break=state.get("broken",false); heard_face=state.get("face",false)
