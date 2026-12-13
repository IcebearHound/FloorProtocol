extends "res://dev/qa_five_day_continuous.gd"
## Resume the actual bridge landing. No station flags, movement, custody
## or train state is injected into this test.
var turn=0
var plate_checked=false

func route():
	var e=c.five_day.evacuation
	var t=e.transfer
	if not check(c.public.five_day.event in ["E-01","E-02"] and is_instance_valid(t.train_tag),"moving doorway has a physical plate"): return
	var leaves=e.train_doors.filter(func(leaf): return leaf.boarding)
	if not check(leaves.size()==2 and leaves[0].side!=leaves[1].side,"boarding doors slide apart, not on top of each other"): return
	var span=[]
	for leaf in leaves:
		var b: AABB=leaf.node.global_transform*leaf.node.mesh.get_aabb()
		span.append(b.end.x if leaf.side<0 else b.position.x)
	if not check(absf(span[0]-span[1])<.003 and absf(span[0]-c.ORIGIN.x-e.entry.x)<.003,"closed sliding leaves actually meet over the boarding barrier"): return
	if not check(t.badge.text==e.state().sources.staff.credential and t.section.text==e.state().sources.entrance.section,"yellow line stand belongs to this save"): return
	await capture_endpoint("arrival")
	await dawn_evacuation_route()

func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	if label=="original station walkway and public stair":
		turn+=1
		if turn in [2,6,9,10]:
			var delta=to-p.position
			p.yaw=atan2(-delta.x,-delta.z); p.pitch=0.; await step(6)
			await capture_endpoint("turn-"+str(turn))
	return await super.walk_line(label,to,sprint,precision)

func reclaim_evacuation_case() -> bool:
	var e=c.five_day.evacuation
	if e.route.carrying(c.public,1):
		if not check(p.inventory.equipped=="evac_toolbox" and not c.panel.visible,"confirmation puts the original packed case back into the carrier's hand without opening the bag"): return false
	return await super.reclaim_evacuation_case()

func aim(target: Node3D):
	var e=c.five_day.evacuation
	if target==c.targets.five_evac_train and not plate_checked and not c.public.five_day.done.has("train"):
		plate_checked=true
		p.pitch=-1.32; await step(198)
		if not check(not e.state().observed_train and e.bar.collision_layer==1,"a floor stare cannot verify the carriage"): return
		await super.aim(target)
		if not check(c.aim()=="five_evac_train" and e.transfer.carriage.text==e.state().sources.plate.car,"the actual sliding leaf number is on the active ray"): return
		await step(59)
		var lamps=e.transfer.plate_lamps
		if not check(lamps.size()==6 and lamps.front().emission_energy_multiplier>1. and lamps.back().emission_energy_multiplier<.2 and "▰" not in c.prompt.text,"progress lives on the sliding door, never in a text bar"): return
		await capture_endpoint("plate-reading")
		p.pitch=-1.2; await step(12)
		if not check(e.state().observations[c.member_tokens[1]].get("train",0)==0.,"an interrupted number check restarts"): return
	await super.aim(target)
	if target==c.targets.five_evac_train: await capture_endpoint("number")
