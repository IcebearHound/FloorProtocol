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

func _process_modification():
	if not usable(): return
	var amount=meal.mouth_amount(); var basis=player.avatar.global_basis.orthonormalized()
	var pickup=player.avatar.to_global(Vector3(.23,.86,.32))
	var mouth=player.avatar.to_global(Vector3(.08,1.03,.19))
	for bone in rig.get_bone_count():
		if player.avatar.Motion.tag(rig.get_bone_name(bone))=="head":
			mouth=(rig.global_transform*rig.get_bone_global_pose(bone)).origin+basis*Vector3(.08,-.12,.15); break
	for side in ["left","right"]:
		if not equipment.chains.has(side) or not equipment.palms.has(side): continue
		var at=pickup.lerp(mouth,amount) if side=="right" else player.avatar.to_global(Vector3(-.22,.84,.29))
		equipment.solve(side,at)
		var normal=basis*Vector3.UP; var fingers=basis*Vector3.BACK
		equipment.orient_grip(side,Basis(normal,fingers,normal.cross(fingers)))

func capture():
	if not usable():
		if is_instance_valid(arms): arms.hide()
		return
	meal.bind_slice(player,equipment); update_arms()
