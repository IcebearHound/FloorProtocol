extends "res://dev/qa_five_day_continuous.gd"
## Stop after the first physical isolation. A route check, not a simulation:
## use the saved controller and doors, not teleports, immunity or a frozen AI.
const Interior=preload("res://dev/qa_early_indoor_escape.gd")

func route():
	if not check(current_endpoint()=="D1-03" and not c.public.five_day.branches.has("door"),"resume before the decision at the front door"): return
	if not await Interior.prepare(self): return
	if not await wait_actor("aunt","waiting"): return
	if not await visitor("ask"): return
	await exit_dialogue()
	if not await physical("open"): return
	if not await Interior.escape(self,"aunt","d1-open"): return
	if current_endpoint()=="D1-03" and not await physical("isolate",false): return
	check(current_endpoint()=="D1-04" and c.public.five_day.branches.get("door","")=="open" and not c.public.five_day.branches.get("broken_window",false),"door loop protects the glass and reaches the community call")
	var aunt=c.public.five_day.world.actors.aunt
	check(not p.downed and not aunt.chasing and not aunt.has("tell"),"isolation ends the pursuit without a pending attack")
