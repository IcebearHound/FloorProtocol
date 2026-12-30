extends RefCounted
## Only the local F9 stage uses the stand-in. Both players in a campaign
## must perform the actual gesture; nobody can manufacture an ally there.
const Places=preload("res://dev/guest_cases.gd")
const LEAVES=7
const CUTS=[
	["随行壹人","抱住听一轮，再按 G 放下，低头看。","Carton","物件"],
	["分机 101","看看门里。回头等半秒，再看一次。","Extension","场景"],
	["三号位 · 逆行公路","回头看黄出租，走近，听最后一声从哪儿来。","Convoy","场景"],
	["加座","按 E 入席，按 F 举杯。看对面的空位。","Supper","物件"],
	["玻璃夹层","蹲下再站起，看后门玻璃里的嘴。","Glass","场景"],
	["上铺","关掉手电，抬头看床单。","Berth","场景"],
	["反向广播","走两步，等整间浴室静下来。","Listener","场景"],
	["重曝","向前走几米，停下回头看。","Exposure","独行"],
	["搭肩客","低头看自己的肩，蹲住别动。","Collar","本人"],
	["搭肩客","看看同伴的肩，再打开手电。","Witness","同伴"],
	["来访人","看着观察窗，蹲下来对一对底联。","Slip","独行"],
	["来访人","同伴站着。你蹲下，和他一起读。","Sign","双人"],
	["空雨衣","跟着绳子靠近那双湿靴。","Oilskin","独行"],
	["空雨衣","沿着绳子走到同伴身边。","Team","双人"],
	["电极下","蹲下用手电照住电池，再熄灯。","Spider","车库"],
	["一比十","右键看图两秒，合上后低头倒退。","Plan","屋内"],
	["一比十","看着同伴胸前的小门，倒退一步。","Visitor","屋外"],
	["单人井笼","按住 E 摇紧红轮，再抬头看秤。","Well","井底"],
	["临时停靠","走两步，停在桥上，看一侧的车门。","Bridge","浅水桥"],
	["原路退回","别急着上车。对面单左右摇头，再看它。","Freight","末班车"],
	["对照夹影","按 Q 对照，等同伴收起手机。","Negative","手机"],
]

# The demo partner answers only once the photographer has framed both
# subjects. In a real session the other player decides whether to stow.
class Sitter extends Node:
	var c
	var poll=0.
	func _physics_process(delta: float):
		if c.paused or c.game.players.get(2)!=get_parent() or not is_instance_valid(c.panel_body): return
		poll-=delta
		if poll>0.: return
		poll=.18
		var shot=c.panel_body.find_child("ThirdPrint",true,false)
		var raised=not shot or shot.ready_for<2.
		if raised!=(c.social.views.get(2,{}).get("pose","")=="reading"):
			Places.handset(c,get_parent(),raised)

static func place(c,key: String):
	if key!="Negative":
		Places.place(c,key)
		return
	# A new rehearsal may not have any local photos, just like someone
	# joining a running campaign. Supply two excerpts, not two fake shots.
	Places.place(c,"Extension")
	var r=c.five_day.Rules
	r.evidence(c.model,"box_guest","101 包裹 · 第二联","寄件人和收件人都没填，随行人数写了个壹。")
	r.evidence(c.model,"extension","社区回拨 · 分机 101","最后那个人用两只手抵住了门框，手指在屋里。")
	c.public=c.model.public_view()
	c.services.known=c.services.facts()
	c.handbook.phone.apps.record_state.clear()
	c.handbook.phone.apps.record_target="fact:five_extension"
	var stand=Places.studio(c)
	var partner=Sitter.new()
	partner.c=c
	stand.add_child(partner)

static func clear(c):
	var w=c.five_day
	var p=c.game.local_player
	w.air.reset()
	w.pizza.release(p)
	if w.evacuation.active(c.public): w.evacuation.journey.clear()
	w.evacuation.release_passengers()
	w.evacuation.route.clear_hands()
	c.spiderbot.release(0)
	Places.release(c)

static func fail(menu,reason: String):
	# Stop the tour, not the renderer. The launcher requires EXTRA_TOUR_OK
	# and rejects errors even when the normal shutdown returns exit code 0.
	push_error(reason)
	Places.release(menu.host.campaign)
	menu.host.request_quit()

static func tour(menu,first: int):
	var c=menu.host.campaign
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var photo=DisplayServer.get_name()!="headless" and not dir.is_empty()
	# tour() runs only for --preview-check. A window flag is not proof of
	# gameplay focus. Supply the same focus as the street tests even when
	# no pictures are requested. Real previews still need an in-window click.
	if DisplayServer.get_name()!="headless":
		var pointer=preload("res://dev/qa_inbreath_street.gd").Pointer.new()
		pointer.game=menu.host
		pointer.focused=true
		menu.host.pointer=pointer
	var visited=[]
	if "--guest-menu" in OS.get_cmdline_user_args():
		for n in 8: await menu.get_tree().physics_frame
		if not menu.chooser.visible or not c.paused or not c.game.ui_block or menu.page_index!=menu.COPIES:
			fail(menu,"Opening the extra stops should leave the street paused")
			return
		if photo:
			await RenderingServer.frame_post_draw
			menu.get_viewport().get_texture().get_image().save_png(dir.path_join("entry.png"))
		menu.tap(KEY_RIGHT)
		menu.tap(KEY_LEFT)
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=menu.rows[0].strip.get_global_rect().get_center()
		for state in [true,false]:
			click.pressed=state
			menu.get_viewport().push_input(click,true)
	for n in CUTS.size()+1:
		var i=(n+first)%CUTS.size()
		var key=CUTS[i][2]
		if n:
			menu.tap(KEY_F9)
			if not menu.chooser.visible or not c.paused:
				fail(menu,"Guest selector unavailable at "+key)
				return
			var page=menu.COPIES+int(i/LEAVES)
			if menu.page_index!=page:
				if i: menu.tap(KEY_TAB)
				else:
					menu.tap(KEY_LEFT)
					menu.tap(KEY_LEFT)
			if photo and i%LEAVES==0:
				await RenderingServer.frame_post_draw
				menu.get_viewport().get_texture().get_image().save_png(dir.path_join("page-"+key+".png"))
			menu.tap(KEY_1+i%LEAVES)
		for frame in 64: await menu.get_tree().physics_frame
		var p=menu.host.local_player
		var stage=c.five_day.air.other
		var members=2 if key in ["Witness","Sign","Team","Visitor","Negative"] else 1
		var event=Places.STOPS.get(key,"D1-04")
		if key=="Negative":
			var desk=c.panel_body.find_child("RecordDesk",true,false)
			menu.tap(KEY_Q)
			for frame in 12: await menu.get_tree().physics_frame
			if not is_instance_valid(desk) or desk.find_children("NegativeSeam","ColorRect",true,false).size()!=2 or not desk.find_child("ThirdPrint",true,false):
				fail(menu,"Guest preview did not open both prints")
				return
			menu.tap(KEY_ESCAPE)
			for frame in 18: await menu.get_tree().physics_frame
		if key=="Supper":
			# This guest has no place setting until we actually sit down.
			menu.tap(KEY_E)
			for frame in 24: await menu.get_tree().physics_frame
			if not c.five_day.pizza.seated(p.peer_id) or not is_instance_valid(stage.stage):
				fail(menu,"Guest preview did not reach the booth: "+str([c.aim(),menu.host.pointer.gameplay(),c.paused,menu.host.ui_block,c.five_day.pizza.seated(p.peer_id),stage.current]))
				return
			menu.tap(KEY_F)
			for frame in 10: await menu.get_tree().physics_frame
			if c.public.five_day.world.pizza.get("toasts",{}).is_empty():
				fail(menu,"Guest preview F did not raise the glass")
				return
			menu.tap(KEY_SPACE)
			for frame in 28: await menu.get_tree().physics_frame
		var ready=not c.five_day.pizza.seated(p.peer_id) if key=="Supper" else is_instance_valid(stage.stage)
		if menu.selected!=menu.TITLES.size()+i or c.public.five_day.event!=event or not ready or menu.host.players.size()!=members or not p.grounded or p.restrained() or c.failure or c.paused or menu.host.ui_block or menu.chooser.visible:
			fail(menu,"Guest preview %s not playable: %s"%[key,[menu.selected,c.public.five_day.event,stage.current,menu.host.players.size(),p.grounded,p.position,c.failure,c.paused,menu.host.ui_block,c.modal_key]])
			return
		print("EXTRA_PREVIEW_OK ",key," feet=",p.position-c.ORIGIN)
		if n<CUTS.size(): visited.append(key)
	menu.tap(KEY_F9)
	menu.tap(KEY_ESCAPE)
	if c.paused or menu.host.ui_block or menu.chooser.visible or visited.size()!=CUTS.size() or not Places.STOPS.keys().all(func(key): return key in visited):
		fail(menu,"Guest preview did not return to the street")
		return
	Places.release(c)
	print("EXTRA_TOUR_OK")
	menu.host.request_quit()
