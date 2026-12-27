extends "res://dev/qa_five_day_continuous.gd"
## Resume the actual post-retrieval checkpoint whose parcel was stowed.
func route():
	if not check(c.five_day.carrying(c.public,p.peer_id) and p.inventory.equipped=="phone","restore original parcel custody while holding the phone"): return
	await step(3)
	if not check(not c.five_day.can_set_down_parcel() and "放下包裹" not in c.handbook.quickbar.text and "双手搬运" not in c.prompt.text,"stowed parcel does not claim both hands"): return
	await capture_endpoint("stowed")
	if not await take_out_owned("parcel"): return
	await step(25)
	if not check("G 放下包裹" in c.handbook.quickbar.text and "放下包裹" not in c.prompt.text and c.five_day.parcel.is_visible_in_tree(),"held HUD follows the actual visible parcel"): return
	await capture_endpoint("held")
