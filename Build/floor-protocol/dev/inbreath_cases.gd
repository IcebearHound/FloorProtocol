extends RefCounted
## Entry marks for the disposable player preview and the map tests. Equip
## via the campaign ledger and enter the real task, not a second test level.
const Items=preload("res://scripts/campaign/physical_items.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const STOPS={"Blackout":"D1-05","Receipt":"D2-01","Laundry":"D2-02","Alley":"D2-04","Storm":"D3-02","Ward":"D3-02","Procession":"D4-02","Windows":"D4-02","Pulse":"D5-02","Stairs":"D1-05","Road":"D3-03","Ladder":"D5-05"}

static func foot(w) -> Vector3:
	var at=w.seventh.house.to_global(Vector3(1.68,.486,.15))
	return w.c.residential_space.restore_position(w.c,at,w.seventh.landing())

static func upstairs(c):
	return c.targets["access_"+c.five_day.underground.SHAFT+"_up"]

static func dark_street(w) -> Vector3:
	var board=w.preparation.boarding.boards.north
	var out=-board.global_basis.z
	for length in [6.2,4.5,3.3,8.6,10.3]:
		var guess=board.global_position+out*length
		guess.y=w.approach("five_board_north").y
		var at=Ground.floor_at(w.c,guess,.68,1.6)+Vector3.UP*.026
		if at.is_finite() and w.c.residential_space.clear_position(w.c,at): return at
	return w.approach("home_door")+out*5.8

static func collect_screens(w,id: int):
	var c=w.c
	var f=c.model.data.five_day
	var who={"id":id,"token":c.member_tokens[id],"online":c.game.players.keys()}
	for key in ["route","food","water","order","pickup"]:
		f.done[key]=true
		if key in ["order","pickup"]:
			w.Rules.apply_effects(c.model,"D4-02",key,who)
			w.preparation.effect("D4-02",key,who)
	w.Rules.Run.refresh(c.model.data,c.game.players.size())

static func place(c,episode: String):
	var w=c.five_day
	var f=c.model.data.five_day
	w.air.reset()
	f.world.actors={}
	var id=c.game.local_player.peer_id
	var event=STOPS[episode]
	w.Rules.enter(c.model,event)
	c.public=c.model.public_view()
	w.initialize_event()
	var here=Vector3.ZERO
	var facing=Vector3.ZERO
	match episode:
		"Blackout":
			f.done.map=true
			here=dark_street(w)
			facing=w.preparation.boarding.boards.north.global_position
		"Stairs":
			for key in ["map","flashlight","bag","receipt","refuse","paper_map","store"]: f.done[key]=true
			here=foot(w)
			facing=here-w.seventh.house.global_basis.x*3.+Vector3.UP*2.31
		"Road":
			var guess=w.approach("shop_safe")+Vector3(-20.,0,4.)
			here=Ground.floor_at(c,guess)+Vector3.UP*.028
			facing=here+Vector3(12,1.27,0)
		"Ladder":
			f.done={"wire":true,"descend":true}
			f.world.underground.metro_power=true
			f.world.underground.gates.metro=0.
			f.world.false_platform.opened=true
			var entry=c.map.get_node("Entrances/"+w.underground.SHAFT)
			here=c.map.to_global(entry.get_meta("tunnel_position"))+Vector3.RIGHT*.84
			facing=upstairs(c).global_position+Vector3.UP*.24
		"Receipt":
			f.done.ask=true
			f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
			here=w.approach("home_door")
			facing=c.targets.home_door.global_position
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
		"Ward":
			var clinic=w.clinic
			var state=f.world.clinic
			var delivered=clinic.CART_ROUTE.back()
			state.cart=[delivered.x,delivered.y,delivered.z]
			state.cart_leg=clinic.CART_ROUTE.size()
			for task in ["cargo","trolley"]:
				f.done[task]=true
				clinic.effect(event,task,{"id":id})
			here=w.approach("hospital_lane")
			facing=c.ORIGIN+clinic.Space.point(c,"B01",Vector3(-82.3,1.32,-45.4))
		"Procession":
			f.done.route=true
			w.Rules.Run.refresh(c.model.data,c.game.players.size())
			var guess=w.approach("shop_safe")+Vector3(0,0,4.)
			here=Ground.floor_at(c,guess)+Vector3.UP*.028
			facing=here+Vector3(-12,.88,0)
		"Windows":
			collect_screens(w,id)
			here=w.approach("five_board_east")
			facing=w.station_target("five_board_east").global_position
		"Pulse":
			w.preparation.initialize("D4-02")
			var bank=w.preparation.boarding
			bank.grant()
			for key in bank.TASKS:
				bank.effect("board_"+key)
			f.done={"folder":true}
			w.Rules.apply_effects(c.model,event,"folder",{"id":id,"token":c.member_tokens[id],"online":[id]})
			here=w.approach("five_board_east")
			facing=c.Layout.house_node(c).to_global(Vector3(2.4,2.21,4.5))
			if c.home_lighting.fixtures.has("home_light_living"):
				facing=c.home_lighting.fixtures.home_light_living.rig.global_position+Vector3.DOWN*.88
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
