extends SceneTree
## Check cross-day supplies with real campaign rules, identity saves and bags.
const State=preload("res://scripts/campaign/campaign_state.gd")
const N=State.Nutrition
const Items=preload("res://scripts/campaign/physical_items.gd")
const Tap=preload("res://scripts/campaign/dispenser_meter.gd")
const Source="water_HouseA_0"
var checks=0
var failures=0

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _initialize(): call_deferred("run")

func run():
	var model=State.new()
	model.begin_five_day(70484)
	var d=model.data
	var host="a".repeat(64); var guest="b".repeat(64)
	var c={"model":model,"game":{"authority":true,"multiplayer":root.multiplayer},"member_tokens":{1:host,2:guest},
		"Household":preload("res://scripts/campaign/household_tasks.gd"),"nutrition_view":{"effects":{}},"nutrition_cooldowns":{}}
	Items.reconcile(c)
	check(not Items.owned(d,1).has("flashlight") and not Items.owned(d,2).has("flashlight"),"preserve the first-night handoff")
	State.FiveDay.enter(model,"D1-05")
	d.five_day.done.map=true
	model.begin_wallet(guest)
	var funds=d.funds
	check(State.FiveDay.act(model,"D1-05","flashlight",{"id":2,"online":[1,2],"station":"shop"}).ok,"guest collects the torch")
	Items.reconcile(c,2)
	check(d.funds==funds-3 and d.supplies.flashlight==2 and Items.owned(d,1).flashlight==1 and Items.owned(d,2).flashlight==1,"one sale equips both bags")
	model.end_wallet()
	for id in range(3,9): c.member_tokens[id]=str(id).repeat(64)
	Items.reconcile(c,8); Items.reconcile(c,1)
	for id in c.member_tokens:
		check(Items.owned(d,id).flashlight==1,"one torch per new or returning resident "+str(id))
		N.bind(d,id,c.member_tokens[id])
		N.state(d,id).hydration=28.
		N.draw(model,id,Source,"drink")
		N.draw(model,id,Source,"fill")
		check(N.state(d,id).hydration==73. and N.source(d,Source).remaining==8-id,"one shared drink or fill per person")
	check(model.spend_from("flashlight",1,guest),"guest sets torch aside")
	Items.reconcile(c)
	check(d.supplies.flashlight==7 and Items.owned(d,2).flashlight==0 and Items.owned(d,1).flashlight==1,"no new torch after setting one down")
	c.public=model.public_view()
	var tap=Tap.offer(c,Source)
	check(tap.left==0 and not tap.fill and not tap.drink and tap.state=="今日已取","spent jug and locked controls")
	var bottles=d.supplies.water
	N.draw(model,1,"water_HouseB_0","fill")
	check(d.supplies.water==bottles+1,"other dispenser is independent")
	d.nutrition.erase("2")
	State.FiveDay.enter(model,"D2-01")
	c.public=model.public_view()
	tap=Tap.offer(c,Source)
	check(tap.left==8 and tap.fill and tap.drink and not N.drawn(d,1,"water_HouseB_0"),"new day immediately reopens both controls and refills all jugs")
	N.draw(model,1,Source,"fill"); N.draw(model,1,Source,"drink")
	check(N.source(d,Source).remaining==7 and d.supplies.water==bottles+2 and N.state(d,1).hydration==73.,"first draw resets once, repeated request rejected")
	Items.reconcile(c,1)
	var path="user://qa-daily-kit.json"
	var fresh=State.new()
	if model.save_game(path) and fresh.load_game(path):
		d=fresh.data; c.model=fresh; c.member_tokens.erase(2); c.member_tokens[12]=guest
		N.bind(d,1,host); N.bind(d,12,guest)
		Items.reconcile(c,12)
		check(N.drawn(d,1,Source) and not N.drawn(d,12,Source),"reconnect remembers today's claim, not yesterday's")
		N.draw(fresh,12,Source,"drink")
		check(N.source(d,Source).remaining==6 and N.state(d,12).hydration==100.,"returning resident gets one drink")
		check(d.supplies.flashlight==7 and Items.owned(d,12).flashlight==0,"reconnect cannot clone a dropped torch")
		# Single-torch legacy saves contain only the purchaser's stack.
		d.physical_items.bags[guest].erase("flashlight")
		Items.reconcile(c,12)
		check(Items.owned(d,12).flashlight==1 and d.supplies.flashlight==8,"legacy unissued resident receives one")
		d.day=6
		N.draw(fresh,1,Source,"fill")
		check(N.source(d,Source).remaining==7 and N.valid(d),"water refreshes even after shop deliveries end")
		d.nutrition_profiles[host].drawn_sources=[Source,Source]
		check(not N.valid(d),"duplicate claim is still invalid")
	else: check(false,"daily kit save and reload: "+fresh.error)
	print("DAILY_KIT checks=",checks," failures=",failures)
	quit(1 if failures else 0)
