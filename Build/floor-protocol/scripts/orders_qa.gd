extends RefCounted

const NOTE_APPROACH=[Vector3(-8,0,5),Vector3(7,0,14.5),Vector3(8,0,-13),Vector3(-6,0,14),Vector3(-9,0,-3.5),Vector3(-5.5,0,-14)]
const CONSOLE_APPROACH=[Vector3(7.5,0,-7),Vector3(8,0,10),Vector3(-8,0,8.5),Vector3(7,0,-14),Vector3(8,0,14.5),Vector3(-4,0,-6.5)]

func run(t):
	var g=t.game
	var s=g.state
	t.check(s.orders_required==4,"formal_solo_requires_four_random_work_orders")
	# Explicit fixture activates all six variants so every puzzle is exercised.
	for job in s.orders: job.active=true
	s.orders_required=6
	s.rules=[]
	s.stun_until=s.elapsed+200
	t.pose(Vector3(0,0,12),Vector3(0,1.5,0))
	g.request_action("read_order","0")
	t.check(not s.orders[0].seen,"remote_work_order_read_rejected")
	for i in range(6):
		var job=s.orders[i]
		var key="order_console_"+str(i)
		t.pose(CONSOLE_APPROACH[i],g.world.targets[key].position)
		g.request_action("order_digit","%s:0" % i)
		t.check(job.step==0 and job.values==[0,0,0],"work_order_requires_inspection_"+str(i))
		key="order_note_"+str(i)
		t.pose(NOTE_APPROACH[i],g.world.targets[key].position)
		await t.wait(.15)
		t.check(g.local_player.aim_target()==key,"inspection_raycast_"+str(i),g.local_player.aim_target())
		t.key(KEY_E,true)
		await t.wait(.15)
		t.key(KEY_E,false)
		t.check(job.seen and g.hud.modal.is_empty(),"E_records_calibration_clue_without_panel_"+str(i))
		if i==1: await t.screenshot("22-inspection-record")
		g.hud.close_modal()
		key="order_console_"+str(i)
		t.pose(CONSOLE_APPROACH[i],g.world.targets[key].position)
		await t.wait(.15)
		t.check(g.hud.modal.is_empty(),"calibration_console_uses_world_keys_"+str(i))
		if i==0:
			var previous=s.order_errors
			g.request_action("order_digit","0:"+str(job.code[0]%3))
			t.check(s.order_errors==previous+1 and s.noise_at>s.elapsed,"wrong_calibration_raises_alarm")
			await t.wait(2.65)
		if i%2==0:
			for digit in job.code:
				t.key(KEY_1+digit-1,true); await t.wait(.03); t.key(KEY_1+digit-1,false)
				await t.wait(.61)
		else:
			for digit in range(3):
				for turn in range(job.code[digit]):
					t.key(KEY_1+digit,true); await t.wait(.03); t.key(KEY_1+digit,false)
					await t.wait(.61)
			if i==1: await t.screenshot("23-load-balancing")
			t.key(KEY_E,true); await t.wait(.03); t.key(KEY_E,false)
		t.check(job.done,"calibration_controls_complete_order_"+str(i))
		var count=s.orders_done
		g.request_action("order_submit",str(i))
		t.check(s.orders_done==count,"order_reward_cannot_duplicate_"+str(i))
		g.hud.close_modal()
	t.check(s.orders_done==6,"all_six_facility_work_orders_completed")
	g.hud.rules_visible=true
	g.hud.journal_page=1
	await t.wait(.2)
	await t.screenshot("24-work-order-journal")
	g.hud.rules_visible=false
	g.hud.journal_page=0
	s.rules=["bell","crouch"]
	s.stun_until=0
	s.noise_active=false
	s.noise_at=0
	g.local_player.exposure=0
