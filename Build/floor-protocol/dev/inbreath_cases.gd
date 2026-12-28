extends RefCounted
## Entry marks for the disposable player preview and the map tests. Equip
## via the campaign ledger and enter the real task, not a second test level.
const Items=preload("res://scripts/campaign/physical_items.gd")
static func place(c,episode: String):
	var w=c.five_day
	var f=c.model.data.five_day
	w.air.reset()
	f.world.actors={}
	var id=c.game.local_player.peer_id
	var event={"Laundry":"D2-02","Alley":"D2-04","Storm":"D3-02"}[episode]
	w.Rules.enter(c.model,event)
	c.public=c.model.public_view()
	w.initialize_event()
	var here=Vector3.ZERO
	var facing=Vector3.ZERO
	match episode:
		"Laundry":
			f.done["ticket"]=true
			f.done["load"]=true
			w.laundry.effect(event,"ticket",{"id":id})
			w.laundry.effect(event,"load",{"id":id})
			here=w.approach("laundry_dryer")
			facing=w.station_target("laundry_dryer").global_position
		"Alley":
			f.done={"call":true,"isolate":true,"module":true,"cover":true}
			f.world.alley.step=3
			here=w.approach("alley_panel")
			facing=w.station_target("alley_panel").global_position
		"Storm":
			here=w.approach("shop_safe")
			facing=here+Vector3(-14,5.3,0)
	c.rehouse_player(id,here)
	var p=c.game.local_player
	var direction=facing-here-Vector3.UP*1.52
	p.yaw=atan2(-direction.x,-direction.z)
	p.rotation.y=p.yaw
	p.pitch=atan2(direction.y,Vector2(direction.x,direction.z).length())
	Items.reconcile(c,id)
	c.public=c.model.public_view()
	c.update_stage()
	w.update_visuals(0.)
	return here
