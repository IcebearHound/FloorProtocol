extends "res://dev/qa_record_desk.gd"
## Resume after qa_registry_walk --contact, using a new local phone album.
## Both sources should survive the complete absence of player captures.
const Evidence=preload("res://scripts/campaign/record_index.gd")

func route():
	var id="fact:"+Evidence.PRINT
	var facts=c.public.evidence.duplicate(true)
	if not check(facts.has(Evidence.PRINT) and not c.services.photos.has(Evidence.PRINT),"saved receipt, clean device"): return
	if not await phone_app("记录与核验"): return
	await step(12)
	if not check(is_instance_valid(desk()) and desk().book.reels.facts.size()==facts.size(),"two frames index once"): return
	if not await select(id): return
	if not await fits(): return
	var right=desk().picture(id)
	if not check(is_instance_valid(right) and right.resource_path.ends_with("pane.res"),"print is not a screenshot of the player facing the desk"): return
	await capture_endpoint("second")
	await push(KEY_Q)
	if not check(desk().fixed==Evidence.WITNESS and desk().selected==id,"Q pairs original rather than the adjacent SMS"): return
	var left=desk().picture(desk().fixed)
	if not check(left!=right and left.resource_path.ends_with("yard.res") and left.get_size()==right.get_size(),"two distinct original plates"): return
	if not await fits(): return
	await capture_endpoint("both")
	if not await tap("LeftPhoto"): return
	if not check(desk().zoom==Evidence.WITNESS,"inspect earlier exposure"): return
	await capture_endpoint("original")
	await push(KEY_F)
	if not check(desk().fixed==Evidence.WITNESS and desk().zoom.is_empty(),"zoom folds to pair"): return
	await push(KEY_Q)
	if not check(desk().fixed.is_empty() and desk().selected==id,"fold first print away"): return
	await push(KEY_TAB)
	check(c.public.evidence==facts and not c.services.photos.has(Evidence.PRINT),"viewing cannot create or replace receipts")
