extends RefCounted

const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const ITEMS=["battery","aid","lure","detector","tool","fuse"]
const CAPACITY=24
var game
var pending_shift_fuses=0
# Server only. Neither the identities nor parked inventories travel in game.state.
var shift_bags={}

func clear_shift():
	shift_bags.clear()
	pending_shift_fuses=0

func reset():
	clear_shift()
	game.state.containers={}
	for key in game.state.loot:
		game.state.containers[key]={"items":{game.state.loot[key]:1},"revision":0}

func valid(p,key: String) -> bool:
	return game.phase=="playing" and not p.captured and not p.downed and not p.hidden and p.death_until<=game.state.elapsed and game.state.containers.has(key) and game._near(p,key)

func open(p,key: String):
	if not valid(p,key) or not game.state.searched.has(key): return
	# A quick E on a searched box must not replace treatment, a cell
	# change or a pending scan with the shorter, cancellable bag pose.
	if p.inventory.busy(p) and p.inventory.action!="bag": return
	# Reopening the lid cancels a previously armed pickup, never the stock.
	if p.has_meta("physical_container"): p.remove_meta("physical_container")
	p.storage_key=key; p.storage_serial+=1
	p.task_hold=false; p.hold_progress=0; p.monitor=false; p.badge=false
	p.inventory.bag_open=true; p.inventory.begin(p,"bag")

func close(p):
	p.storage_key=""; p.inventory.bag_open=false

func tick():
	if pending_shift_fuses>0 and give_shift_fuses(pending_shift_fuses):
		game.state.team_fuses+=pending_shift_fuses
		pending_shift_fuses=0
	for p in game.players.values():
		if p.storage_key!="" and not valid(p,p.storage_key): close(p)
		if p.has_meta("physical_container") and not valid(p,str(p.get_meta("physical_container")).get_slice(":",1)): p.remove_meta("physical_container")

# Unopened dedicated fuse tubes have exactly one possible withdrawal. The
# held search itself selects that piece; subsequent visits use normal storage.
func sealed_fuse(key: String) -> bool:
	var s=game.state
	if not s.get("campaign_mode",false) or key not in ["supply_6","supply_9"] or s.searched.has(key): return false
	var items=s.get("containers",{}).get(key,{}).get("items",{})
	return items.size()==1 and items.get("fuse",0)==1

static func limit(item: String) -> int:
	return 2 if item=="fuse" else 1 if item=="detector" else 3

# One calculation for the choices, the armed prompt and the actual hand-off.
# A second player can still change either end before the final press.
static func room(p,items: Dictionary,item: String,take: bool) -> int:
	var held=p.inventory.amount(item,p)
	if take:
		return mini(int(items.get(item,0)),maxi(0,limit(item)-held))
	var total=0
	for v in items.values(): total+=int(v)
	return mini(held,maxi(0,CAPACITY-total))

static func intent(p,key: String) -> Dictionary:
	var choice=str(p.get_meta("physical_container",""))
	if choice.is_empty() or choice.get_slice(":",1)!=key: return {}
	var item=choice.get_slice(":",2)
	var put=choice.begins_with("put:")
	var equip=put and p.inventory.equipped!=item and p.inventory.amount(item,p)>0
	var verb="拿出" if equip else "放入" if put else "取出"
	var name=preload("res://scripts/inventory.gd").NAMES[item]
	var stock=p.game.state.containers.get(key,{}).get("items",{})
	var amount=mini(room(p,stock,item,not put),int(choice.get_slice(":",3)))
	var label=verb+name+(" ×%d"%amount if not equip and amount>1 else "")
	return {"item":item,"equip":equip,"take":not put,"amount":amount,"title":label}

# The tray selection is not the player's hand. A deposit must name the
# same item on both peers, even if a delayed input arrives after a swap.
func held_item(p,key: String) -> String:
	var item=p.inventory.equipped
	if item not in ITEMS or not game.state.searched.has(key) or not game.state.containers.has(key): return ""
	if p.inventory.bag_open or p.inventory.busy(p) or p.badge or p.monitor: return ""
	return item if room(p,game.state.containers[key].items,item,false)>0 else ""

static func quick_deposit(p,key: String) -> bool:
	var pick=intent(p,key)
	return pick.is_empty() or pick.take or pick.item!=p.inventory.equipped or pick.amount>1

func action(p,request: String,value: String) -> bool:
	if request=="container_cancel":
		if p.has_meta("physical_container") and p.get_meta("physical_container")==value: p.remove_meta("physical_container")
		return true
	if request=="container_put_held":
		var key=value.get_slice(":",0)
		var item=value.get_slice(":",1)
		if value.get_slice_count(":")==2 and item in ITEMS and valid(p,key) and held_item(p,key)==item and quick_deposit(p,key):
			transfer(p,key,item,1,"put")
		return true
	if request not in ["container_open","container_close","container_transfer","container_collect"]: return false
	if request=="container_close": close(p); return true
	if request=="container_open": open(p,value); return true
	if request=="container_collect":
		if not p.has_meta("physical_container"): open(p,value); return true
		var selected=str(p.get_meta("physical_container"))
		if selected.get_slice(":",1)!=value: p.remove_meta("physical_container"); open(p,value); return true
		value=selected
	var args=value.split(":")
	if args.size()!=4 or not args[3].is_valid_int(): return true
	var direction=args[0]; var key=args[1]; var item=args[2]; var quantity=int(args[3])
	if direction not in ["take","put"] or item not in ITEMS or quantity<1 or quantity>CAPACITY: return true
	if not valid(p,key) or not game.state.searched.has(key): return true
	if request=="container_transfer":
		if key!=p.storage_key or not p.inventory.bag_open: return true
		if room(p,game.state.containers[key].items,item,direction=="take")<=0:
			game.notify_player(p.peer_id,"物品已被取走，或目标容量已满。",2); return true
		p.set_meta("physical_container",value); close(p)
		# The bag has already closed. Don't eat the player's next E during its opening animation.
		if p.inventory.action=="bag": p.inventory.action_until=float(game.state.elapsed)
		return true
	transfer(p,key,item,quantity,direction)
	return true

func independent_shift() -> bool:
	if not game.authority or game.phase!="playing": return false
	if is_instance_valid(game.campaign) and game.campaign.enabled: return false
	var s=game.state
	return not s.get("residential_entry",false) and not s.get("facility_entry",false) and not s.get("campaign_mode",false)

# A shift has no campaign save. Keep the actual remainder against the same
# admitted identity, not an employee name, role, or recyclable peer number.
func park_shift(p):
	if p.peer_id==1 or not independent_shift(): return
	return_shift_fuses(p)
	# A sealed original cannot be found again. Keep the physical tapes
	# in circulation without awarding evidence or replaying the broadcast.
	var host=game.players.get(1)
	if is_instance_valid(host) and not p.inventory.tape_ids.is_empty():
		host.inventory.tape_ids.append_array(p.inventory.tape_ids)
		p.inventory.tape_ids.clear()
		if p.inventory.equipped=="tapes": p.inventory.equipped="none"
		game.notify_player(1,"离线同伴的录音原带已转到你的背包。",4.)
	var token=str(game.connection_tokens.get(p.peer_id,""))
	if token.is_empty(): return
	var bag={"inventory":p.inventory.snapshot(),"battery":p.battery}
	Passage.remember_water(game.state,p.peer_id,bag)
	shift_bags[token.sha256_text()]=bag

func resume_shift(p):
	if shift_bags.is_empty() or p.peer_id==1 or not independent_shift(): return
	var token=str(game.connection_tokens.get(p.peer_id,""))
	if token.is_empty(): return
	var owner=token.sha256_text()
	if not shift_bags.has(owner): return
	var saved=shift_bags[owner]
	shift_bags.erase(owner)
	p.inventory.restore(saved.inventory,game.state.elapsed)
	if not p.inventory.available(p.inventory.equipped,p): p.inventory.equipped="none"
	p.battery=saved.battery
	Passage.restore_water(game.state,p.peer_id,saved)

func give_shift_fuses(quantity: int) -> bool:
	var host=game.players.get(1)
	if not preload("res://scripts/campaign/physical_items.gd").live(host) or host.death_until>game.state.elapsed: return false
	var held=host.inventory.amount("fuse",host)
	if held+quantity>limit("fuse"): return false
	host.inventory.counts.fuse=held+quantity
	game.notify_player(1,"离线同伴的保险丝已转到你的背包。",4.)
	return true

# Return quest stock before parking the remaining personal gear. Campaign
# checkpoints handle their own offline stock. Never move a fitted or dropped
# tube, or invalidate a teammate already browsing a rack.
func return_shift_fuses(p):
	var s=game.state
	var due=mini(int(s.get("team_fuses",0)),p.inventory.amount("fuse",p))
	if due<=0 or s.get("campaign_mode",false) or s.fuses_installed or s.power_done: return
	for key in ["supply_6","supply_9"]+s.containers.keys():
		var drawer=s.containers.get(key,{})
		if drawer.is_empty() or drawer.items.get("fuse",0)>0 or room(p,drawer.items,"fuse",false)<=0: continue
		drawer.items.fuse=1; drawer.revision+=1
		p.inventory.counts.fuse-=1; s.team_fuses-=1
		due-=1
		if due==0: break
	# In a shift with every drawer full the host can receive the same
	# pieces directly. They are still carried, so the team count stays put.
	if due>0 and p.peer_id!=1 and give_shift_fuses(due):
		p.inventory.counts.fuse-=due
		due=0
	# The host may be down or hiding. Use the same supported, visible
	# ground placement as a G drop, on the shared B1 arrival floor.
	if due>0:
		var rows=s.get("ground",{})
		var spawn=game.world.layout.SPAWN
		for i in range(due):
			if rows.size()>=game.ground.LIMIT: break
			var at=game.ground.landing_at(p,rows,"fuse",spawn+Vector3.UP*.65,0.,spawn+Vector3.UP*1.64)
			if at.is_empty(): break
			var row={"at":at,"region":"facility","item":"fuse","yaw":0.}
			if not game.ground.remove(p,row): break
			s.ground_serial=int(s.get("ground_serial",0))+1
			rows[str(s.ground_serial)]=row
			s.ground=rows
			due-=1
	# If all safe spots are obstructed, hold only the unplaced pieces
	# until the host can receive them. They aren't carried in the meantime.
	if due>0:
		p.inventory.counts.fuse-=due; s.team_fuses-=due
		pending_shift_fuses+=due
	if p.inventory.counts.fuse==0 and p.inventory.equipped=="fuse": p.inventory.equipped="none"

func transfer_fuses(p,delta: int):
	var s=game.state
	s.team_fuses+=delta
	var ready=s.team_fuses+int(s.get("fuses_inserted",0))
	if delta>0 and ready-delta<2:
		game.task_complete("取回保险丝  %d / 2"%mini(ready,2),p.peer_id)

func transfer(p,key: String,item: String,quantity: int,direction: String) -> bool:
	if not preload("res://scripts/campaign/physical_items.gd").aimed(p,game.world.targets.get(key,{}).get("area")) or p.inventory.busy(p) or p.inventory.bag_open: return false
	if direction=="put" and p.inventory.equipped!=item:
		if p.inventory.amount(item,p)==0: p.remove_meta("physical_container")
		game.notify_player(p.peer_id,"手里没有这件物品。",2)
		return false
	var container=game.state.containers[key]; var items=container.items
	var held=p.inventory.amount(item,p)
	var stored=int(items.get(item,0))
	var amount=mini(quantity,room(p,items,item,direction=="take"))
	if amount<=0:
		game.notify_player(p.peer_id,"物品已被取走，或目标容量已满。",2); return false
	if p.has_meta("physical_container"): p.remove_meta("physical_container")
	# Apply both ends synchronously on the server: concurrent requests cannot
	# duplicate stacks, quest fuses, detector ownership or role-tool charges.
	var delta=amount if direction=="take" else -amount
	items[item]=stored-delta
	p.inventory.counts[item]=held+delta
	if held+delta==0 and p.inventory.equipped==item: p.inventory.equipped="none"
	if item=="fuse": transfer_fuses(p,delta)
	container.revision+=1
	game.campaign.introduce_items(p.peer_id,[{"key":item,"count":amount,"flow":"pull" if delta>0 else "put"}])
	game.broadcast_sound("pickup",game.world.targets[key].position)
	p.inventory.begin(p,"interact")
	game.log_event("物资转移",p.name_tag+" / "+key+" / "+item+" / "+str(delta))
	return true
