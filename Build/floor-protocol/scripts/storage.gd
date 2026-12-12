extends RefCounted

const ITEMS=["battery","aid","lure","detector","tool","fuse"]
const CAPACITY=24
var game

func reset():
	game.state.containers={}
	for key in game.state.loot:
		game.state.containers[key]={"items":{game.state.loot[key]:1},"revision":0}

func valid(p,key: String) -> bool:
	return game.phase=="playing" and not p.captured and not p.hidden and p.death_until<=game.state.elapsed and game.state.containers.has(key) and game._near(p,key,4.6)

func open(p,key: String):
	if not valid(p,key) or not game.state.searched.has(key): return
	p.storage_key=key; p.storage_serial+=1
	p.task_hold=false; p.hold_progress=0; p.monitor=false; p.badge=false
	p.inventory.bag_open=true; p.inventory.begin(p,"bag")

func close(p):
	p.storage_key=""; p.inventory.bag_open=false

func tick():
	for p in game.players.values():
		if p.storage_key!="" and not valid(p,p.storage_key): close(p)

func action(p,request: String,value: String) -> bool:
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
		var item_name=preload("res://scripts/inventory.gd").NAMES[item]
		if direction=="take" and int(game.state.containers[key].items.get(item,0))<=0:
			game.notify_player(p.peer_id,"箱内没有"+item_name+"。",2); return true
		if direction=="put" and p.inventory.amount(item,p)<1:
			game.notify_player(p.peer_id,"身上没有"+item_name+"。",2); return true
		p.set_meta("physical_container",value); close(p)
		# The bag has already closed. Don't eat the player's next E during its opening animation.
		if p.inventory.action=="bag": p.inventory.action_until=float(game.state.elapsed)
		var prompt="对准这个箱子按 E 取出"+item_name if direction=="take" else "手持"+item_name+"，对准这个箱子按 E 存入"
		game.notify_player(p.peer_id,prompt,4); return true
	if not preload("res://scripts/campaign/physical_items.gd").aimed(p,game.world.targets.get(key,{}).get("area"),4.6) or p.inventory.busy(p) or p.inventory.bag_open: return true
	if direction=="put" and p.inventory.equipped!=item: game.notify_player(p.peer_id,"从背包拿出要存放的物品，再对准箱柜按 E。",3); return true
	p.remove_meta("physical_container")
	var container=game.state.containers[key]; var items=container.items
	var held=p.inventory.amount(item,p)
	var stored=int(items.get(item,0)); var amount=0
	if direction=="take":
		var limit=2 if item=="fuse" else 1 if item=="detector" else 3
		amount=mini(quantity,mini(stored,maxi(0,limit-held)))
	else:
		var total=0
		for v in items.values(): total+=int(v)
		amount=mini(quantity,mini(held,CAPACITY-total))
	if amount<=0:
		game.notify_player(p.peer_id,"物品已被取走，或目标容量已满。",2); return true
	# Apply both ends synchronously on the server: concurrent requests cannot
	# duplicate stacks, quest fuses, detector ownership or role-tool charges.
	var delta=amount if direction=="take" else -amount
	items[item]=stored-delta
	p.inventory.counts[item]=held+delta
	if held+delta==0 and p.inventory.equipped==item: p.inventory.equipped="none"
	if item=="fuse": game.state.team_fuses+=delta
	container.revision+=1
	if item=="fuse": game.notify_player(p.peer_id,"已取出保险丝 · 个人 %s / 2" % p.inventory.amount("fuse",p) if direction=="take" else "保险丝已存回此箱，任务导向已更新。",4)
	game.broadcast_sound("pickup",game.world.targets[key].position)
	p.inventory.begin(p,"interact")
	game.log_event("物资转移",p.name_tag+" / "+key+" / "+item+" / "+str(delta))
	return true
