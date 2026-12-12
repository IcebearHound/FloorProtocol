extends "res://scripts/campaign/field_face.gd"
## Each device shows only its own source. Reading the terminal never
## substitutes for reaching the carriage or checking the crew's registry.
const VERBS={"batch":"核对批次","route":"对照拓印","answer":"回拨核验","terminal":"查车次","train":"核对车身","medical":"交伤情卡"}
var reader
var station: String

func open(owner,source: String):
	station=source; reader=owner
	mount(owner.c,280)
	var f=c.public.five_day
	var index=KEY_1
	for task in owner.w.tasks_for(station):
		if task.mode!="interact" or owner.w.interaction.automatic(str(f.event),task): continue
		action(index,VERBS.get(task.id,task.title),operate.bind("five_act",f.event+"/"+task.id,task.station),task.title)
		index+=1
	if station=="five_evac_phone": action(index,"补登记",operate.bind("five_evac_register","",""),"通过原社区号码补核我的队伍登记")

func _draw():
	var f=c.public.five_day
	var r=f.world.get("evacuation",{}).get("sources",{})
	if r.is_empty():
		plate("等待信号","—")
		return
	match station:
		"five_evac_receiver":
			tag("接应员","ID     "+str(r.staff.credential))
			entry(116,"岗位",str(r.staff.post))
			entry(172,"当班",str(r.staff.time)+"　 /　 第 "+str(r.staff.batch)+" 批")
			entry(228,"墙面段号",str(r.entrance.section),SEAL)
		"five_evac_medic":
			tag("伤情交接","07    /    MED")
			entry(116,"部位",f.injury.get("part","前臂"))
			entry(172,"包扎","已完成" if f.injury.get("treated",false) else "待确认")
			entry(228,"清点","已交接" if f.done.has("medical") else "请全员站到灯下",SEAL)
		"five_evac_phone":
			plate("社区值守   /   原号码","TEL    07")
			rule(38,83,size.x-76,Color("141d1b"),114)
			word(59,125,"值守员",18,MINT)
			word(58,170,"「"+str(r.callback.answer)+"」",25,PAPER,size.x-94)
			word(40,241,"已登记　%d 人"%r.callback.registry.size(),20,PAPER)
			word(0,241,"可重复回拨",18,Ink.MUTED,size.x-40,HORIZONTAL_ALIGNMENT_RIGHT)
		"five_evac_terminal","five_evac_train":
			var terminal=station=="five_evac_terminal"
			var row=r.terminal if terminal else r.plate
			var tint=AMBER if terminal else PAPER
			plate("当前停靠" if terminal else "车身铭牌","HY    /    "+str(row.carriage))
			rule(38,84,size.x-76,Color("0d1716") if terminal else PAPER,110)
			var ink=tint if terminal else PEN
			word(61,125,str(row.car),26,ink,-1,HORIZONTAL_ALIGNMENT_LEFT,Ink.INDEX)
			word(58,169,"开往  "+str(row.destination),26,ink)
			word(0,160,str(row.carriage),55,ink,size.x-126,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
			word(0,158,"车厢",21,ink,size.x-65,HORIZONTAL_ALIGNMENT_RIGHT)
			var boarding=reader.Checks.boarding_cleared(f)
			word(40,240,"到车门旁核对车身铭牌" if terminal else "可以登车" if boarding else "全员核验、交接伤情后开门",19,PAPER)
