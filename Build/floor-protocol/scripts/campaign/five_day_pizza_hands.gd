extends "res://scripts/campaign/five_day_board_hands.gd"
## Reuse the original Skin arm extraction and source-rig IK, for every diner.
var _meal: WeakRef
var meal:
	get: return _meal.get_ref() if _meal else null

func build(owner,p):
	_meal=weakref(owner); player=p; equipment=p.equipment; rig=equipment.rig
	name="PizzaOriginalHandContacts"; rig.skeleton_updated.connect(capture)

func usable() -> bool:
	return meal!=null and meal.w!=null and is_instance_valid(player) and is_instance_valid(equipment) and player.equipment==equipment and equipment.rig==rig and meal.seated(player.peer_id) and not player.downed and not player.hidden and not player.captured

# In the actor's frame +Z is forward, so a diner's right is -X.
# Keep the crust in the hand: only the tip recedes with each bite.
const RADIAL=Vector3(-.8,0,.6)
const BOARD=Basis(RADIAL,Vector3.UP,Vector3(-.6,0,-.8))
const GRIP=Vector3(.176,0,0)
var support_error=INF
var lip_error=INF
var palm=Vector3.ZERO
var lip=Vector3.ZERO
var captured_frame=-1

func _process_modification():
	if not usable() or not equipment.palms.has("right"): return
	var amount=meal.mouth_amount()
	var basis=player.avatar.global_basis.orthonormalized()
	var bite=meal.bite()
	var face=equipment.pizza_mouth()
	lip=face.get("point",player.avatar.to_global(Vector3(0,1.07,.15)))
	var pickup=player.avatar.to_global(Vector3(-.19,.908,.46))
	var to_mouth=lip+basis*(RADIAL*(GRIP.x-meal.Slice.BITTEN[bite])-Vector3.UP*.014)
	var target=pickup.lerp(to_mouth,amount)+Vector3.UP*.04*sin(amount*PI)
	# Solve in the same Skin frame that is rendered, not a stale wrist pose
	# restored by Skeleton3D at the end of the previous frame.
	equipment.solve("left",player.avatar.to_global(Vector3(.225,.86,.415)))
	var down=-basis.y; var forward=basis.z
	equipment.orient_grip("left",Basis(down,forward,down.cross(forward)))
	equipment.orient_pizza_grip(RADIAL)
	for i in 2:
		var support=equipment.pizza_skin_support(basis)
		if support.is_empty(): return
		var wrist=equipment.world_pose(equipment.chains.right.hand).origin
		var goal=wrist+target-support.point
		equipment.reach_with_clavicle(equipment.chains.right,goal)
		equipment.solve("right",goal)
		equipment.orient_pizza_grip(RADIAL)

func capture():
	if not usable():
		if is_instance_valid(arms): arms.hide()
		return
	var basis=player.avatar.global_basis.orthonormalized()
	var support=equipment.pizza_skin_support(basis)
	if support.is_empty() or not meal.slices.has(player.peer_id): return
	palm=support.point
	var pose=Transform3D(basis*BOARD, palm-basis*BOARD*GRIP)
	var bite=meal.bite()
	for piece in meal.slices[player.peer_id]: piece.global_transform=pose
	var held=meal.slices[player.peer_id][bite]
	support_error=(held.global_transform*GRIP).distance_to(support.vertex)
	lip_error=(held.global_transform*Vector3(meal.Slice.BITTEN[bite],.014,0)).distance_to(lip)
	captured_frame=Engine.get_process_frames()
	update_arms()
