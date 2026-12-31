extends RefCounted
## The campaign dial and the independent night shift share these stations.
## Follow the selected job, not the global checklist or an unseen solution.
static func for_job(job: Dictionary,s: Dictionary) -> Array:
	var key=str(job.get("key",""))
	var fuse_job=job.get("cue",{}).get("fuses",false)
	if not s.get("campaign_mode",false) and not job.get("optional",false):
		fuse_job=fuse_job or s.get("containers",{}).get(key,{}).get("items",{}).get("fuse",0)>0
	if key=="power" or fuse_job:
		if s.get("fuses_installed",false): return ["恢复供电","保险丝装好了，按灯窗图案拨开关。"]
		if key=="power" and s.get("campaign_mode",false) and int(s.get("team_fuses",0))+int(s.get("fuses_inserted",0))>=2:
			return ["恢复供电","带保险丝的人来装，先 A 槽再 B 槽。" if not s.get("fuses_inserted",0) else "还差一枚，带保险丝的人装进 B 槽。"]
		if s.get("fuses_inserted",0)==1: return ["恢复供电","还差一枚保险丝才能接通回路。"]
		if s.get("campaign_mode",false) and preload("res://scripts/campaign/safe07_fault.gd").since_trip(s)>=0.:
			return ["恢复供电","七号梯联锁跳脱，得接通备用电。"]
		return ["恢复供电","配电柜需要两枚保险丝。"]
	var file=preload("res://scripts/campaign/safe07_underprint.gd")
	if file.active(s):
		if key=="facility_office": return ["核对到场时间","他还没到，谁签的收条？"]
		if key=="facility_cold": return ["核对到场时间","医务室也留着手环记录。"]
		if key=="facility_dense" and not file.witness(s,file.THIRD): return ["复测地下标高","图纸只到 −14.70 米。"]
	match key:
		"reception":
			if s.has("double_entry"):
				if s.visitor_index>0: return ["复核交档人","同一张脸又出现在接待台。"]
				return ["确认交档人","交档人得和预约记录对得上。"]
			return ["把好入口","访客的证件和预约都得核实。"]
		"archive": return ["准备出楼","电梯放行要用出楼档案。"]
		"dossier": return ["找回档案","档案掉了，电梯无法核验。"]
		"exit":
			if s.get("elevator_called",false): return ["乘电梯撤离","所有人进轿厢后才能出发。"]
			if s.get("case_delivered",false): return ["乘电梯撤离","读卡器已收下出楼档案。"]
			return ["办理撤离","读卡器收到档案才会放行。"]
		"campaign_manifest": return ["核实转运名单","早餐单上多了一个人。\n谁能走维护道，得看原件。"]
		"campaign_service":
			if not s.power_done: return ["打通维护道","主配电还没恢复。"]
			if not s.wing_relays.get("relay_pump",false): return ["打通维护道","泵房旁路还没接通。"]
			if not s.get("campaign_manifest",false): return ["核实转运名单","泵房通了，还差档案室的原件。"]
			return ["从维护道撤离","原件对过了，泵房旁路也通了。"]
		"facility_inlet","facility_outlet","relay_pump":
			if not s.get("power_done",false): return ["重启泵房","水泵和阀门需要先恢复供电。"]
			if not s.facility_done.get("facility_inlet",false): return ["重启泵房","进水没关，管道就没法泄压。"]
			if not s.facility_done.get("facility_outlet",false): return ["重启泵房","进水已关，管道里还有压力。"]
			return ["重启泵房","压力归零，可以接通旁路了。"]
		"facility_office": return ["恢复通信","办公区中继需要通信授权。"]
		"facility_cold": return ["恢复冷链","温控探头校准后才能重启中继。"]
		"facility_hub": return ["清除监控干扰","校准后监控能清晰两分钟。" if s.power_done else "监控断电了，得先恢复供电。"]
		"facility_dense": return ["争取时间","核对目录能多争取一分钟。" if s.power_done else "密集库断电了，得先恢复供电。"]
		"rescue": return ["救回同伴","同伴被困在收容室。"]
		"supply_campaign": return ["取回补给","寄存清单上的箱号是 B-07。"]
		"campaign_neighbor": return ["联系后援","同车邻居能让接应多等一会儿。"]
		"medical_station": return ["接受急救","能恢复生命，降低身份暴露。" if s.get("campaign_mode",false) else "急救站能降低身份暴露。"]
		"valve": return ["排除过热","冷却回路的温度过高。"]
		"charge": return ["补充电量","监控终端的电量已经不足一半。"]
		"emf": return ["探查异常","感应仪能探测附近的异常信号。"]
	if key.begins_with("order_note_"): return ["查找检修线索","工单上的读数决定旋钮位置。"]
	if key.begins_with("order_console_"):
		if s.has("double_entry"):
			if key=="order_console_5": return ["还原交档底片","冲印完成后才能取走档案。" if s.power_done else "冲印架没电，得先恢复供电。"]
			return ["九号替班","打卡能替全队挡一次凝视客。"]
		return ["完成检修","已拿到读数，可以调整旋钮了。"]
	if key.begins_with("relay_"): return ["恢复翼区中继","封闭翼区要接通三处中继。"]
	if key.begins_with("tape_") or key.begins_with("loose_tapes_"): return ["收集录音","拿到原带就能回放当班记录。"]
	return ["完成交接","封楼前要完成本班的交接清单。"]
