extends RefCounted
## One menu-local night shift time drives the physical hands, UI and interaction text.
const START_SECONDS=23*3600+17*60

static func seconds_at(elapsed: float) -> int:
	return posmod(START_SECONDS+int(floorf(elapsed)),24*3600)

static func display_at(elapsed: float) -> String:
	var seconds=seconds_at(elapsed)
	return "%02d:%02d" % [seconds/3600,(seconds/60)%60]

static func update(model: Node3D,elapsed: float):
	var seconds=seconds_at(elapsed)
	model.get_node("HourHand").rotation.z=-TAU*fposmod(float(seconds),43200.0)/43200.0
	model.get_node("MinuteHand").rotation.z=-TAU*fposmod(float(seconds),3600.0)/3600.0
	model.get_node("SecondHand").rotation.z=-TAU*float(seconds%60)/60.0
