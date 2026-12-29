extends RefCounted
## Real campaign marks shared by the disposable preview and regression run.
const Marks=preload("res://dev/inbreath_cases.gd")
const Items=Marks.Items
const STOPS={"Carton":"D1-02","Extension":"D1-04","Convoy":"D2-03"}

static func aim(p,v: Vector3):
	p.yaw=atan2(-v.x,-v.z)
	p.rotation.y=p.yaw
	p.pitch=atan2(v.y,Vector2(v.x,v.z).length())

static func place(c,episode: String):
	var w=c.five_day
	var p=c.game.local_player
	var f=c.model.data.five_day
	w.air.reset()
	f.world.actors={}
	var event=STOPS[episode]
	w.Rules.enter(c.model,event)
	c.public=c.model.public_view()
	w.initialize_event()
	var here=Vector3.ZERO
	var facing=Vector3.ZERO
	var who={"id":p.peer_id,"token":c.member_tokens[p.peer_id],"online":c.game.players.keys()}
	match episode:
		"Carton":
			here=w.approach("parcel_desk")+Vector3.FORWARD*.91
			facing=here+Vector3(0,1.1,-1.2)
			f.done={"sms":true,"parcel":true}
			w.Rules.apply_effects(c.model,event,"parcel",who)
			var at=here-c.ORIGIN
			f.world.cargo={"holder":who.id,"token":who.token,"position":[at.x,at.y,at.z],"stored":false}
			p.inventory.equipped="parcel"
		"Extension":
			f.done.incoming=true
			here=w.approach("home_door")+Vector3.FORWARD*.63
			facing=c.targets.home_door.global_position
		"Convoy":
			f.done={"register":true,"cart":true,"tag":true}
			var finish=w.fuel.CART_END
			f.world.fuel.cart=[finish.x,finish.y,finish.z]
			for task in ["register","cart","tag"]: w.fuel.effect(event,task,who)
			here=w.approach("fuel_window")
			facing=w.fuel.inspection_point()+Vector3.UP*1.94
	c.rehouse_player(p.peer_id,here)
	aim(p,facing-here-Vector3.UP*1.57)
	Items.reconcile(c,p.peer_id)
	c.public=c.model.public_view()
	c.update_stage()
	w.update_visuals(0.)
	return here
