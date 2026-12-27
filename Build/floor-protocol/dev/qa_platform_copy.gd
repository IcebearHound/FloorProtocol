extends "res://dev/qa_five_day_continuous.gd"
## Observe the actual register. No extra button presses for passengers
## and no ticket substitutes for the physical badge or platform plate.
func capture_endpoint(tag: String="endpoint"):
	if tag=="dawn-radio-slip":
		var slip=c.five_day.refuge_radio.deck.dispatch_note
		var heard=c.public.five_day.world.evacuation.sources.radio
		check(slip.copied and c.public.evidence.has("five_dawn_broadcast"),"the pencil stamp follows the recorded receipt")
		for field in ["time","batch","section","carriage","destination","answer"]:
			check(slip.entry[field]==heard[field] and str(heard[field]) in slip.accessibility_name,"morning copy includes "+field)
		await step(14)
		check(slip.pressed==1. and not slip.is_processing(),"mark settles without a second submission")
	if tag in ["source-batch","source-route","source-answer","source-terminal","source-train","incoming","invited","dial","source-medical"]:
		var slip=c.panel_body.find_child("BroadcastCopy",true,false)
		if tag=="source-medical":
			check(not is_instance_valid(slip),"no passenger information on the medical handover")
		elif tag in ["incoming","invited","dial"]:
			check(is_instance_valid(slip) and not slip.visible,"no answer before the registered call: "+tag)
		elif check(is_instance_valid(slip) and slip.is_visible_in_tree(),"morning copy beside the actual reader: "+tag):
			var radio=c.public.five_day.world.evacuation.sources.radio
			var what=["batch","section"] if tag in ["source-batch","source-route"] else ["answer"] if tag=="source-answer" else ["destination","carriage"]
			for field in what:
				check(str(radio[field]) in slip.reference,"the "+field+" on the stub comes from the independent radio")
			var bounds=slip.get_global_rect()
			check(c.panel.get_global_rect().encloses(bounds),"the comparison fits inside the dock")
			for button in slip.get_parent().get_children():
				if not (button is Button and button.is_visible_in_tree()): continue
				check(not bounds.intersects(button.get_global_rect()),"live key stays clear of the slip: "+button.accessibility_name)
	await super.capture_endpoint(tag)
