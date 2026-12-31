extends RefCounted
## The notebook is an information/inventory UI, never a scene action chooser.
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
var c
var page="home"
var fridge_station="fridge"
var tracked_job=""
var tracked_place=""
# Approvals and rejections share one ordered reliable channel. Retire
# clicks on a manual route change, but consume their replies before a
# later click can take the compass back from the selected task.
var pending_pins=0
var _retired_pins=0
var _route_mode="task"
var map_route_mode: String:
	get: return _route_mode
	set(value):
		_route_mode=value
		_retired_pins+=pending_pins
		pending_pins=0
var approach_intent: Array=[]
var map_route_cache={}
var map_route_signature=[]
var map_route_cached_at=-1000
var map_route_cached_start=Vector3.INF
var map_route_query=NavigationPathQueryParameters3D.new()
var map_route_result=NavigationPathQueryResult3D.new()
var tracked_event=""
var map_zoom=1.0
var map_frame_request=false
var map_focus_request=Vector3.INF
const MAP_CENTER=Vector2(10,-2.5)
var map_center=MAP_CENTER
var navigation=preload("res://scripts/campaign/residential_navigation.gd").new()
var phone=preload("res://scripts/campaign/phone_ui.gd").new()
var quickbar: Label
var stamina: TextureProgressBar
var markers: Control


func setup(chapter,screen: Control):
	c=chapter; phone.setup(c,self)
	quickbar=c.label("",16); quickbar.position=Vector2(390,852); quickbar.size=Vector2(1000,40); quickbar.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; screen.add_child(quickbar)
	stamina=preload("res://scripts/campaign/pixel_status_bar.gd").create("stamina")
	stamina.max_value=140; screen.add_child(stamina)
	markers=preload("res://scripts/campaign/world_markers.gd").new(); markers.chapter=c; markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen.add_child(markers)

func open(selected: String="story",sound: bool=true):
	if c.actions.mandatory(): return
	phone.open(selected,sound)

func running_home() -> bool:
	return c.five_day.enabled() and c.State.FiveDay.running_home(c.public.five_day)

func destination() -> String:
	# Keep pins intact for later, but don't send a runner back to the cord.
	if running_home(): return "home_door"
	if c.five_day.enabled() and c.five_day.seventh.in_scene(): return ""
	if c.five_day.Hunt.replaces_objective(c.public,c.game.multiplayer.get_unique_id()): return ""
	if c.five_day.enabled() and c.State.FiveDay.Work.sealing(c.public.five_day):
		var frame=c.State.FiveDay.Work.next_door(c.public.five_day)
		return "five_frame_"+frame if not frame.is_empty() else ""
	var key=unscoped_destination()
	var fault=Shift.night_fault(c.public)
	if fault in ["alarm","backup","unplugged"] and (tracked_place.is_empty() or key in ["pantry","five_fixed_alarm"]):
		key=c.five_day.preparation.night_service(fault).key
	elif key.is_empty() and c.five_day.enabled() and c.public.five_day.event=="D4-04":
		if Shift.alarm_shortcut(c.public.five_day) and not c.five_day.lure.bedroom(c.game.multiplayer.get_unique_id()):
			key="bed"
	var night=c.public.get("five_day",{})
	if key=="bed" and night.get("event","") in ["D4-02","D4-04"] and night.done.has("cache") and (night.event=="D4-02" or night.done.has("seventh")):
		var step=c.five_day.preparation.bedtime_step(c.public,c.game.multiplayer.get_unique_id())
		if step.has("phone") and c.phone_power.away_from_dock():
			var dock=c.phone_power.needed_dock()
			if not dock.is_empty(): return dock
		key=step.get("key","bed")
	if key=="five_side_window" and c.public.get("five_day",{}).get("event","")=="D1-03":
		var boards=c.five_day.window.emergency
		var kit=boards.destination(c.public)
		if not kit.is_empty() and is_instance_valid(c.targets.get(kit)): return kit
	if key=="five_camera_console" and c.public.get("five_day",{}).get("event")=="D4-02":
		var mount=c.five_day.preparation.surveillance.socket()
		if not mount.is_empty(): return mount
	if not c.Layout.active(c): return key
	if key in ["pipe","bath","bath_door","portable_radio"] and c.public.get("five_day",{}).get("event","") in ["D5-04","D5-05","D5-06","D5-07","E-01"]: return key # one shared refuge in A02
	var house=c.Layout.assignment(c,c.game.multiplayer.get_unique_id()).house
	if key=="bed":
		var room=int(c.Layout.assignment(c,c.game.multiplayer.get_unique_id()).slot)%3
		return "bed_room_"+str(room) if room>0 else "bed"
	if key=="spider_dock":
		var robot=c.public.get("spiderbot",{})
		if robot.get("paired",false) and not robot.get("packed",false): house=robot.get("house",house)
	if key in ["journal","bed","bath","pipe","vent","spider_dock"]: return c.Layout.scoped(house,key)
	return key

func safe_destination() -> Dictionary:
	return c.safe_guidance() if c.active and c.public.stage in c.SafeGuide.STAGES else {}

func waiting_for_departure() -> bool:
	var f=c.public.get("five_day",{})
	return f.get("event","")=="D4-01" and not f.done.has("slit") and f.get("world",{}).get("group_visit",{}).get("slit",false)

# The phone tile, its pin and the compass must follow the same physical
# substep. A handset-only action has no destination in the street.
func fifth_day_step() -> Dictionary:
	var f=c.public.five_day
	if not is_instance_valid(c.game.local_player): return {}
	match f.event:
		"D5-03": return c.five_day.underground.repair.next_step(f,c.game.local_player)
		"D5-04": return c.five_day.refuge.next_step()
	return {}

func unscoped_destination() -> String:
	var step=safe_destination()
	if not step.is_empty(): return str(step.key)
	# A device locator has no tracked_event, so the usual change of task
	# cannot retire a marker left over from the daytime alarm test.
	if tracked_place=="five_fixed_alarm" and preload("res://scripts/campaign/camera_watch_shift.gd").remote_alarm(c.public.get("five_day",{})):
		tracked_place=""; tracked_event=""; clear_approach_intent()
	if waiting_for_departure(): return ""
	# The latch takes priority over an old street waypoint, never deleting it.
	if c.public.get("five_day",{}).get("event","")=="D5-06":
		return c.five_day.hatch_struggle.next_step().get("key","")
	if c.public.get("five_day",{}).get("event","")=="E-02" and is_instance_valid(c.targets.get("five_evac_cargo")):
		var desk=c.five_day.evacuation.transfer
		if is_instance_valid(desk) and not desk.recover_case().is_empty(): return "five_evac_cargo"
	if c.State.FiveDay.parcel_lost(c.public) and is_instance_valid(c.targets.get("five_cargo")): return "five_cargo"
	# Once she leaves the junction, lead late arrivals to her door. At
	# the threshold let the player choose, without an arrow steering them.
	if c.five_day.enabled() and c.five_day.invitation.offered(c.public.five_day):
		if tracked_place.is_empty() or (not tracked_event.is_empty() and tracked_place in ["five_aunt","door_302"]):
			return "" if c.five_day.invitation.at_threshold(c.game.local_player) else "door_302"
	if tracked_event in ["D5-03","D5-04"] and c.five_day.enabled() and tracked_event==c.public.five_day.event:
		var current_step=fifth_day_step()
		if not current_step.is_empty() and (tracked_event=="D5-03" or not c.public.five_day.done.has("delay")):
			tracked_place=current_step.key
			if tracked_place.is_empty(): tracked_event=""; clear_approach_intent()
			return tracked_place
	if not tracked_place.is_empty() and c.targets.has(tracked_place):
		if c.five_day.enabled() and not tracked_event.is_empty():
			if tracked_place in c.State.Civic.Archive.PLACES and c.State.Civic.Archive.pinned(c):
				var next_stop=c.State.Civic.Archive.follow(c.public,c.game.local_player.peer_id)
				if not next_stop.is_empty() and is_instance_valid(c.targets.get(next_stop)):
					tracked_place=next_stop
					return tracked_place
			var current=tracked_event==str(c.public.five_day.event) and c.State.FiveDay.available_rows(c.public).any(func(task): return task_uses_route_key(task,tracked_place))
			if current: return tracked_place
			var id=str(c.public.five_day.event)
			var zone=c.task_focus.tracked_zone(tracked_event,tracked_place,id)
			if not zone.is_empty():
				var next=c.task_focus.current(c)
				if not next.is_empty() and c.task_focus.Workflow.zone(id,next.id)==zone:
					tracked_place=c.five_day.physical_key(next.station)
					return tracked_place
			tracked_place=""; tracked_event=""
		else: return tracked_place
	if c.five_day.enabled():
		var dock=c.phone_power.needed_dock()
		if not dock.is_empty() and not c.phone_power.can_pickup(): return dock
		if not c.five_day.phone_intro.current(c.public).is_empty(): return ""
		if c.public.five_day.event=="D1-02" and not c.five_day.counter_pickup.goal(c.five_day).is_empty():
			return "parcel_desk" if c.five_day.counter_pickup.on_pan(c.five_day) else ""
		if str(c.public.five_day.event) in preload("res://scripts/campaign/five_day_workflow.gd").WORK_EVENTS:
			var focused=c.task_focus.current(c)
			var station=c.State.FiveDay.guide_station(c.public.five_day,focused)
			return c.five_day.physical_key(station) if not station.is_empty() and station not in c.five_day.phone.STATIONS else ""
		if c.public.five_day.event=="E-01" and is_instance_valid(c.five_day.evacuation.lane):
			var route_step=c.five_day.evacuation.lane.next_step()
			if not route_step.is_empty(): return route_step.key
		if c.public.five_day.event=="D5-07" and is_instance_valid(c.game.local_player):
			var bedside=c.five_day.medical_care.next_step()
			if not bedside.is_empty(): return bedside.key
		if c.public.five_day.event in ["D5-03","D5-04"]:
			var step_now=fifth_day_step()
			if not step_now.is_empty(): return step_now.key
		if c.public.five_day.event=="D5-05":
			if is_instance_valid(c.game.local_player):
				var receiver_step=c.five_day.refuge_radio.next_step()
				if not receiver_step.is_empty(): return receiver_step.key
			var story=c.public.five_day
			var job=c.State.FiveDay.find_task(c.public,c.State.FiveDay.refuge_goal(story))
			return c.five_day.physical_key(c.State.FiveDay.guide_station(story,job))
		var tasks=c.State.FiveDay.available_rows(c.public)
		if c.public.five_day.event=="D4-01" and c.State.FiveDay.primary(tasks).get("id")=="callback":
			return "" # The first call is on the handset, not the upstairs monitor.
		# An optional pull cord must not send a runner back into the chase.
		# It remains usable in passing or explicitly trackable on the phone.
		if c.public.five_day.event in ["D2-04","D3-04"]:
			var required=c.State.FiveDay.primary(tasks)
			if not required.is_empty() and required.station not in c.five_day.phone.STATIONS: return c.five_day.physical_key(required.station)
		for task in tasks:
			if task.station not in c.five_day.phone.STATIONS: return c.five_day.physical_key(c.State.FiveDay.guide_station(c.public.five_day,task))
		# These actions happen in the handheld UI. The world target "phone"
		# is the community landline and must never be an automatic fallback.
		return ""
	return ""

func reset_map_tracking():
	tracked_place=""; tracked_event=""; tracked_job=""
	map_route_mode="task"
	_retired_pins=0
	clear_approach_intent()
	map_frame_request=false; map_focus_request=Vector3.INF
	map_zoom=1.; map_center=MAP_CENTER
	map_route_cache={}; map_route_signature=[]

func resolve_map_pin(accepted: bool):
	if _retired_pins>0:
		_retired_pins-=1
	elif pending_pins>0:
		pending_pins-=1
		if accepted: _route_mode="pin"

func map_pin_update(previous: Dictionary,pin: Dictionary):
	# A published baseline or a teammate's edit isn't our confirmation.
	if previous==pin: return
	if pin.is_empty():
		# Withdrawal isn't a placement reply. A new click can be in flight.
		_route_mode="task"
	else:
		resolve_map_pin(true)

func map_pin_position(pin) -> Vector3:
	if not pin is Dictionary: return Vector3.INF
	for field in ["x","z"]:
		if typeof(pin.get(field)) not in [TYPE_INT,TYPE_FLOAT]: return Vector3.INF
	var point=Vector3(float(pin.x),.15,float(pin.z))
	# Only genuinely old 2D records retain the original ground interpretation.
	if pin.has("y") or pin.has("layer"):
		if typeof(pin.get("y")) not in [TYPE_INT,TYPE_FLOAT] or typeof(pin.get("layer"))!=TYPE_INT: return Vector3.INF
		if pin.layer not in [0,1]: return Vector3.INF
		point.y=float(pin.y)
		if (point.y<-.5)!=(pin.layer==1) or (pin.layer==0 and point.y>=1.5): return Vector3.INF
	return c.map.to_global(point) if point.is_finite() else Vector3.INF

func marker_title(key: String) -> String:
	if key.begins_with("five_frame_") and (c.State.FiveDay.Work.sealing(c.public.get("five_day",{})) or c.public.get("five_day",{}).get("event","") in ["D4-02","D4-04"]):
		return c.State.FiveDay.Work.DOOR_NAMES[key.trim_prefix("five_frame_")]
	if key=="home_door" and running_home(): return "家门" if c.public.five_day.world.alley.get("arrived",false) else "跑回家"
	if key in c.State.Civic.Archive.PLACES and c.five_day.enabled():
		if key==c.State.Civic.Archive.KEEP: return "A04 · 旧屋看护人"
		return "A04 · 红灯下" if key==c.State.Civic.Archive.ROOM else "A04 · 廊下木桌"
	if key.begins_with("compound_G-"):
		var gate=key.get_slice("_",1)
		if Signs.GATES.has(gate): return "槐荫里 · "+Signs.GATES[gate]
	if key=="five_window_boards":
		return "玄关柜" if c.public.five_day.world.get("emergency_boards",{}).get("mode","")=="cabinet" else "应急板"
	if Signs.SHAFTS.has(key): return Signs.SHAFTS[key]+" · 下行"
	if key=="five_fixed_alarm" and c.public.get("five_day",{}).get("event","")=="D5-04": return "一楼警报器 · 外墙喇叭开关"
	if key=="pipe" and c.public.get("five_day",{}).get("event","") in ["D5-05","D5-07","E-01"]: return "蓝牌 · 电池收音机"
	return str(c.targets[key].get_meta("title","任务目的地")).get_slice("/",0)

# A pinned job keeps its real station identity. A loose required item changes
# only the approach, not task state, the map pin or the authority to use it.
func missing_item(key: String) -> Dictionary:
	if key=="" or map_route_mode=="pin" or c.public.get("physical_items",{}).get("ground",{}).is_empty(): return {}
	var player=c.game.local_player
	if not is_instance_valid(player): return {}
	var gear=preload("res://scripts/campaign/physical_items.gd")
	var event=c.public.get("five_day",{}).get("event","")
	if event=="E-02" and key in ["five_evac_receiver","five_evac_medic"]:
		var item="blueprint" if key=="five_evac_receiver" else "medical_record"
		return gear.loose(c.public,player.peer_id,item,player.global_position)
	if key=="pipe" and event in ["D5-05","D5-07","E-01"] and c.Domestic.radio_location(c.public)=="packed":
		return gear.loose(c.public,player.peer_id,"radio",player.global_position)
	var fault=Shift.night_fault(c.public)
	if (key=="five_fixed_alarm" and fault=="alarm") or (key=="pantry" and fault=="backup"):
		return gear.loose(c.public,player.peer_id,"battery",player.global_position)
	if key=="five_lower_stock" and fault=="unplugged":
		return gear.loose(c.public,player.peer_id,"portable_power",player.global_position)
	if event=="D4-02" and c.Layout.base_key(key) in ["bed","spider_dock"] and c.public.spiderbot.get("inventory_holder","")=="ground":
		return gear.loose(c.public,player.peer_id,"spiderbot",player.global_position)
	if tracked_place!=key or tracked_event.is_empty() or tracked_event!=event: return {}
	if key==c.State.Civic.Archive.DESK:
		return gear.loose(c.public,player.peer_id,c.State.Civic.Archive.FILE,player.global_position)
	for task in c.State.FiveDay.available_rows(c.public):
		var needed=gear.errand_item(tracked_event,str(task.id))
		if needed.is_empty() or not task_uses_route_key(task,key): continue
		var drop=gear.loose(c.public,player.peer_id,needed,player.global_position)
		if not drop.is_empty(): return drop
	return {}

func navigation_destination() -> Dictionary:
	# The platform closes behind the last entrant. No street pin or
	# handheld action can open it. Keep the pin for a genuine return.
	if c.active and c.public.get("five_day",{}).get("event","")=="D5-05" and c.State.FiveDay.platform_sealed(c.public.five_day):
		return {"title":c.goal_text(),"sealed":true}
	if running_home():
		# Aim for the reachable porch on the outside of a closed leaf.
		# Once opened, lead the runner over the threshold, not back outside.
		var inside=c.public.flags.get("home_door_open",false) or c.public.five_day.world.alley.get("arrived",false)
		var home=c.Layout.home_point(c,"EntryInside" if inside else "Visitor")
		return {"key":"home_door","pin":false,"goal":home,"title":marker_title("home_door")}
	# Keep the player's pin, but don't let it mask the timed escape route.
	if map_route_mode=="pin" and c.public.get("five_day",{}).get("event","")!="D5-06" and not c.State.FiveDay.Work.sealing(c.public.get("five_day",{})):
		var own=c.game.multiplayer.get_unique_id()
		var pin=c.map_pins.get(str(own),c.map_pins.get(own,{}))
		if pin is Dictionary and pin.is_empty(): return {"title":"点击地图设置标点"}
		var pin_goal=map_pin_position(pin)
		if not pin_goal.is_finite(): return {"title":"标点楼层无效 · 请重新标点"}
		return {"key":"pin:"+str(own),"pin":true,"goal":pin_goal,"title":"前往标点"}
	var key=destination()
	if key.is_empty():
		if waiting_for_departure(): return {"title":"留在屋里，等他们走远"}
		if Shift.night_fault(c.public) in ["alarm","backup","unplugged","clip"]: return {"title":c.direct_goal()}
		if c.five_day.enabled() and c.public.five_day.event in ["D5-06","D5-07"]: return {"title":c.direct_goal()}
		if c.five_day.enabled() and c.public.five_day.event=="D4-02" and c.task_focus.current(c).get("id","")=="rest":
			return {"title":c.direct_goal()}
		if c.five_day.enabled() and c.public.five_day.event=="D1-02":
			var pickup=c.five_day.counter_pickup.goal(c.five_day)
			if not pickup.is_empty(): return {"title":pickup}
		if c.five_day.enabled() and c.five_day.invitation.offered(c.public.five_day):
			return {"title":c.goal_text()}
		var actions=c.State.FiveDay.available_rows(c.public) if c.five_day.enabled() else []
		if actions.is_empty(): return {"title":"选择任务或点击地图标点"}
		var words=c.State.FiveDay.instruction(c.public,actions,c.game.multiplayer.get_unique_id())
		var mobile={"mobile":true,"title":words.trim_prefix("Tab 打开手机，").trim_prefix("Tab　")}
		# Only offer an app when there is no decision to make. A district
		# map task is already on its destination screen.
		var task=actions[0]
		if actions.size()==1 and not task.has("group") and task.station in c.five_day.phone.STATIONS and task.station!="phone_map":
			mobile.shortcut=c.public.five_day.event+"/"+str(task.id)
		return mobile
	if not is_instance_valid(c.targets.get(key)): return {"title":"选择任务或点击地图标点"}
	var fallen=missing_item(key)
	if not fallen.is_empty():
		return {"key":key,"pin":false,"recover":fallen.id,"goal":fallen.at,"title":"捡回"+c.campaign_inventory.item_title(fallen.item)}
	var target=c.targets[key]
	var point=target.global_position-Vector3.UP
	if target.has_meta("approach"): point=target.get_parent().to_global(target.get_meta("approach"))
	elif target.get_parent().has_meta("resident_index"): point=target.get_parent().global_position
	return {"key":key,"pin":false,"goal":point,"title":marker_title(key)}

func clear_approach_intent():
	approach_intent.clear()

func task_uses_route_key(task: Dictionary,key: String) -> bool:
	if task.get("id","")=="rollcall" and c.State.FiveDay.Forecourt.calling(c.public.five_day):
		return c.State.FiveDay.Forecourt.WITNESSES.has(key)
	var station=c.State.FiveDay.guide_station(c.public.five_day,task)
	return not station.is_empty() and station not in c.five_day.phone.STATIONS and c.five_day.physical_key(station)==key

# The notebook and the item slip both revalidate their live page before
# passing the same event-bound route here. This does not start a job.
func track_work(work: Dictionary):
	tracked_place="" if work.tracked else work.route
	tracked_event="" if work.tracked else c.public.five_day.event
	map_route_mode="task"
	clear_approach_intent()
	if not work.tracked: select_current_approach()

func select_current_approach():
	clear_approach_intent()
	if not c.five_day.enabled(): return
	var key=destination()
	if key.is_empty(): return
	var task=c.task_focus.current(c)
	if not task_uses_route_key(task,key):
		for option in c.State.FiveDay.available_rows(c.public):
			if task_uses_route_key(option,key): task=option; break
	if task_uses_route_key(task,key):
		approach_intent=[c.boot_generation,str(c.public.five_day.event),str(task.id),key]

func wants_staged_approach(key: String) -> bool:
	if key.is_empty() or map_route_mode!="task" or not c.five_day.enabled(): return false
	var event=str(c.public.five_day.event)
	# The task sheet already records an explicit, event-bound tracking target.
	# A standard landmark has no tracked event and must not enable this hint.
	if not tracked_place.is_empty():
		return tracked_place==key and tracked_event==event and c.State.FiveDay.available_rows(c.public).any(func(task): return task_uses_route_key(task,key))
	if approach_intent.size()!=4 or approach_intent[0]!=c.boot_generation or approach_intent[1]!=event or approach_intent[3]!=key: return false
	var task=c.State.FiveDay.find_task(c.public,approach_intent[2])
	return task_uses_route_key(task,key) and c.State.FiveDay.available(c.public,task)

# Only the active extension can make this original leaf unopenable. Other
# hospital tasks and pins continue to use ordinary world navigation.
func extension_isolation_locked(key: String) -> bool:
	if key!="five_medical_phone": return false
	return extension_lock_active(c.public,key,c.five_day.clinic.DOOR)

static func extension_lock_active(state: Dictionary,key: String,door_key: String) -> bool:
	var story: Dictionary=state.get("five_day",{})
	return key=="five_medical_phone" and story.get("event","")=="D3-02" and story.get("world",{}).get("clinic",{}).get("isolated",false) and not state.get("flags",{}).get(door_key+"_open",false)

func extension_opening(key: String) -> Node3D:
	if not extension_isolation_locked(key) or not is_instance_valid(c.map): return null
	return c.map.get_node_or_null("Buildings/B01/HospitalArchitecture/CarePassage2") as Node3D

static func opening_crossing(path: PackedVector3Array,frame: Node3D,start: Vector3) -> Dictionary:
	if frame==null or path.size()<2 or frame.to_local(start).z>=0: return {}
	var prev=frame.to_local(path[0])
	for i in range(1,path.size()):
		var next=frame.to_local(path[i])
		if prev.z<=0 and next.z>0:
			var cross=prev.lerp(next,-prev.z/(next.z-prev.z))
			if absf(cross.x)<1.15 and absf(cross.y)<.45:
				return {"position":frame.to_global(cross),"before":i,"title":"药房旁的侧门"}
		prev=next
	return {}


func extension_navigation_path(query: NavigationPathQueryParameters3D, key: String, path: PackedVector3Array) -> PackedVector3Array:
	if not extension_isolation_locked(key) or path.size()<2: return path
	var leaf=c.door_pivot(c.five_day.clinic.DOOR)
	if not is_instance_valid(leaf): return path
	var panel:=leaf.get_node_or_null("Door_swing") as MeshInstance3D
	if panel==null or not corridor_hits(path,panel,panel.get_aabb()): return path
	var hospital:=c.map.get_node_or_null("Buildings/B01") as Node3D
	if hospital==null: return PackedVector3Array()
	# Leave the ward on the pharmacy side, then cross to the phone by registration.
	# Its centre is read from the live paged scene, never from the door panel.
	var opening:=hospital.get_node_or_null("HospitalArchitecture/CarePassage2") as Node3D
	if opening==null: return PackedVector3Array()
	var centre:=hospital.to_local(opening.global_position)
	var from:=hospital.to_local(query.start_position)
	var goal:=hospital.to_local(query.target_position)
	if goal.z<=centre.z: return PackedVector3Array()
	var near:=hospital.to_global(centre+Vector3(0,.04,-1.73))
	var far:=hospital.to_global(centre+Vector3(0,.04,.83))
	# The far jamb is still behind the receiving counter. A free query from
	# there to registration can double back through the locked ward. Round
	# the counter in the public aisle at its surveyed handover depth first.
	var front: Vector3=c.five_day.clinic.Survey.get_meta("stations").five_medical_table[1]
	var aisle:=hospital.to_global(Vector3(centre.x,front.y,front.z))
	var stops=[aisle,hospital.to_global(front),query.target_position]
	# A fresh phone/HUD query on the threshold must not turn the player
	# back to the ward-side bend or lose the rest of the walk.
	var approach:=from.z<centre.z and absf(from.x-centre.x)>.65
	if from.z<centre.z: stops.push_front(far)
	if approach: stops.push_front(near)
	var result:=NavigationPathQueryResult3D.new()
	var leg:=NavigationPathQueryParameters3D.new()
	leg.map=query.map; leg.navigation_layers=query.navigation_layers
	leg.path_search_max_polygons=query.path_search_max_polygons; leg.path_postprocessing=query.path_postprocessing
	var chair:=c.five_day.clinic.chair as CharacterBody3D
	var seat:=chair.get_child(0) as CollisionShape3D if is_instance_valid(chair) else null
	if approach and seat!=null and seat.shape is BoxShape3D:
		var box_size: Vector3=seat.shape.size
		var direct:=extension_leg(leg,result,query.start_position,near)
		if corridor_hits(direct,seat,AABB(-box_size*.5,box_size),true):
			# Leave the parked chair's rear first, then take the open aisle
			# on the near side of the new frame. Do not clip the chair.
			var door_x:=hospital.to_local(leaf.global_position).x
			stops.push_front(hospital.to_global(Vector3(door_x+.62,.04,centre.z-1.90)))
			if from.x>door_x+.52 and from.x<door_x+.95 and from.z>.75 and from.z<centre.z:
				stops.push_front(hospital.to_global(Vector3(door_x+.52,.04,from.z)))
	var routed:=PackedVector3Array()
	var last:=query.start_position
	for stop in stops:
		var slice:=extension_leg(leg,result,last,stop)
		if slice.is_empty() or corridor_hits(slice,panel,panel.get_aabb()): return PackedVector3Array()
		if seat!=null and seat.shape is BoxShape3D:
			var box_size: Vector3=seat.shape.size
			if corridor_hits(slice,seat,AABB(-box_size*.5,box_size),routed.is_empty()): return PackedVector3Array()
		routed.append_array(slice.slice(1) if not routed.is_empty() and routed[-1].distance_squared_to(slice[0])<.0001 else slice)
		last=routed[-1]
	return routed

func extension_leg(query: NavigationPathQueryParameters3D, result: NavigationPathQueryResult3D, from: Vector3, to: Vector3) -> PackedVector3Array:
	query.start_position=from; query.target_position=to
	NavigationServer3D.query_path(query,result)
	var path:=result.path
	if path.is_empty() or path[0].distance_squared_to(from)>.4225 or path[-1].distance_squared_to(to)>.4225: return PackedVector3Array()
	return path

func corridor_hits(path: PackedVector3Array, frame: Node3D, bounds: AABB, departing: bool=false) -> bool:
	# Account for the standing player's 27 cm radius, not only the route's
	# line on the map. An already touching start may move away from a chair.
	var expanded:=bounds.grow(.27)
	var away:=departing and not path.is_empty() and expanded.has_point(frame.to_local(path[0]+Vector3.UP*.75))
	for i in range(1,path.size()):
		var a:=frame.to_local(path[i-1]+Vector3.UP*.75)
		var b:=frame.to_local(path[i]+Vector3.UP*.75)
		if away and expanded.has_point(a) and (b-a).dot(a-expanded.get_center())>=0:
			away=expanded.has_point(b)
			continue
		away=false
		if expanded.intersects_segment(a,b)!=null: return true
	return false

func navigation_route() -> Dictionary:
	var empty={"path":PackedVector3Array(),"status":"empty","title":"选择任务或点击地图标点"}
	if not c.active or not is_instance_valid(c.map) or not is_instance_valid(c.game.local_player): return empty
	if c.safe07.enabled(): return reception_route(c.game.local_player)
	if not c.Layout.active(c): return empty
	# Don't steer a handheld map across the void to the district navmesh.
	if c.five_day.enabled() and c.five_day.fuel.passage.inside(c.game.local_player.global_position):
		empty.title="三号位 · 黄出租"
		empty.key="five_fuel_bay"
		empty.goal=c.five_day.fuel.passage.bay
		return empty
	var selection=navigation_destination()
	var output=selection.duplicate(); output.path=PackedVector3Array(); output.status="empty"
	if not selection.has("goal"): return output
	if not selection.goal.is_finite() or not c.game.local_player.global_position.is_finite():
		output.erase("goal"); output.status="waiting"; return output
	var region=c.map.get_node_or_null("Navigation")
	if not region: output.status="waiting"; return output
	var nav=region.neighborhood_map
	if not nav.is_valid(): output.status="waiting"; return output
	var iteration=NavigationServer3D.map_get_iteration_id(nav)
	if iteration==0: output.status="waiting"; return output
	var start=c.game.local_player.global_position
	var goal: Vector3=selection.goal
	var route_to_station=not selection.pin and not selection.has("recover")
	var clear_exit=false
	if route_to_station and selection.key in ["five_garage_release","five_board_release"] and c.public.flags.get("home_door_open",false):
		var leaf=c.door_pivot("home_door")
		clear_exit=is_instance_valid(leaf) and absf(leaf.rotation.y-float(leaf.get_meta("closed_angle",0)))>deg_to_rad(75)
	var signature=[c.map.get_instance_id(),nav,iteration,map_route_mode,selection.key,selection.get("recover",""),goal,c.public.get("five_day",{}).get("event",""),clear_exit,extension_isolation_locked(str(selection.key))]
	# A bend or a doorway can advance the current leg within one player step.
	# Never reuse a route to a point the player has just passed.
	var stops=c.five_day.route_waypoints(selection.key,start) if c.five_day.enabled() and route_to_station else []
	if not stops.is_empty(): signature.append(stops)
	var opening=extension_opening(str(selection.key)) if route_to_station else null
	if is_instance_valid(opening): signature.append(opening.to_local(start).z<0)
	var now=Time.get_ticks_msec()
	if signature==map_route_signature and now-map_route_cached_at<750 and start.distance_to(map_route_cached_start)<.65: return map_route_cache
	map_route_signature=signature; map_route_cached_at=now; map_route_cached_start=start
	# Preserve task-owned door, lift and staged approaches. Pins use their real
	# landing directly and never pass through task-key height quantization.
	var onward=[]
	if c.five_day.enabled() and route_to_station:
		goal=c.five_day.navigation_goal(selection.key,start,goal)
		if not stops.is_empty():
			# A shut door or lift is an operation point, not a walkable link.
			# Once the front leaf is clear, show the real way around it and
			# out to the lock cover rather than stopping the map inside.
			# A forecourt bend isn't a locked door. Show the whole walk
			# around the grille and crate, not just the first two metres.
			if clear_exit or (str(selection.key).begins_with("five_fuel_") and c.public.five_day.event=="D2-03"):
				onward=stops.slice(1); onward.append(goal)
			goal=stops[0]
	if not goal.is_finite():
		output.status="waiting"; map_route_cache=output; return output
	output.goal=goal; output.final_goal=selection.goal
	output.staged=not selection.pin and goal.distance_to(selection.goal)>.65
	map_route_query.map=nav; map_route_query.path_search_max_polygons=32768
	map_route_query.start_position=start; map_route_query.target_position=goal
	var path=PackedVector3Array()
	if c.five_day.enabled():
		if route_to_station and selection.key in c.State.Civic.Archive.PLACES:
			path=c.State.Civic.Archive.lane(selection.key,start,goal,c.ORIGIN)
		if path.is_empty(): path=c.five_day.underground.well.navigation_path(map_route_query)
	else:
		NavigationServer3D.query_path(map_route_query,map_route_result); path=map_route_result.path
	if c.five_day.enabled() and route_to_station: path=extension_navigation_path(map_route_query,str(selection.key),path)
	# Match the world guide's strict arrival tolerance; never draw a direct
	# fallback from a partial path to a pin or through an unavailable door.
	if path.is_empty() or not path[-1].is_finite() or path[-1].distance_to(goal)>.65:
		output.status="unreachable"; map_route_cache=output; return output
	for next in onward:
		if not next.is_finite() or not path[-1].is_finite(): break
		map_route_query.start_position=path[-1]; map_route_query.target_position=next
		var part=c.five_day.underground.well.navigation_path(map_route_query)
		if part.is_empty() or part[0].distance_to(path[-1])>.65 or part[-1].distance_to(next)>.65: break
		path.append_array(part.slice(1) if part[0].is_equal_approx(path[-1]) else part)
		output.goal=next; output.staged=next.distance_to(selection.goal)>.65
	var distance=0.0
	for i in range(1,path.size()): distance+=path[i].distance_to(path[i-1])
	# A good endpoint alone cannot certify the intermediate legs. Both the
	# printed arrow spacing and the projected footsteps consume this route.
	if not is_finite(distance):
		output.status="unreachable"; map_route_cache=output; return output
	output.path=path; output.distance=distance; output.status="ready"
	if opening!=null:
		output.detour=opening_crossing(path,opening,start)
	map_route_cache=output
	return output

# The same personal stop and corridor graph as the phone plan. A street
# pin has no meaning on this sheet. Never extend the walk onto a counter.
func reception_route(p) -> Dictionary:
	var step=c.safe_guidance()
	var key=str(step.key)
	var empty={"status":"empty","path":PackedVector3Array(),"title":step.place,"key":key}
	if not is_instance_valid(c.targets.get(key)): return empty
	if c.public.get("safe07",{}).get("activities",{}).has(str(p.peer_id)): return empty
	var target: Vector3=c.targets[key].global_position
	var here: Vector3=p.global_position
	if key=="transfer_lift":
		var lift=c.safe07.transfer
		if lift.aboard(here-lift.global_position,c.public.safe07_dispatch.has("full_at")): return empty
	var next=c.map.to_global(navigation.waypoint(c,key,c.map.to_local(here),c.map.to_local(target)))
	var path=PackedVector3Array()
	var distance=0.
	if not navigation.route.is_empty() and not next.is_equal_approx(target):
		path.append(c.map.to_global(navigation.leg_start))
		var previous=here
		for stop in navigation.route:
			var point=c.map.to_global(stop)
			path.append(point)
			distance+=previous.distance_to(point)
			previous=point
	else:
		distance=here.distance_to(target)
	return {"status":"ready","key":key,"title":step.place,"path":path,"distance":distance,
		"next":next,"goal":path[-1] if not path.is_empty() else target,"final_goal":target,"pin":false}

func tick():
	phone.tick()
	var p=c.game.local_player
	if not is_instance_valid(p): return
	preload("res://scripts/campaign/pixel_status_bar.gd").update_stamina(stamina,p)
	stamina.visible=c.camera_install.key.is_empty() and not c.panel.visible and c.actions.talking.is_empty()
	quickbar.visible=stamina.visible and not p.hidden and not c.rides.riders.has(p.peer_id)
	if c.Layout.active(c) or c.safe07.enabled(): return # world_markers owns the walking dial
	var key=destination()
	if not c.targets.has(key) or c.panel.visible or not c.actions.talking.is_empty() or p.hidden:
		c.instrument.clear_leg()
		return
	var target=c.targets[key].global_position
	var goal=target
	if c.map_kind=="home": goal=c.ORIGIN+navigation.waypoint(c,key,p.position-c.ORIGIN,goal-c.ORIGIN)
	var place=str(c.targets[key].get_meta("title",key)).split("/")[0]
	var rise=target.y-p.position.y
	if absf(rise)>2.5: place=("上楼" if rise>0 else "下楼")+"  ·  "+place
	elif place in c.objective.text: place=""
	var focused=p.position.distance_to(target)<4.6 and c.presentation_aim()==key and not c.prompt.text.is_empty()
	c.instrument.lead(p,key,goal,p.position.distance_to(target),place,false,focused)
