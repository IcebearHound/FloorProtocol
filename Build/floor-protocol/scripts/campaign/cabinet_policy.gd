extends RefCounted
## Bathroom supplies are the only player storage. Other usable cabinets are
## hiding places or the ground-floor network cabinet.
static func storage(key: String) -> bool:
	var base=preload("res://scripts/campaign/neighborhood_layout.gd").base_key(key)
	return base=="bath_storage" or ["medicine","washbasin","vanity_drawers"].any(func(part): return part in key)

static func network(key: String) -> bool:
	return key in ["cabinet_housea_side","cabinet_houseb_side"]

static func apply(rig):
	if rig.get_meta("interaction_policy",false): return
	rig.set_meta("interaction_policy",true)
	if network(rig.key) or storage(rig.key): rig.can_hide=false
	var archive=bool(rig.get_meta("story_archive",false))
	var usable=storage(rig.key) or network(rig.key) or rig.can_hide or rig.key=="five_archive_cabinet" or archive
	rig.set_meta("can_open",usable)
	var area=rig.get_node_or_null("Interaction")
	if area:
		var emergency=preload("res://scripts/campaign/neighborhood_layout.gd").base_key(rig.key)=="bath_storage"
		area.set_meta("title","应急物资箱 · 二楼大卫生间" if emergency else "卫生间储物柜" if storage(rig.key) else "弱电检修柜" if network(rig.key) else "柜子 · 躲藏" if rig.can_hide else "检修资料柜")
		area.collision_layer=4 if usable else 0
	if archive:
		# The story adapter may opt in after ordinary small-cabinet policy has
		# removed these tags. They remain attached to the actual solid surfaces.
		for body in rig.find_children("*","PhysicsBody3D",true,false): body.set_meta("campaign_target",rig.key)
	if not usable:
		for body in rig.find_children("*","PhysicsBody3D",true,false):
			if body.has_meta("campaign_target"): body.remove_meta("campaign_target")
