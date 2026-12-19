extends RefCounted
## The neighbourhood also hosts a free-play camera kit. The five-day
## residents only have the grey parcel and the community mounting points.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const VISIT={"entry":"entry_camera","backyard":"side_camera"}
var points={}
var layers={}

func bind(c,mounts: Dictionary):
	restore()
	for key in c.targets:
		if not key.begins_with("camera_"): continue
		var site=key.trim_prefix("camera_")
		if site in mounts or not c.targets[key] is Area3D: continue
		points[site]=c.targets[key]
		layers[site]=points[site].collision_layer

func restore():
	for site in points:
		if is_instance_valid(points[site]): points[site].collision_layer=layers[site]
	points.clear(); layers.clear()

static func removable(site: String,kit: Dictionary) -> bool:
	return site!="entry" and not kit.has(site)

static func refit(data: Dictionary,site: String) -> bool:
	# A recovered side camera can go back on the original wall, without
	# awarding another delivery, another kit, or a second task completion.
	if site!="backyard" or data.cameras.has(site) or not Rules.active(data): return false
	var f=data.five_day
	return "D2-01" in f.history or f.event=="D2-01" and f.done.has("side_camera")

static func service(data: Dictionary) -> bool:
	return data.get("power",600)<480 and data.get("supplies",{}).get("battery",0)>0

func sync(data: Dictionary):
	for site in points:
		var on=data.cameras.has(site)
		if not on and site in VISIT:
			on=refit(data,site) or data.five_day.event=="D2-01" and Rules.available(data,Rules.find_task(data,VISIT[site]))
		var layer=layers[site] if on else 0
		if points[site].collision_layer!=layer: points[site].collision_layer=layer
