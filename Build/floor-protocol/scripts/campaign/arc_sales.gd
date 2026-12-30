extends RefCounted
## One host transaction for the showroom and the phone. The client signs
## a quotation, never a paint dictionary, parking pose, or wallet identity.
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const Pavilion=preload("res://scripts/campaign/arc_pavilion.gd")
const Round=Catalog.Round
const Cash=Catalog.Cash

static func quote(c,channel: String,verb: String,step: int,amount: int,wallet: Dictionary) -> String:
	return "%s:%s:%d:%d:%d"%[channel,verb,step,amount,c.social.wallet_marker(wallet)]

static func decline(c,id: int,why: String):
	c.send_message(id,why,"arc:error")

static func eligibility(c,id: int,channel: String) -> String:
	if not c.enabled or not c.rides.ready() or c.failure or c.paused or c.life_view.sleeping:
		return "目前暂停交车。"
	var p=c.game.players[id]
	if p.downed or p.captured or p.hidden or p.restrained() or p.traversing or p.lift_riding or p.rail_phase!="" or c.rides.riders.has(id):
		return "请在安全处下车后再办理。"
	if channel=="desk":
		var desk=c.targets.get(Catalog.DESK)
		if not is_instance_valid(desk) or not c.Reach.accessible(p,desk): return "请到一楼顾问台签单。"
	elif channel=="app":
		# As for community vehicles, the order can travel over SMS.
		c.phone_power.ensure(id)
		if not c.phone_power.carried(id) or not c.phone_power.voice_online(id) or not c.phone_power.can_operate(id):
			return "请拿起手机并关闭飞行模式后再试。"
	else: return "无效的购车渠道。"
	return ""

static func delivery(c,kind: String) -> Dictionary:
	for i in Pavilion.BAYS.size():
		var local=Catalog.PLAZA-Vector3(Pavilion.BAYS[i],0,Pavilion.DELIVERY)
		var pose=c.rides.delivery_at(kind,local,0.)
		if pose.origin.is_finite():
			return {"park":Round.parking(pose.origin-c.ORIGIN,0.),"bay":i+1}
	return {"park":[],"bay":0}

static func request(c,id: int,key: String,detail: String):
	if not c.game.authority or not c.active or not c.game.players.has(id) or not c.member_tokens.has(id): return
	if detail.length()>80 or key.length()>52 or detail.count(":")!=4: return
	var channel=detail.get_slice(":",0)
	var verb=detail.get_slice(":",1)
	var reason=eligibility(c,id,channel)
	if not reason.is_empty(): decline(c,id,reason); return
	var d=c.model.data
	var token=c.member_tokens[id]
	var wallet=c.social.account(id)
	if wallet.is_empty(): return
	var buying=verb=="buy"
	var step=0
	var amount=0
	var sku=key
	var unit=key
	var title=""
	if buying:
		if not Catalog.available(sku):
			decline(c,id,"这款车不在可售目录内。"); return
		step=int(detail.get_slice(":",2))
		if not step in Catalog.TERMS:
			decline(c,id,"请重新选择付款方式。"); return
		amount=Catalog.down(Catalog.cost(sku),step)
		title="首付" if step!=0 else "全款"
	elif verb in ["period","settle"] and channel=="app":
		var order=wallet.get("auto_orders",{}).get(unit)
		if not order or not unit in wallet.get("garage",[]) or not d.watch_round.get(unit,{}).get("private",false) or not Catalog.owed(wallet,unit):
			decline(c,id,"找不到这份待还合同。"); return
		sku=order.sku; step=int(order.completed)
		amount=Catalog.due(order) if verb=="settle" else Catalog.instalment(int(order.total),int(order.terms),step)
		title="结清" if verb=="settle" else "第 %d 期"%(step+1)
	else:
		decline(c,id,"请重新选择业务。"); return
	if detail!=quote(c,channel,verb,step,amount,wallet):
		decline(c,id,"报价或零钱已更新，请重新核对。"); return
	if amount<=0 or int(wallet.cents)<amount:
		decline(c,id,"零钱不足，还差 "+Catalog.money(amount-int(wallet.cents))+"。"); return
	# Keep an undo copy of just this account. Never create a live chassis
	# or publish the new balance before the save leaf has committed.
	var before=wallet.duplicate(true)
	var bay=0
	if buying:
		var place=delivery(c,Catalog.model(sku))
		bay=place.bay
		unit=Round.add_private(d,token,Catalog.model(sku),place.park,Catalog.paint(sku))
		if unit.is_empty():
			decline(c,id,"未能登记新车，未扣款。"); return
		if not wallet.has("auto_orders"): wallet.auto_orders={}
		wallet.auto_orders[unit]={"sku":sku,"total":Catalog.cost(sku),"terms":step,"completed":0,"day":int(d.day),"channel":channel}
	else:
		var contract=wallet.auto_orders[unit]
		contract.completed=int(contract.terms) if verb=="settle" else step+1
	var success=Cash.credit(d,token,-amount,"弧光 4S · "+title+" · "+Round.label(unit))
	var previous=d.get("checkpoint",{})
	var revision=d.revision
	if success:
		d.revision=int(revision)+1
		if previous.has("five_day"):
			d.checkpoint=previous.duplicate()
			Cash.mirror_payments(d)
		c.remember_members(false)
		success=c.model.save_game()
	if not success:
		wallet.clear(); wallet.merge(before)
		if buying: d.watch_round.erase(unit)
		if previous.has("five_day"): d.checkpoint=previous
		d.revision=revision
		decline(c,id,"交易未能保存，未扣款。请稍后重试。")
		return
	c.sync_state()
	if buying: c.rides.reconcile()
	var notice=Round.label(unit)+"  ·  已付"+title+" "+Catalog.money(amount)
	if buying:
		notice+=("，请到弧光 4S 店门前 %02d 号位提车。"%bay if bay else "，交车位已满，新车已入库。")
	c.send_message(id,notice,"arc:ok:%s:%d"%[unit,bay])
