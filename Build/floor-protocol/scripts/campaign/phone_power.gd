extends Node
const FieldInput=preload("res://scripts/field_mouse.gd")
## Host owns each reconnect identity's phone. Client requests contain intent only.
const RATES={"standby":.006,"screen":.04,"camera":.10,"thermal":.18,"monitor":.12,"scan":.13}
const CELLULAR_RATE=.035
const PICKUP_RANGE=2.4
# Mains only: 8 seconds buys 10% for a quick departure. During an
# outage the current-limited backup still takes eight game hours.
const MAINS_RATE=1.25
const BANK_RATE=2.
const INITIAL_LEVEL=64.0
const WIRELESS_GAME_HOURS_TO_FULL=8.0
const WIRELESS_SECONDS_TO_FULL=preload("res://scripts/campaign/nutrition_rules.gd").DAY_SECONDS*WIRELESS_GAME_HOURS_TO_FULL/24.0
const WIRELESS_RATE=100.0/WIRELESS_SECONDS_TO_FULL
# A player can deliberately divert the house battery through the
# emergency regulator. Normal pads, mains and portable banks don't
# consume this premium. Never spend the last 10% of the shared supply.
const RAPID_LIMIT=85.
const RAPID_RATE=6.
const RAPID_PRICE=1.25
const RESERVE_FLOOR=120.
const DEFAULT_SETTINGS={"low_power":false,"airplane":false,"cellular":true,"wifi":true,"brightness":.75,"quiet":false}
var c
var peers={}
var modes={}
var mode=""
var net_clock=0.0
var save_clock=0.0
var world
var world_map
func state(id: int=0) -> Dictionary:
 if id==0: id=c.game.multiplayer.get_unique_id()
 return peers.get(id,{"level":100.0,"bank_uses":0,"source":""})
func docked(id: int=0) -> bool:
 return str(state(id).get("source","")).begins_with("charger_")
func dropped(id: int=0) -> bool:
 return state(id).get("on_ground")==("facility" if not c.active else c.map_kind)
func carried(id: int=0) -> bool: return not docked(id) and not dropped(id)
func custody_hint(id: int) -> String:
 if dropped(id): return "手机已放下。对准它按 E 捡起。"
 if docked(id): return "手机在充电座上，请先拿起。"
 return ""
func can_operate(id: int) -> bool:
 var p=c.game.players.get(id)
 # Vehicle seats share the traversal flag with ladders. Only a real seat
 # permits handheld use; this grants no access to nearby world objects.
 return carried(id) and is_instance_valid(p) and not p.downed and not p.hidden and (not p.traversing or c.rides.riders.has(id))
func can_touch_pad(id: int,key: String) -> bool:
 if not c.active or c.map_kind!="home" or not key.begins_with("charger_"): return false
 var p=c.game.players.get(id)
 if not is_instance_valid(p) or p.downed or p.hidden or p.captured or p.traversing or p.lift_riding: return false
 var target=c.targets.get(key)
 return is_instance_valid(target) and c.Reach.accessible(p,target,PICKUP_RANGE)
func can_pickup(id: int=0) -> bool:
 if id==0: id=c.game.multiplayer.get_unique_id()
 return docked(id) and can_touch_pad(id,str(state(id).source))
func away_from_dock() -> bool:
 return docked() and not can_pickup()
func level() -> float: return float(state().get("level",100))
func ensure(id: int) -> Dictionary:
 var token=str(c.member_tokens.get(id,""))
 if token.is_empty(): return {}
 if not c.model.data.has("phone_profiles"): c.model.data.phone_profiles={}
 if not c.model.data.phone_profiles.has(token): c.model.data.phone_profiles[token]={"level":INITIAL_LEVEL,"bank_uses":0,"source":""}
 var s=c.model.data.phone_profiles[token]
 if not s.has("cellular_seconds"): s.cellular_seconds=0.0
 if not s.get("settings") is Dictionary: s.settings=DEFAULT_SETTINGS.duplicate()
 for key in DEFAULT_SETTINGS:
  if not s.settings.has(key): s.settings[key]=DEFAULT_SETTINGS[key]
 s.level=clampf(float(s.get("level",100)),0,100); s.bank_uses=clampi(int(s.get("bank_uses",0)),0,2)
 # A checkpoint replaces the profile but can reuse the same peer number.
 # Preserve its physical placement, never a live regulator or screen mode.
 if not is_same(peers.get(id),s):
  reset_regulator(s)
  modes.erase(id)
  if not peers.has(id) and str(s.get("source","")).begins_with("charger_"): s.source=""
 peers[id]=s
 return s
func preference(key: String,id: int=0):
 return state(id).get("settings",{}).get(key,DEFAULT_SETTINGS.get(key))
func service_available() -> bool:
 return c.active and c.public.get("stage","")=="home" and int(c.public.get("day",1))<=5
func cellular_online(id: int=0) -> bool:
 return float(state(id).get("cellular_seconds",0))>0 and level_for(id)>0 and service_available() and preference("cellular",id) and not preference("airplane",id) and not preference("low_power",id)
func voice_online(id: int=0) -> bool:
 return level_for(id)>0 and service_available() and not preference("airplane",id)
func cellular_remaining(id: int=0) -> float: return maxf(0,float(state(id).get("cellular_seconds",0)))
func cellular_in_use(id: int=0) -> bool: return cellular_online(id) and not wifi_online(id)
# Leaving the phone on home Wi-Fi must not start spending cellular
# minutes because the owner crossed the street (or vice versa).
func radio_position(id: int) -> Vector3:
 var p=c.game.players[id]
 if docked(id):
  var pad=c.targets.get(str(state(id).source))
  return pad.global_position if is_instance_valid(pad) else Vector3.INF
 if dropped(id):
  var ground=c.game.ground
  for row in ground.ledger(c.game.authority).get("ground",{}).values():
   if row.item=="phone" and row.region==c.map_kind and ground.owns(p,row): return ground.position(row)
  return Vector3.INF
 return p.global_position
func wifi_connected(id: int=0) -> bool:
 if id==0: id=c.game.multiplayer.get_unique_id()
 if not wireless_enabled(id) or not router_powered() or not c.Layout.active(c) or not c.game.players.has(id): return false
 var at=radio_position(id)
 if not at.is_finite(): return false
 # The attached garage has an indoor access point. A broken lens does
 # not disable Wi-Fi, nor does a backup battery restore the ISP.
 return c.Layout.contains_home(c,at) or (c.five_day.enabled() and c.five_day.preparation.boarding.garage_bounds.has_point(at))
func wireless_enabled(id: int=0) -> bool:
 return c.active and c.map_kind=="home" and level_for(id)>0 and preference("wifi",id) and not preference("airplane",id)
func device_link(at: Vector3,radius: float,id: int=0) -> bool:
 if id==0: id=c.game.multiplayer.get_unique_id()
 return carried(id) and wireless_enabled(id) and c.game.players.has(id) and c.game.players[id].global_position.distance_to(at)<=radius
func router_powered() -> bool:
 var backup=c.public.get("five_day",{}).get("world",{}).get("preparation",{})
 return mains(c.public) or (backup.get("backup_connected",false) and float(backup.get("backup_seconds",0))>0 and not backup.get("care_camera_paused",false))
func household_link(id: int=0) -> bool:
 return wifi_connected(id) and wifi_repaired()
func wifi_repaired() -> bool:
 var story=c.public.get("five_day",{})
 # Campaigns without the five-day repair task retain their original service.
 return story.is_empty() or bool(story.get("branches",{}).get("network_repaired",false))
func wifi_online(id: int=0) -> bool:
 return wifi_connected(id) and mains(c.public) and service_available() and wifi_repaired()
func wifi_status(id: int=0) -> String:
 if preference("airplane",id): return "飞行模式已开启"
 if not preference("wifi",id): return "Wi-Fi 已关闭"
 if level_for(id)<=0: return "手机电量耗尽"
 if wifi_connected(id): return "已连接 · 互联网可用" if wifi_online(id) else "已连接 · 仅家庭设备" if household_link(id) else "已连接 · 无互联网连接"
 if not router_powered(): return "House 路由器未供电"
 return "不在 House 信号范围内"
func online(id: int=0) -> bool: return cellular_online(id) or wifi_online(id)
func level_for(id: int=0) -> float: return float(state(id).get("level",100))
func shown_percent(id: int=0) -> int:
 # Never display a dead or fully charged handset while the controls
 # still let the player make calls or spend a charge.
 var battery=level_for(id)
 if battery<=0.: return 0
 return 100 if battery>=99.9 else clampi(roundi(battery),1,99)

func remaining_uses(p) -> int:
 var s=state(p.peer_id)
 var count=int(s.get("bank_uses",0))
 var fresh=maxi(0,p.inventory.amount("powerbank",p)-(1 if count>0 or s.get("source","")=="bank" else 0))
 return fresh*2+count

func holding_bank(p) -> bool:
 return p.inventory.equipped=="powerbank" and p.inventory.amount("powerbank",p)>0 and not (p.hidden or p.downed or p.captured or p.traversing or p.carrying_cargo())

func ready_bank(p) -> bool:
 if not carried(p.peer_id) or not holding_bank(p) or not str(state(p.peer_id).get("source","")).is_empty() or level_for(p.peer_id)>=99.9 or remaining_uses(p)<=0: return false
 # Selecting a pocket or the packing latch gives the next E to the
 # reserve, even if the player still has a charged bank in hand.
 if c.active and (c.has_meta("physical_pickup") or c.five_day.preparation.reserve.packing.active()): return false
 # The dial and the early E handler must both yield to a handoff.
 # Otherwise the sender spends a charge simply by aiming at a teammate.
 return not c.active or c.game.players.size()<2 or preload("res://scripts/campaign/physical_items.gd").give_target(c,p)==0

func drain_rate(id: int) -> float:
 var rate=float(RATES.get(modes.get(id,"standby"),.006))
 if cellular_in_use(id): rate+=CELLULAR_RATE
 if modes.get(id,"standby")!="standby": rate*=lerpf(.55,1.15,float(preference("brightness",id)))
 return rate*(.55 if preference("low_power",id) else 1.0)
static func mains(view: Dictionary) -> bool:
 var day=int(view.get("day",1))
 var event=str(view.get("five_day",{}).get("event",""))
 var supplied=day<4 or (day==4 and event in ["D4-01","D4-02"] and float(view.get("power",0))>0)
 return view.get("stage","")=="home" and supplied and not preload("res://scripts/campaign/household_tasks.gd").evening(view) and not view.get("home_tasks",{}).get("isolated",false)
static func chargers_powered(view: Dictionary) -> bool:
 var backup=view.get("five_day",{}).get("world",{}).get("preparation",{})
 return mains(view) or (view.get("stage","")=="home" and backup.get("backup_connected",false) and float(backup.get("backup_seconds",0))>0)

static func outage_hint(view: Dictionary) -> String:
 var story=view.get("five_day",{})
 if story.get("world",{}).get("preparation",{}).get("backup_connected",false):
  return "备用电源耗尽 · 带电池去厨房物资台按左键补电"
 if story.get("event","")=="D4-02": return "底座断电 · 去厨房接上备用电源"
 return "底座断电 · 需备用电源"

# Resolve the local prerequisite without moving a teammate's phone,
# overriding non-phone objectives, or changing the tracked story task.
func needed_dock() -> String:
 if not docked() or not c.five_day.enabled(): return ""
 if preload("res://scripts/campaign/camera_watch_shift.gd").night_fault(c.public) in ["alarm","backup","unplugged"]: return ""
 var key=str(state().source)
 if not is_instance_valid(c.targets.get(key)): return ""
 var workflow=preload("res://scripts/campaign/five_day_workflow.gd")
 var task=c.task_focus.current(c) if c.public.five_day.event in workflow.WORK_EVENTS else c.State.FiveDay.primary(c.State.FiveDay.tasks(c.public))
 if task.is_empty(): return ""
 if c.five_day.phone.robot_remote(c,task): return key
 return key if c.State.FiveDay.guide_station(c.public.five_day,task) in c.five_day.phone.STATIONS else ""

func dock_location() -> String:
 var pad=c.targets.get(str(state().get("source","")))
 if not is_instance_valid(pad): return "充电座"
 return str(pad.get_meta("title","充电座")).get_slice(" · ",0)

static func rapid_limit(view: Dictionary,phone: Dictionary) -> float:
 var charge=float(phone.level)
 if not str(phone.get("source","")).begins_with("charger_"): return charge
 return boost_ceiling(view,charge)

static func boost_ceiling(view: Dictionary,charge: float) -> float:
 if charge>=RAPID_LIMIT or mains(view) or not chargers_powered(view): return charge
 var cells=view.five_day.world.preparation
 var budget=maxf(0.,float(cells.backup_seconds)-RESERVE_FLOOR)
 return minf(RAPID_LIMIT,charge+budget/RAPID_PRICE)

# Use the same decision on the local snapshot and on the host at key-down.
# Loss of supply never prevents taking a phone off its own pad.
func dock_refusal(view: Dictionary,id: int,key: String) -> String:
 if not can_touch_pad(id,key): return "请靠近充电座。"
 if dropped(id): return "先捡起手机。"
 var source=str(state(id).get("source",""))
 if source==key: return ""
 if docked(id): return "手机在另一处充电座上。"
 if not source.is_empty(): return "手机已连接充电宝。"
 if not chargers_powered(view): return "充电座停电了。"
 if peers.values().any(func(other): return other.get("source","")==key): return "队友正在使用充电座。"
 if level_for(id)>=99.9: return "手机电量已满。"
 return ""

func dock_hint(key: String) -> String:
 if state().get("source","")==key:
  var pickup="[ E ] 拿回手机"
  if not can_pickup(): return pickup
  if state().get("rapid",false): return pickup+"  [ 左键 ] 停止快充"
  if rapid_limit(c.public,state())>=level()+1.: return pickup+"  [ 左键 ] 应急快充"
  return pickup
 return "[ E ] 放上手机充电"

func request(action: String,value: String=""):
 if c.game.authority: perform(c.game.multiplayer.get_unique_id(),action,value)
 elif c.enabled: _request.rpc_id(1,action,value)
@rpc("any_peer","call_remote","reliable")
func _request(action: String,value: String): perform(multiplayer.get_remote_sender_id(),action,value)
func perform(id: int,action: String,value: String):
 if not c.enabled or not c.game.authority or not c.game.players.has(id) or c.game.phase!="playing": return
 var s=ensure(id)
 if s.is_empty(): return
 if action=="mode":
  if RATES.has(value) and (carried(id) or value=="standby"): modes[id]=value
  return
 if dropped(id) and action!="dock": return
 if action=="setting":
  if docked(id): return
  var key=value.get_slice(":",0); var raw=value.get_slice(":",1)
  if value.count(":")!=1 or not DEFAULT_SETTINGS.has(key): return
  if key=="brightness":
   if not raw.is_valid_float() or not is_finite(float(raw)): return
   s.settings[key]=clampf(float(raw),.15,1.0)
  else:
   if raw not in ["0","1"]: return
   s.settings[key]=raw=="1"
  # Keep slider updates cheap; the normal save tick commits within one second.
  save_clock=29.0; publish()
  return
 if c.paused or c.failure or c.game.players[id].downed: return
 if action in ["rapid_on","rapid_off"]:
  if str(s.get("source",""))!=value or not can_pickup(id): return
  if action=="rapid_on":
   if s.get("rapid",false) or rapid_limit(c.model.data,s)<float(s.level)+1.: return
   s["rapid"]=true
  elif not s.erase("rapid"): return
  publish()
  return
 var message=""
 if action=="pickup":
  if not docked(id): return
  if not can_pickup(id): c.send_message(id,"手机在充电座上，请靠近后再拿起。"); return
  s.source=""; message="已拿起手机。"
 elif action=="bank":
  var actor=c.game.players[id]
  if actor.hidden or actor.captured or actor.traversing or actor.carrying_cargo(): return
  if actor.inventory.equipped!="powerbank": c.send_message(id,"先从背包拿出充电宝，再按 E 连接手机。"); return
  if not str(s.get("source","")).is_empty(): message="手机正在充电。"
  elif s.level>=99.9: message="手机电量已满，不会消耗充电次数。"
  else:
   if s.bank_uses<=0 and spend_bank(id):
    s.bank_uses=2
   if s.bank_uses<=0: message="没有可用充电宝，请提前网购并签收。"
   else:
    s.bank_uses-=1; s.source="bank"; message=""
 elif action=="dock":
  if not value.begins_with("charger_") or not c.targets.has(value): return
  var refusal=dock_refusal(c.model.data,id,value)
  if not refusal.is_empty():
   c.send_message(id,refusal,"unavailable")
   return
  if s.get("source","")==value: s.source=""; message="已拿起手机。"
  else:
   s.source=value; modes[id]="standby"; c.social.perform(id,"pose","")
   message="离开时记得拿手机，它会留在充电座上。"
 else: return
 if not docked(id): s.erase("rapid")
 c.model.data.revision=int(c.model.data.get("revision",0))+1; c.public=c.model.public_view(); c.model.save_game(); c.sync_state(); publish()
 if not message.is_empty(): c.send_message(id,message)
func spend_bank(id: int) -> bool:
 var physical=preload("res://scripts/campaign/physical_items.gd")
 var items=physical.bag(c.model.data,str(c.member_tokens.get(id,"")))
 if int(items.get("powerbank",0))<=0 or int(c.model.data.supplies.get("powerbank",0))<=0: return false
 items.powerbank-=1; c.model.data.supplies.powerbank-=1; return true
func advance(id: int,delta: float):
 var s=ensure(id)
 if s.is_empty(): return
 if cellular_in_use(id): s.cellular_seconds=maxf(0,float(s.get("cellular_seconds",0))-delta)
 var source=str(s.get("source",""))
 if source.begins_with("charger_"):
  # Placement is independent of range, power and charge completion.
  if c.map_kind=="home":
   if chargers_powered(c.model.data) and c.targets.has(source):
    var rate=MAINS_RATE if mains(c.model.data) else WIRELESS_RATE
    if s.get("rapid",false): divert_power(id,s,delta)
    else: s.level=minf(100,s.level+delta*rate)
   else:
    reset_regulator(s)
    s.level=maxf(0,s.level-delta*drain_rate(id))
   return
  s.source=""; source=""; reset_regulator(s)
 if source=="bank":
  s.level=minf(100,s.level+delta*BANK_RATE)
  if s.level>=100: finish_bank(id,s)
 else: s.level=maxf(0,s.level-delta*drain_rate(id))

func finish_bank(id: int,s: Dictionary):
 s.source=""; net_clock=1.
 # The second fill consumes the connected unit. Do not leave an empty
 # grip suppressing E/T hints, or put it back in hand on reconnect.
 if s.bank_uses>0 or facility_spares(id)>0: return
 var hand=c.game.players[id].inventory
 if hand.equipped=="powerbank": hand.equipped="none"
 if not c.active: return
 var saved=c.model.data.get("members",{}).get(c.member_tokens[id],{}).get("personal_inventory",{})
 if saved.get("equipped","")=="powerbank": saved.equipped="none"

func reset_regulator(s: Dictionary):
 # Send the cut-off frame even though the high-frequency pulse has ended.
 if s.erase("rapid"): net_clock=1.

func divert_power(id: int,s: Dictionary,delta: float):
 # The live reserve, not a replicated view, owns both sides of each
 # transfer. A second player in this tick only sees the unspent energy.
 var cap=rapid_limit(c.model.data,s)
 if cap<=s.level or not can_pickup(id):
  reset_regulator(s)
  return
 var cells=c.model.data.five_day.world.preparation
 var delivered=minf(cap-float(s.level),RAPID_RATE*delta)
 cells.backup_seconds-=delivered*RAPID_PRICE
 s.level+=delivered
 if s.level>=cap-.00001: reset_regulator(s)

# After handoff the residential snapshot stops streaming. Project the
# owner's unopened packs alongside the live charge, never the team's sum.
func facility_spares(id: int) -> int:
 if not c.game.authority and state(id).has("spares"): return int(state(id).spares)
 var data=c.model.data if c.game.authority else c.public
 var stock=data.get("physical_items",{})
 var token=c.member_tokens.get(id,stock.get("members",{}).get(str(id),""))
 return int(stock.get("bags",{}).get(token,{}).get("powerbank",0))
func publish():
 if c.game.practice: return
 var view=peers
 if not c.active and not c.ready_peers.is_empty():
  view=peers.duplicate(true)
  for id in view: view[id]["spares"]=facility_spares(id)
 for id in c.ready_peers:
  if int(id)!=multiplayer.get_unique_id() and c.game.players.has(id): _view.rpc_id(int(id),view)
@rpc("authority","call_remote","reliable")
func _view(data: Dictionary): peers=data
func reset():
 peers={}; modes={}; mode=""; net_clock=0; save_clock=0
 if is_instance_valid(world): world.queue_free()
 world=null; world_map=null
func _process(delta: float):
 if not c.enabled or c.game.phase!="playing" or c.game.campaign_loading.busy or c.game.solo_clock_held(): return
 if not is_instance_valid(world) or world_map!=c.map:
  if is_instance_valid(world): world.queue_free()
  world_map=c.map; world=preload("res://scripts/campaign/phone_chargers.gd").new(); world.power=self; c.add_child(world)
  if is_instance_valid(c.map) and c.map_kind=="home": world.build()
 var phone=c.handbook.phone
 var screen_open=c.modal_key=="handbook" and c.panel.visible and phone.needs_phone(c.handbook.page)
 # Standalone recordings replace the handbook, but still use its screen.
 # The same door footage can also play on the independent desktop.
 var recording=c.panel.visible and (c.modal_key=="five_intrusion_replay" or (c.modal_key=="five_group_replay" and c.five_day.group_visit.replay_station=="phone"))
 # A guest can raise a digital page between G and the drop receipt.
 # Independent kit pages (including an owned paper map) stay open.
 if not carried() and (phone.camera_app.live or phone.juxin.world_show or screen_open or recording):
  phone.juxin.world_show=false; phone.juxin.showing_code=false; c.close_panel()
  screen_open=false; recording=false
 var watching=screen_open and (c.handbook.page in ["monitor","gate_monitor","spiderbot"] or c.handbook.page=="drone" and is_instance_valid(c.aircraft.screen.hud) and c.aircraft.screen.hud.live)
 var next="scan" if phone.camera_app.live and phone.camera_app.scanning else "thermal" if phone.camera_app.live and phone.camera_app.thermal else "camera" if phone.camera_app.live else "monitor" if watching else "screen" if (screen_open or recording) else "standby"
 if c.active and c.map_kind=="home" and c.public.get("five_day",{}).get("event","")=="D5-01" and c.five_day.tv.cinema.mobile: next="monitor"
 if next!=mode: mode=next; request("mode",mode)
 if c.game.authority:
  for id in peers.keys():
   if not c.game.players.has(id): peers[id].source="" if str(peers[id].get("source","")).begins_with("charger_") else peers[id].get("source",""); peers.erase(id); modes.erase(id)
  for id in c.game.players:
   if not c.paused and not c.failure: advance(id,minf(delta,.25))
   else: ensure(id)
  net_clock+=delta; save_clock+=delta
  if net_clock>=1. or (net_clock>=.14 and peers.values().any(func(s): return s.get("rapid",false))):
   net_clock=0; publish()
  if save_clock>=30: save_clock=0; c.model.save_game()
 if level()<=0 and (phone.camera_app.live or recording or (screen_open and not phone.can_open_unpowered(c.handbook.page))):
  phone.open("home",false)

func input(event: InputEvent) -> bool:
 if not c.enabled or c.game.ui_block or c.paused or c.failure or not c.game.pointer.gameplay() or not c.actions.talking.is_empty() or c.life_view.sleeping: return false
 var key=FieldInput.pressed(event)
 if key not in [KEY_E,MOUSE_BUTTON_LEFT] or c.game.pointer.blocked(): return false
 var p=c.game.local_player
 if not is_instance_valid(p) or p.hidden or p.downed or p.captured: return false
 if key==MOUSE_BUTTON_LEFT and docked() and can_pickup() and c.aim()==state().source:
  var stop=state().get("rapid",false)
  if stop or rapid_limit(c.public,state())>=level()+1.:
   request("rapid_off" if stop else "rapid_on",str(state().source))
   return true
 if key!=KEY_E or not ready_bank(p): return false
 if not c.game.ground.target(p).is_empty(): return false
 if not c.active and p.aim_target().begins_with("supply_"): return false
 request("bank"); return true
