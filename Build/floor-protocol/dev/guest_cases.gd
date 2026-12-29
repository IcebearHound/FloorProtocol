extends RefCounted
## Real campaign marks shared by the disposable preview and regression run.
const Marks=preload("res://dev/inbreath_cases.gd")
const Items=Marks.Items
const STOPS={"Carton":"D1-02","Extension":"D1-04","Exposure":"D2-01","Convoy":"D2-03","Collar":"D3-01","Witness":"D3-01","Supper":"D3-03",
	"Glass":"D3-05","Berth":"D4-04","Listener":"D5-05",
	"Slip":"D4-01","Sign":"D4-01","Oilskin":"D5-04","Team":"D5-04",
	"Spider":"D4-02","Plan":"D5-02","Visitor":"D5-02",
	"Well":"D5-03","Bridge":"E-01","Freight":"E-02"}

# Only a local, disposable preview uses a stand-in. Not a network bot.
static func companion(c,at: Vector3,yaw: float):
	var g=c.game
	assert(g.practice and g.players.size()==1)
	g.roster[2]=g.roster[1].duplicate(true)
	g.roster[2].name="同行人"
	g._spawn_player(2)
	var body=g.players[2]
	body.set_physics_process(false)
	c.member_tokens[2]="b".repeat(64)
	# Deliberately not in ready_peers: no remote recipient for RPCs.
	body.global_position=at
	body.rotation.y=yaw
	body.yaw=yaw
	body.target_yaw=yaw
	body.set_meta("guest_rehearsal",true)
	return body

static func release(c):
	var body=c.game.players.get(2)
	if not is_instance_valid(body) or not body.has_meta("guest_rehearsal"): return
	if is_instance_valid(c.social):
		if body.has_meta("print_sitter"): c.social.views.erase(2)
		c.social.handsets.erase(2)
	c.member_tokens.erase(2)
	c.game.roster.erase(2)
	c.game.players.erase(2)
	body.queue_free()

static func handset(c,body,up: bool):
	assert(c.game.practice and body.has_meta("print_sitter") and c.game.players[2]==body)
	# Only the public holding pose. No account, camera, code or RPC.
	body.inventory.equipped="phone" if up else "none"
	c.social.views[2]={"pose":"reading" if up else "","kind":""}

static func studio(c):
	var p=c.game.local_player
	var at=c.five_day.approach("home_door")+Vector3.FORWARD*.51
	c.rehouse_player(p.peer_id,at+Vector3.RIGHT*1.91)
	aim(p,Vector3.LEFT)
	var body=companion(c,at,-PI*.5)
	body.set_meta("print_sitter",true)
	handset(c,body,true)
	return body

static func aim(p,v: Vector3):
	p.yaw=atan2(-v.x,-v.z)
	p.rotation.y=p.yaw
	p.pitch=atan2(v.y,Vector2(v.x,v.z).length())

static func dawn(w,who,aboard: bool) -> Vector3:
	var c=w.c
	var f=c.model.data.five_day
	var e=w.evacuation
	var s=e.state()
	f.injury={"actor":who.id,"token":who.token,"time":90,"part":"前臂","treated":true}
	w.Rules.apply_effects(c.model,"D5-07","record",who)
	Items.effect(w,"D5-07","record",who.id)
	f.items.merge({"blueprint":true,"plate_rubbing":true,"well_tools":true},true)
	f.world.well_tools={"mode":"evacuated","progress":1.,"holder":0,"token":"","blocked":false}
	var reserve=w.preparation.reserve.state()
	reserve.gear.blueprint=true
	reserve.gear.plate_rubbing=true
	reserve.radio_cell=true
	reserve.goods.water=2
	var tunnel=w.underground.state()
	tunnel.metro_power=true
	tunnel.metro_latched=true
	tunnel.gates.municipal=0.
	tunnel.gates.metro=0.
	w.Rules.apply_effects(c.model,"E-01","radio",who)
	e.route.ensure_gate_roster(s.route)
	s.route.gate_secured=true
	s.route.gate_passed[who.token]=true
	var at=e.route.start+Vector3(-.47,.156,0.)
	if not aboard:
		f.done={"radio":true,"observe":true,"open":true,"steps":true,"sign":true}
		s.route.crossings[who.token]=1
	else:
		f.done={"batch":true,"route":true,"answer":true,"terminal":true,"medical":true,"train":true}
		s.route.crossings[who.token]=3
		# Start after the safe door is cleared, using the same handoff as
		# a pre-junction save. This stop rehearses the waybill, not the queue.
		s.erase("junction")
		e.journey.initialize(s,f)
		e.effect("E-02","medical",who.id)
		e.effect("E-02","train",who.id)
		at=e.entry+Vector3(-.18,.035,1.67)
	s.route.cargo={"mode":"held","holder":who.token,"position":[at.x,at.y+.67,at.z],"crossed":aboard}
	return c.ORIGIN+at

static func place(c,episode: String):
	var w=c.five_day
	var p=c.game.local_player
	var f=c.model.data.five_day
	w.air.reset()
	release(c)
	f.world.actors={}
	f.world.erase("event")
	var event=STOPS[episode]
	w.underground.focus_sessions.clear()
	if event in ["E-01","E-02"]: f.world.erase("evacuation")
	w.Rules.enter(c.model,event)
	if event in ["D4-04","D5-04"]: w.preparation.initialize("D4-02")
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
		"Exposure":
			f.done={"ask":true,"label":true,"station":true,"reject":true,"real_label":true,"receive":true}
			f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"received"}
			f.world.delivery_received=true
			f.world.delivery_placed=true
			for actor in f.world.actors.values(): actor.phase="left"
			w.Rules.apply_effects(c.model,event,"receive",who)
			var path=c.targets.home_door.global_position+Vector3.BACK*4.31
			here=Marks.Ground.floor_at(c,path,.31,3.6)+Vector3.UP*.023
			facing=here+Vector3(-5.,1.12,-.78)
		"Convoy":
			f.done={"register":true,"cart":true,"tag":true}
			var finish=w.fuel.CART_END
			f.world.fuel.cart=[finish.x,finish.y,finish.z]
			for task in ["register","cart","tag"]: w.fuel.effect(event,task,who)
			here=w.approach("fuel_window")
			facing=w.fuel.inspection_point()+Vector3.UP*1.94
		"Collar","Witness":
			c.model.data.evidence.erase("five_hitcher")
			f.done.ask=true
			f.world.actors.hospital_logistics.phase="waiting"
			f.items.cloth=true
			here=w.approach("home_door")+Vector3.FORWARD*.51
			facing=here+Vector3(3.5,1.35,0.)
			if episode=="Witness":
				var other=companion(c,here,PI*.5)
				here+=Vector3.RIGHT*1.91
				facing=other.global_position+Vector3.UP*1.46
				c.model.data.supplies.flashlight=2
				p.inventory.equipped="none"
				p.flashlight=false
		"Supper":
			here=w.approach("pizza_table")
			facing=w.station_target("pizza_table").global_position
		"Glass":
			if "D3-01" not in f.history: f.history.append("D3-01")
			f.done.materials=true
			w.Rules.apply_effects(c.model,event,"materials",who)
			w.reinforcement.effect(event,"materials",who)
			for door in ["front","back"]:
				var row=f.world.reinforcement.doors[door]
				for task in [door+"_check",door+"_fit",door+"_test",door]:
					f.done[task]=true
					w.Rules.apply_effects(c.model,event,task,who)
					w.reinforcement.effect(event,task,who)
				row.tested=true
				row.locked=true
			here=w.approach("back_door")+Vector3(.38,0,.47)
			facing=(w.night.pane.global_transform*w.night.pane.mesh.get_aabb()).get_center()+Vector3.UP*.24
		"Berth":
			f.done={"fixed":true,"clear":true,"bot":true,"handoff":true,"outside":true,"distance":true,"signal":true,"close":true,"repair_shutter":true,"repair_inner":true,"sweep_lower":true,"sweep_0":true}
			f.world.recovery={"shutter":true,"inner":true}
			here=w.approach("five_clear_room_0")
			facing=c.ORIGIN+Vector3(-17.36,5.676,-23.26)
			p.inventory.equipped="none"
			p.flashlight=false
		"Listener":
			here=w.approach("wired_speaker")+Vector3(.21,0,.15)
			facing=w.refuge_radio.washroom.to_global(Vector3(1.22,1.82,.06))
		"Slip","Sign":
			c.model.data.evidence.erase("five_carbon")
			f.done={"ask":true,"camera":true,"callback":true,"reject":true}
			w.group_visit.effect(event,"reject",who)
			here=w.approach("side_window")+Vector3(-.56,0,0)
			facing=c.targets.five_side_window.global_position
			if episode=="Sign":
				var helper=companion(c,here+Vector3(-.12,0,.7),-PI*.5)
				aim(helper,facing-helper.global_position-Vector3.UP*1.64)
				helper.target_yaw=helper.yaw
				here.z-=.39
		"Oilskin","Team":
			c.model.data.evidence.erase("five_coat")
			f.done.delay=true
			f.world.actors.clear()
			here=w.approach("home_door")+Vector3(2.3,0,-.79)
			facing=here+Vector3(0.,1.16,-3.1)
			if episode=="Team":
				here=w.approach("home_door")+Vector3(2.91,0,-.44)
				facing=here+Vector3(-1.57,1.21,0.)
				companion(c,here+Vector3(-3.14,0.,0.),-PI*.5)
		"Spider":
			if "D4-01" not in f.history: f.history.append("D4-01")
			f.done={"route":true,"food":true,"water":true,"order":true,"pickup":true,"windows":true,"cameras":true,"power":true,"alarm":true}
			f.local_order={"status":"received","fulfillment":"community_stock","camera_count":3}
			for site in w.preparation.surveillance.required():
				c.model.data.cameras[site]={"battery":120.,"online":true}
			f.world.preparation.merge({"stock_received":true,"alarm_tested":true,"backup_connected":true,"backup_seconds":1200.},true)
			var unit=w.preparation.robot
			var bot=c.spiderbot.actor
			var start=unit.FETCH+unit.FETCH.direction_to(unit.DOCK)*.56
			bot.position=start
			bot.rotation.y=0.
			bot.velocity=Vector3.ZERO
			bot.safe=bot.global_position
			c.model.data.spiderbot.merge({"owned":true,"paired":true,"packed":false,"battery":99.,"position":[start.x,start.y,start.z],"yaw":0.},true)
			here=c.ORIGIN+unit.FETCH+Vector3(1.06,.05,.72)
			facing=c.ORIGIN+unit.FETCH+Vector3.UP*.14
			c.model.data.supplies.flashlight=2
			p.inventory.equipped="none"
			p.flashlight=false
		"Plan","Visitor":
			c.model.data.evidence.erase("five_scale_room")
			f.done.folder=true
			w.Rules.apply_effects(c.model,event,"folder",who)
			if Items.bag(c.model.data,who.token).get("blueprint",0)==0:
				Items.effect(w,event,"folder",who.id)
			here=c.ORIGIN+w.preparation.robot.FETCH+Vector3(.86,.07,3.62)
			facing=here+Vector3(.0,.95,-.76)
			p.inventory.equipped="none"
			p.flashlight=false
			if episode=="Visitor":
				var other=companion(c,here+Vector3(0.,0.,-2.21),PI)
				facing=other.global_position+Vector3(0.,1.18,.47)
				# Only the stand-in in a disposable rehearsal can start
				# mid-reading. In the campaign this is an actual peer.
				w.underground.state().route_read[c.member_tokens[2]]=1.37
				w.underground.request(2,"read")
		"Well":
			var u=w.underground
			var r=u.repair
			f.cage_claim=who.id
			f.done={"cage":true,"plate":true,"module":true,"mark":true}
			f.items.erase("plate_rubbing")
			u.lift.state().merge({"owner":who.id,"token":who.token,"height":u.well.BOTTOM,"riding":false,"resetting":false,"door":1.,"door_goal":1.},true)
			r.state().merge({"selected":r.expected(c.model.data),"inserted":true,"return_age":3.,"plate_seen":2.,"mark_seen":1.5,"latched":false,"turn":0.,"call_sent":true},true)
			u.state().metro_power=true
			u.state().metro_latched=false
			p.inventory.equipped="none"
			p.flashlight=false
			here=c.ORIGIN+r.BENCH+Vector3(.318,.04,-1.48)
			facing=c.ORIGIN+r.BENCH+Vector3(.21,1.62,-.137)
		"Bridge","Freight":
			here=dawn(w,who,episode=="Freight")
			var e=w.evacuation
			p.flashlight=false
			p.inventory.equipped="none"
			if episode=="Bridge":
				facing=c.ORIGIN+e.bridge+Vector3(-.03,1.1,.056)
			else:
				const Seat=preload("res://scripts/campaign/return_freight.gd")
				facing=c.ORIGIN+Seat.address(e)+Vector3.UP*.95
	c.rehouse_player(p.peer_id,here)
	aim(p,facing-here-Vector3.UP*1.57)
	Items.reconcile(c,p.peer_id)
	c.public=c.model.public_view()
	if episode in ["Witness","Spider"]: c.campaign_inventory.equip("flashlight")
	if episode=="Plan": c.campaign_inventory.equip("blueprint")
	if episode in ["Bridge","Freight"]: c.equip_owned_item(1,"evac_toolbox")
	c.update_stage()
	w.update_visuals(0.)
	return here
