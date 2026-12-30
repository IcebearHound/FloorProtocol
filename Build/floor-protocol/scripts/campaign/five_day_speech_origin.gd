extends RefCounted
## Use the authored speaker's body or device, independently of task stations.
const Actor=preload("res://scripts/dialogue/dialogue_actor.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")

static func resolve(c,entry: Dictionary) -> Dictionary:
	var kind=str(entry.get("voice_source",""))
	var key=str(entry.get("source_key",""))
	if kind=="phone": return {"available":true,"remote":true}
	# Authored references may outlive a despawned body until the next world
	# refresh. Validate the Variant before assigning it to a typed Node slot.
	var node
	match kind:
		"actor":
			if key=="evac_receiver":
				if c.five_day.evacuation.staff.size()>0: node=c.five_day.evacuation.staff[0]
			else: node=c.five_day.actors.get(key)
		"player": node=c.game.players.get(int(entry.get("actor",0)))
		"device":
			if key=="pizza_radio": node=c.five_day.pizza.radio
			elif key=="train_pa": node=c.five_day.evacuation.pa_speaker
			else: node=c.targets.get(key)
		"node":
			match key:
				"parcel_courier": node=c.household_view.courier
				"shop_staff": node=c.map.get_node_or_null("Buildings/SixTwelve/Shopkeeper")
				"clinic_nurse": node=c.five_day.clinic.nurse
				"clinic_patient": node=c.five_day.clinic.patient
				"pizza_host":
					if is_instance_valid(c.five_day.pizza.props): node=c.five_day.pizza.props.get_node_or_null("PizzaHost")
		"site":
			if key=="clinic_echo":
				var fittings=c.five_day.clinic.fittings
				if is_instance_valid(fittings) and fittings.is_visible_in_tree():
					return {"available":true,"remote":false,"at":fittings.knock.global_position}
			if key=="fuel_inspection":
				var bay=preload("res://scripts/campaign/forecourt_shift.gd").BAY
				var listener=c.game.local_player
				var origin=c.ORIGIN+Space.point(c,"B02",bay)
				if is_instance_valid(listener) and c.five_day.fuel.passage.inside(listener.global_position):
					origin=c.five_day.fuel.passage.centre+Vector3.UP*1.8
				return {"available":true,"remote":false,"at":origin}
	if not is_instance_valid(node) or not node.is_inside_tree(): return {"available":false}
	var avatar=Actor.find_avatar(node) if kind in ["actor","player","node"] else null
	var at=Actor.eye(avatar) if is_instance_valid(avatar) else node.global_position+(Vector3.ZERO if kind=="device" else Vector3.UP*1.4)
	# Carry the knock across the cut. Keep its bearing towards the glass
	# even for a listener on the far side of the road, then let the next
	# conversation come from the actual mouth behind the counter.
	if key=="fuel_staff" and entry.get("station","")=="five_fuel_wake":
		var listener=c.game.local_player
		if is_instance_valid(listener):
			var head=listener.global_position+Vector3.UP*1.5
			var bearing=at-c.five_day.fuel.passage.street(listener.global_position)
			bearing.y=0.
			at=head+bearing.limit_length(1.85)
	# The marker remains the sole audible source. Only articulation follows
	# the resident actually staffing this window; no nearest-actor fallback.
	if kind=="node" and key=="shop_staff" and c.public.get("five_day",{}).get("event","")=="D1-05":
		var shift=c.five_day.visitors.clerk.shift
		if is_instance_valid(shift) and shift.active and is_instance_valid(shift.actor) and shift.actor.is_visible_in_tree():
			avatar=shift.actor
	return {"available":true,"remote":false,"at":at,"avatar":avatar if kind in ["actor","node"] else null}
