extends Node

var game: Node
var labels={}
var stations=preload("res://scripts/campaign/order_station.gd").new()
var shown={}
var covered=[]
const Pair=preload("res://scripts/campaign/double_entry.gd")
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const NAMES=["旁路信号", "安保频段", "接待电锁", "医疗冷链", "物资通风", "档案气压"]
const ROOMS=["配电室", "安保室", "接待处", "医务室", "设备间", "档案室"]
const NOTE_ROOMS=["接待处", "设备间", "医务室", "休息室", "档案室", "待核验室门外"]
# Finished wall faces. The first and last slips clear the entire door return.
const NOTES=[Vector3(-15.7,1.55,2.09),Vector3(23.5,1.55,9.91),Vector3(4,1.55,-35.91),Vector3(11,1.55,20.91),Vector3(-23.91,1.55,-9),Vector3(-27.31,1.55,-.94)]
const CONSOLES=[Vector3(15,1.5,-20.91),Vector3(14.91,1.5,3),Vector3(-16.91,1.5,8),Vector3(5.7,1.5,-35.91),Vector3(24.91,1.5,7.8),Vector3(-12.09,1.5,-14)]
const NOTE_ROT=[0.0,PI,0.0,PI,PI/2,PI/2]
const CONSOLE_ROT=[0.0,-PI/2,PI/2,0.0,-PI/2,-PI/2]

func build():
	if not game.world.order_labels.is_empty():
		labels=game.world.order_labels
		_align_cold_chain()
		return
	for i in range(6):
		for kind in ["note","console"]:
			# The survey is flat. Baked department transforms supply the
			# elevation once, together with the wall and the interaction.
			var pos=NOTES[i] if kind=="note" else CONSOLES[i]
			var rotation=NOTE_ROT[i] if kind=="note" else CONSOLE_ROT[i]
			var normal=Vector3(sin(rotation),0,cos(rotation))
			var panel=game.world.box(pos,Vector3(.58,.58,.065),game.world.mats.black)
			panel.rotation.y=rotation
			var key="order_"+kind+"_"+str(i)
			labels[key]=game.world.text3("%02d\n%s" % [i+1,"检修记录" if kind=="note" else NAMES[i]],pos+normal*.045,25,Color("b6b69c"),rotation,.0045)
			var size=Vector3(.62,.62,.16) if absf(normal.z)>.5 else Vector3(.16,.62,.62)
			game.world.target(key,pos+normal*.1,("检修记录 / " if kind=="note" else "检修端 / ")+NAMES[i],size)
	game.world.order_labels=labels

func reset():
	var count=2 if game.selected_difficulty==0 else 6 if game.selected_difficulty==2 else mini(6,4+int(game.roster.size()/3))
	var pool=[0,1,2,3,4,5]
	for i in range(5,0,-1):
		var j=game.rng.randi_range(0,i)
		var temp=pool[i]; pool[i]=pool[j]; pool[j]=temp
	var jobs=[]
	for i in range(6):
		var code=[]
		for j in range(3): code.append(game.rng.randi_range(1,3) if i%2==0 else game.rng.randi_range(0,3))
		jobs.append({"active":i in pool.slice(0,count),"seen":false,"done":false,"code":code,"values":[0,0,0],"step":0,"next":0.0})
	game.state.merge({"orders":jobs,"orders_required":count,"orders_done":0,"order_errors":0,
		"visitor_required":2 if game.selected_difficulty==0 else 4 if game.selected_difficulty==2 else 3+int(game.roster.size()/4),
		"difficulty":game.selected_difficulty})

func action(p,action_name: String,value: String) -> bool:
	if action_name not in ["read_order","order_digit","order_submit"]: return false
	var parts=value.split(":")
	if parts.size()<1 or not parts[0].is_valid_int(): return true
	var index=int(parts[0])
	if index<0 or index>=6: return true
	var job=game.state.orders[index]
	if not job.active or job.done: return true
	if Pair.active(game.state):
		if index==Pair.LOCK: develop(p,job,action_name,parts)
		return true
	if action_name=="read_order":
		if game._near(p,"order_note_"+str(index),3):
			p.inventory.begin(p,"interact")
			if not job.seen: game.task_complete("抄录检修记录 · "+NAMES[index],p.peer_id)
			job.seen=true
			game.log_event("检修记录",NAMES[index]+" / "+p.name_tag)
			game.notify_player(p.peer_id,NAMES[index]+" · "+clue(index)+" · 已抄入手机 / 值班簿",7)
		return true
	if not game._near(p,"order_console_"+str(index),3) or p.hidden: return true
	if not job.seen:
		game.notify_player(p.peer_id,"先到"+NOTE_ROOMS[index]+"查阅同编号检修记录。",4)
		return true
	if game.state.elapsed<job.next: return true
	p.inventory.begin(p,"interact")
	job.next=game.state.elapsed+(.35 if p.role==2 else .55)
	if action_name=="order_digit" and parts.size()==2 and parts[1].is_valid_int():
		var digit=int(parts[1])
		if digit<0 or digit>2: return true
		if index%2==0:
			if digit+1==job.code[job.step]:
				job.step+=1
				if job.step==3: complete(index,p)
			else: mistake(index,p)
		else: job.values[digit]=(int(job.values[digit])+1)%4
	elif action_name=="order_submit" and index%2==1:
		if job.values==job.code: complete(index,p)
		else: mistake(index,p)
	return true

# A completed strip only enables exposure. The host still owns the
# physical interlock; turning a hidden or distant device is not an action.
func develop(p,job: Dictionary,verb: String,parts: PackedStringArray):
	var s=game.state
	if not s.power_done or not s.reception_done or not job.seen or s.elapsed<job.next: return
	if p.monitor or p.inventory.bag_open or p.inventory.busy(p) or not game._near(p,Pair.STATION): return
	if not Physical.aimed(p,game.world.targets[Pair.STATION].area,3.): return
	if verb=="order_submit" and parts.size()==1 and job.values==job.code:
		p.inventory.begin(p,"interact")
		complete(Pair.LOCK,p)
		game.broadcast_sound("record",CONSOLES[Pair.LOCK])
		return
	if verb!="order_digit" or parts.size() not in [2,3] or parts[1] not in ["0","1","2"]: return
	if parts.size()==3 and parts[2]!="-1": return
	var digit=int(parts[1])
	job.values[digit]=posmod(int(job.values[digit])+(-1 if parts.size()==3 else 1),4)
	job.next=s.elapsed+Pair.WIND
	p.inventory.begin(p,"interact")
	p.inventory.action_until=job.next
	game.broadcast_sound("click",CONSOLES[Pair.LOCK])

func complete(index: int,p):
	var job=game.state.orders[index]
	if job.done: return
	job.done=true
	game.state.orders_done+=1
	game.task_complete("还原 06 号底片" if Pair.active(game.state) else NAMES[index],p.peer_id)
	game.broadcast_sound("click",game.world.targets["order_console_"+str(index)].position)
	game.log_event("底片冲印" if Pair.active(game.state) else "工单完成",("06 / "+game.state.double_entry.stamp if Pair.active(game.state) else NAMES[index])+" / "+p.name_tag)
	game.director.add_pressure(7)

func mistake(index: int,p):
	var job=game.state.orders[index]
	job.step=0
	job.next=game.state.elapsed+2.5
	game.state.order_errors+=1
	game.violate(p,18,"校准失败，设备发出警报。")
	game.expedition.noise(p,game.world.targets["order_console_"+str(index)].position)
	game.director.add_pressure(16)

func clue(index: int) -> String:
	if Pair.active(game.state) and index==Pair.LOCK: return "对齐底片的三段红线"
	var code=game.state.orders[index].code
	if index%2==0: return "%s → %s → %s" % code
	return "A+B = %s   B+C = %s   A+C = %s" % [code[0]+code[1],code[1]+code[2],code[0]+code[2]]

# The original cold-chain plate was hung in the centre of the sliding
# north door. Move the stock triplet before FieldDevices adds its dials.
# An editor-moved label, target or plate is no longer the stock triplet.
func _align_cold_chain():
	const key="order_console_3"
	var original=Levels.place(Vector3(8,1.5,-35.7))
	var label=labels[key]
	var target=game.world.targets[key]
	var plate=label.get_node_or_null("../../Props/MeshInstance3D_027")
	if not plate is MeshInstance3D or not plate.mesh is BoxMesh: return
	if not plate.mesh.size.is_equal_approx(Vector3(.58,.58,.065)): return
	if not plate.global_position.is_equal_approx(original): return
	if not label.global_position.is_equal_approx(original+Vector3.BACK*.045): return
	if not target.area.global_position.is_equal_approx(original+Vector3.BACK*.1): return
	for part in [plate,label,target.area]:
		part.global_position+=Levels.place(CONSOLES[3])-original
	target.position=target.area.global_position

func _process(_delta):
	if labels.is_empty() or not game.state.has("orders"): return
	if Pair.active(game.state):
		# A camera restore can return directly from a normal shift. Suppress
		# only labels we own; a hidden station must stay hidden on return.
		shown.clear()
		for label in labels.values():
			if label.visible:
				covered.append(label)
				label.text=""
				label.hide()
		return
	for label in covered: label.show()
	covered.clear()
	var controls=game.field_devices.switches
	for i in range(6):
		var device="order_console_"+str(i)
		if not controls.has(device): continue
		var job=game.state.orders[i]
		var cooling=job.active and job.seen and not job.done and game.state.elapsed<job.next
		var previous=shown.get(i)
		if previous and previous.cooling==cooling and previous.job==job: continue
		shown[i]={"cooling":cooling,"job":job.duplicate(true)}
		for kind in ["note","console"]:
			var key="order_"+kind+"_"+str(i)
			var value=""
			if job.active and job.seen and not job.done:
				if kind=="note": value=clue(i).replace("   ","\n")
				else: value="%s / 3"%job.step if i%2==0 else "A %s  B %s  C %s"%job.values
			stations.update(labels[key],i,kind=="note",job,cooling,controls[device],value)
			var readout="本班免检"
			if job.active:
				if job.done: readout="检修完成"
				elif kind=="note": readout="已抄录" if job.seen else "待抄录"
				elif not job.seen: readout="缺少检修记录"
				else: readout="已接通 "+value if i%2==0 else value
			labels[key].text="%02d %s\n%s"%[i+1,"检修记录" if kind=="note" else NAMES[i],readout]
			if job.active and not job.done:
				if kind=="note" and job.seen: labels[key].text+="\n"+value
				elif kind=="console" and cooling: labels[key].text+="\n复位中"
			game.world.targets[key].title="%02d %s · %s" % [i+1,NAMES[i],"免检" if not job.active else "已完成" if job.done else "检修记录" if kind=="note" else "校准端"]
