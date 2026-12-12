extends Node3D
## Shared handset geometry, plus a scannable, unshaded screen in the world.
const BODY_SCALE=.028
const FRONT_LENS=Vector3(.48,3.54,.32)*BODY_SCALE
var social
var player
var screen: MeshInstance3D
var material: StandardMaterial3D
var last_code="uninitialized"
func _ready():
	name="HeldPhone"
	var body=Node3D.new(); body.scale=Vector3.ONE*BODY_SCALE; add_child(body)
	preload("res://scripts/campaign/phone_device.gd").build_handset(body)
	screen=MeshInstance3D.new(); screen.name="QRCodeDisplay"
	var quad=QuadMesh.new(); quad.size=Vector2(.118,.118); screen.mesh=quad; screen.position=Vector3(0,.025,.0085); add_child(screen)
	material=StandardMaterial3D.new(); material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST; screen.material_override=material
	if player.local: social.c.mesh_layers(self,4)
	if is_instance_valid(player.equipment): player.equipment.items["phone"]=self
	hide()
func code_center() -> Vector3: return screen.global_position
func front_camera_pose() -> Transform3D:
	# Handset glass faces +Z; Camera3D views along -Z. Use the real lens
	# above the screen, after the hand rig has positioned the world handset.
	return Transform3D(global_basis.orthonormalized()*Basis(Vector3.UP,PI),to_global(FRONT_LENS))
func code_corners() -> PackedVector3Array:
	var result=PackedVector3Array(); var half=(screen.mesh as QuadMesh).size*.5
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]: result.append(screen.to_global(Vector3(corner.x*half.x,corner.y*half.y,0)))
	return result
func _process(_delta):
	var v=social.views.get(player.peer_id,{})
	var pose=str(v.get("pose",""))
	visible=player.held_item.shows("phone") and not player.downed and not player.hidden
	if is_instance_valid(player.equipment) and player.equipment.chains.has("right"):
		visible=visible and player.equipment.current_item=="phone"
		if player.local and social.c.panel.visible and social.c.modal_key=="handbook" and not social.c.handbook.phone.camera_app.live: visible=false
	if not visible: return
	var code=social.payload(player.peer_id) if not str(v.get("kind","")).is_empty() else ""
	if code!=last_code:
		last_code=code; material.albedo_texture=social.QR.texture(code) if not code.is_empty() else null; material.albedo_color=Color.WHITE if not code.is_empty() else Color("16383a")
	if not is_instance_valid(player.equipment) or not player.equipment.chains.has("right"):
		global_transform=player.global_transform*Transform3D(Basis(Vector3.UP,0 if code.is_empty() else PI),Vector3(.26,1.4,-.40))
func _exit_tree():
	if is_instance_valid(player) and is_instance_valid(player.equipment) and player.equipment.items.get("phone")==self: player.equipment.items.erase("phone")
