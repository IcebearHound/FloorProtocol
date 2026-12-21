extends "res://dev/qa_five_day_continuous.gd"
## D4-02, from the callback. Keep both real stock quotes and follow
## the same seller, cord and buyer through the direct purchase.
var hook_gap=0.
var lift=0.
var visits=0
var reaches=0
var follow=false
var owner=false
var filmed={}
var sack_id=0
var seller_rig
var quote={}
var amount=0

func snap(name):
	if filmed.has(name): return
	filmed[name]=true
	capture_endpoint(name)

func seller_frame():
	var order=c.five_day.preparation.sack
	if not is_instance_valid(order) or not order.visible or not order.available: return
	var cook=order.cook
	if not is_instance_valid(cook) or not cook.palm_contact_ready: return
	var wrist=cook.world_pose(cook.chains.right.hand)
	lift=maxf(lift,order.baker.to_local(wrist.origin).y)
	var hook=cook.world_pose(cook.fingertip).origin.lerp(cook.world_pose(cook.second).origin,.38)
	hook_gap=maxf(hook_gap,hook.distance_to(order.global_position))
	visits+=1

func counter():
	var order=c.five_day.preparation.sack
	if not is_instance_valid(order) or not order.visible: return
	var cook=order.cook
	if not is_instance_valid(cook): return
	if order.available:
		if p.global_position.distance_to(order.baker.global_position)>2.1 or not cook.palm_contact_ready: return
		if not order.baker.skeleton or not order.baker.is_visible_in_tree(): return
		sack_id=order.get_instance_id()
		if not seller_rig:
			seller_rig=cook.rig
			seller_rig.skeleton_updated.connect(seller_frame)
	elif order.handoff>=0.:
		reaches+=1
		owner=owner or order.buyer==p and order.get_instance_id()==sack_id
		if order.handoff>.14 and order.handoff<.259 and p.arm_motion.grip_error<.003 and p.arm_motion.hand.visible():
			if not follow:
				var forward=order.baker.global_basis.z.normalized()
				check(forward.dot((p.global_position-order.baker.global_position).normalized())>.94,"the seller faces the buyer throughout the exchange")
				check(c.prompt.text.is_empty(),"no second order over the hands")
			follow=true; snap("receive")
		if order.handoff>.285 and order.handoff<.364: snap("carry-away")

func capture_endpoint(tag: String="endpoint"):
	if tag=="counter-food":
		var sack=c.five_day.preparation.sack
		var seller=sack.cook
		check(seller.hat.is_visible_in_tree() and seller.apron.is_visible_in_tree(),"cap and apron fitted to the seller in person")
		var crown=seller.world_pose(seller.head).origin
		var height=seller.hat.global_position.distance_to(crown)
		check(height>.047 and height<.066 and seller.hat.global_position.y>crown.y,"same head under the cap")
		check(seller.apron.global_position.distance_to(seller.world_pose(seller.hip).origin)<.002,"apron follows the waist")
		quote=c.State.FiveDay.Run.quote(c.public,"food",game.players.size(),int(c.social.money()))
		amount=int(c.model.data.supplies.get("bread",0))
		print("FLOUR buyer=",p.global_position-c.ORIGIN," counter=",sack.baker.global_position-c.ORIGIN," yaw=",sack.baker.global_rotation.y," shirt=",sack.baker.appearance," quote=",quote)
	await super.capture_endpoint(tag)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id!="food": return await super.physical(task_id,move_to_station)
	RenderingServer.frame_post_draw.connect(counter)
	var result=await super.physical(task_id,move_to_station)
	await step(48)
	RenderingServer.frame_post_draw.disconnect(counter)
	if is_instance_valid(seller_rig): seller_rig.skeleton_updated.disconnect(seller_frame)
	if not result: return false
	var f=c.public.five_day
	var order=c.five_day.preparation.sack
	print("BAKER frames=",visits," palm_mm=",hook_gap*1000.," peak=",lift," taking=",reaches," follow=",follow," id=",owner)
	check(visits>=5 and hook_gap<.003 and lift>1.23,"the grip lifts and stays on the actual right index")
	check(reaches>=3 and owner and follow,"the paying player takes the same parcel by its handle")
	check(not order.visible and order.handoff<0. and not game.ui_block,"no receipt modal and no duplicate parcel")
	if quote.paid>0:
		var ledger=c.social.own.ledger.front()
		var alerts=c.services.notifications
		check(ledger.title==f.counter_sale.wallet_title and alerts.seen.has("wallet:"+str(ledger.id)) and alerts.toast_page!="wallet","single handoff, private receipt still filed")
		if quote.credit>0: check(ledger.title.contains("另赊 ¥%d"%quote.credit),"unpaid value separate from the actual cash debit")
	check(f.counter_sale.task=="food" and int(f.counter_sale.buyer)==p.peer_id and f.purchases.bread.quantity==quote.goods.bread,"the quoted quantity belongs to one receipt")
	check(int(c.model.data.supplies.get("bread",0))==amount+int(quote.goods.bread),"one delivery to the actual shared stock")
	return true

func route():
	if not check(current_endpoint()=="D4-02" and not c.public.five_day.done.has("food"),"before the walk to the baker"): return
	await fourth_day_procurement_route()
