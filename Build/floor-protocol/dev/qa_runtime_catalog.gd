extends SceneTree
## Run through the standalone player's own resource remaps. Only the
## lookup keys cross the process boundary, never the expected answers.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Items=preload("res://scripts/campaign/item_catalog.gd")

func _initialize():
	var event=""
	var item=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--event-id="): event=arg.trim_prefix("--event-id=")
		if arg.begins_with("--item-id="): item=arg.trim_prefix("--item-id=")
	var entry=Rules.catalog().get(event,{})
	var stock=Items.DEFINITIONS.get(item,{})
	if not entry.has("title") or not stock.has("price"):
		push_error("Unknown event or unpriced item: "+event+" / "+item)
		quit(1)
		return
	print("RUNTIME_CATALOG ",JSON.stringify({"event":event,"title":entry.title,"item":item,"price":stock.price}))
	quit()
