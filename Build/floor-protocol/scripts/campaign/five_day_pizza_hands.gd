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
# Feed the tip towards the mouth, not the fingers. Keep the palm facing
# across the body as the crust gets shorter and the elbow comes in.
const PALM_AXIS=Vector3(-.96,0,-.28)
var support_error=INF
var lip_error=INF
var palm=Vector3.ZERO
var lip=Vector3.ZERO
var captured_frame=-1
var cup_error=INF

func _process_modification_with_delta(_delta: float):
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
	var s=meal.c.public.five_day.world.pizza
	var seat=int(s.seats[str(player.peer_id)])
	var cup=meal.drinks.motion(s,seat)
	var take=meal.drinks.grasp(s,seat)
	var grip=cup*Vector3(.093,.061,-.087)
	var wrist_at=player.avatar.to_global(Vector3(.206,.864,.366).lerp(grip,take))
	equipment.reach_with_clavicle(equipment.chains.left,wrist_at)
	equipment.solve("left",wrist_at)
	var frame=basis*cup.basis*Basis(Vector3.UP,-.79*take)*Basis(Vector3.BACK,-PI*.5*take)*Basis(Vector3.DOWN,Vector3.BACK,Vector3.LEFT)
	equipment.orient_grip("left",frame)
	cup_error=equipment.world_pose(equipment.chains.left.hand).origin.distance_to(player.avatar.to_global(grip)) if take>.999 else INF
	equipment.orient_pizza_grip(PALM_AXIS)
	for i in 2:
		var support=equipment.pizza_skin_support(basis)
		if support.is_empty(): return
		var wrist=equipment.world_pose(equipment.chains.right.hand).origin
		var goal=wrist+target-support.point
		equipment.reach_with_clavicle(equipment.chains.right,goal)
		equipment.solve("right",goal)
		equipment.orient_pizza_grip(PALM_AXIS)

func update_arms():
	# Seated blends the hips down 58 cm. Do not expose standing shoulders
	# above the eye during that blend or a stale pose after resuming.
	if not usable() or float(meal.c.public.five_day.world.pizza.elapsed)<.23 or captured_frame<Engine.get_process_frames()-1:
		if is_instance_valid(arms): arms.hide()
		return
	super.update_arms()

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
