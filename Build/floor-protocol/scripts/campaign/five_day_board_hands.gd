extends "res://scripts/campaign/paired_arm_view.gd"
## Reuse the player's equipment IK and original Skin. A single world kit
## follows final palm surfaces; no held-prop factory or replacement hands.
var _boards: WeakRef
var boards:
	get: return _boards.get_ref() if _boards else null
func build(owner,p):
	_boards=weakref(owner); player=p; equipment=p.equipment; rig=equipment.rig
	name="EmergencyBoardHandContacts"; view_name="EmergencyOriginalSkinArms"
	rig.skeleton_updated.connect(capture)

func usable() -> bool:
	return boards!=null and boards.w!=null and is_instance_valid(player) and player.inventory.equipped=="window_boards" and is_instance_valid(equipment) and player.equipment==equipment and equipment.rig==rig and boards.carrying(boards.w.c.public,player.peer_id) and not player.downed and not player.hidden and not player.captured and not player.traversing

func _process_modification_with_delta(_delta: float):
	if not usable(): return
	for side in ["left","right"]:
		if not equipment.chains.has(side) or not equipment.palms.has(side): return
	var basis=player.avatar.global_basis.orthonormalized()
	# Take the load on the heel of the left palm. Raise the thinner
	# bundle as boards leave it; yield briefly under each departing slat.
	# The host's progress also freezes this weight shift on interruption.
	var rows=boards.rows_in_place(boards.w.c.public.five_day.world.emergency_boards)
	var stroke=fmod(rows,1.)
	var lift=smoothstep(.0,.32,stroke)*(1.-smoothstep(.50,.96,stroke))
	var settle=sin(PI*smoothstep(.51,.97,stroke))
	var load_height=1.112+.085*rows/boards.COUNT+.026*lift-.015*settle
	var low=Vector3(.145,load_height-(.36 if player.crouching else 0.),.324+.021*lift)
	equipment.solve("left",player.avatar.to_global(low))
	open_hand("left",basis.y,basis.z)
	var pose=boards.pushing_pose(player,equipment,rows)
	var chain=equipment.chains.right
	var target=pose*Vector3(-.151,-.032,-boards.TOP)
	# Work back from an actual point on the skinned palm, not the wrist
	# bone. Both hands remain on the original rig even in first person.
	var normal=pose.basis.z
	var fingers=pose.basis.y
	open_hand("right",normal,fingers)
	var contact=equipment.palm_contact("right",pose.basis,2,1.)
	var wrist=target-pose.basis*contact
	equipment.reach_with_clavicle(chain,wrist)
	equipment.solve("right",wrist)
	open_hand("right",normal,fingers)

func capture():
	if not usable():
		if is_instance_valid(arms): arms.hide()
		return
	boards.bind_hands(player,equipment)
	show_hands()
