extends SceneTree
## The equipped-item query and the full grid must agree on the same live
## snapshot, including transfers that occur before the next rendered frame.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Inventory=preload("res://scripts/inventory.gd")
class Resident extends RefCounted:
	var inventory=Inventory.new()

class Chapter:
	extends RefCounted
	var active=true
	var public={}

var chapter=Chapter.new()
var inventory=Inventory.new()
var failures=0
var checks=0

func check(ok: bool,title: String):
	checks+=1
	if ok: return
	failures+=1
	print("FAIL ",title)

func compare(peer: int,expected: Dictionary,title: String):
	var actor={"peer_id":peer,"game":{"campaign":chapter}}
	var before=chapter.public.duplicate(true)
	var grid=Catalog.contents(chapter.public,peer)
	if grid!=expected or grid.keys()!=expected.keys(): print("INVENTORY ",title,": ",grid," vs ",expected)
	check(grid==expected and grid.keys()==expected.keys(),title+" contents and slot order")
	for key in ["flashlight","repair_pliers","none","radio","parcel","water_cargo","well_bypass","spiderbot","dirty_laundry","npc_101_key"]:
		check(inventory.amount(key,actor)==int(expected.get(key,0)),title+" count: "+key)
	grid.clear()
	check(before==chapter.public,title+" leaves inventory and story state alone")

func starter_rations():
	var model=preload("res://scripts/campaign/campaign_state.gd").new()
	model.save_path="user://qa-starter-rations.json"
	model.begin_five_day(1703)
	var host="a".repeat(64); var guest="b".repeat(64)
	var c={"game":{"authority":true},"model":model,"member_tokens":{1:host}}
	Catalog.Physical.reconcile(c)
	var initial=Catalog.contents(model.public_view(),1)
	check(initial.water==8 and initial.food==7,"solo keeps household stock plus personal rations")
	c.member_tokens[2]=guest
	Catalog.Physical.reconcile(c,2)
	var kit=Catalog.contents(model.public_view(),2)
	check(kit.water==2 and kit.food==2 and Catalog.contents(model.data,1)==initial,"late guest gets a separate kit")
	check(model.data.supplies.water==10 and model.data.supplies.food==9,"both kits counted in team stock")
	check(model.spend_from("water",2,guest) and model.spend_from("food",2,guest),"guest can exhaust both stacks")
	check(model.save_game() and model.load_game(),"save and reload empty stacks")
	c.member_tokens={1:host,3:guest}
	Catalog.Physical.reconcile(c,3)
	kit=Catalog.contents(model.public_view(),3)
	check(not kit.has("water") and not kit.has("food") and Catalog.contents(model.data,1)==initial,"new peer ID cannot refill spent rations")
	model.restore_checkpoint()
	Catalog.Physical.reconcile(c)
	check(model.data.supplies.water==10 and model.data.supplies.food==9,"opening checkpoint restores one kit per resident")
	model.restore_checkpoint()
	model.data.five_day.erase("starter_rations")
	Catalog.Physical.reconcile(c)
	check(model.data.supplies.water==6 and model.data.supplies.food==5,"legacy campaign keeps its original stock")

	# A cell replacement can finish on a different actor's tick. Neither
	# shared stock nor the initiating peer identifies the empty hand.
	var a=Resident.new(); var b=Resident.new()
	c.active=true; c.game.players={1:a,3:b}
	var bags=model.data.physical_items.bags
	bags[host].battery=1; bags[guest].battery=2; model.data.supplies.battery=3
	a.inventory.equipped="battery"; b.inventory.equipped="battery"
	model.data.members={guest:{"personal_inventory":b.inventory.snapshot()}}
	for remaining in [1,0]:
		check(model.spend_from("battery",1,guest),"device spends the operator's battery")
		Catalog.Physical.reconcile(c,1)
		var expected="battery" if remaining else "none"
		check(b.inventory.equipped==expected and model.data.members[guest].personal_inventory.equipped==expected,"live and saved hands follow only the personal stack: "+str(remaining))
		check(a.inventory.equipped=="battery" and model.data.supplies.battery==remaining+1,"teammate and aggregate survive a guest debit")
	model.data.supplies.battery+=1; Catalog.Physical.reconcile(c,3)
	check(bags[guest].battery==1 and b.inventory.equipped=="none","replacement stock never equips itself")
	b.inventory.equipped="well_bypass"; Catalog.Physical.reconcile(c)
	check(b.inventory.equipped=="well_bypass","a story module outside the bag retains its hand")
	c.active=false; b.inventory.equipped="aid"; bags[guest].aid=0
	Catalog.Physical.reconcile(c,1)
	check(b.inventory.equipped=="aid","inactive chapter cannot clear facility supplies")

func _initialize():
	starter_rations()
	var view={"supplies":{"flashlight":2.0,"food":3},"flags":{"radio_location":"packed","npc_101_key":true},
		"house_flags":{"HouseB":{"radio_location":"packed"}},"neighbor_jobs":{"laundry":{"completed":[1]}},
		"cargo":{"item":"civic:box","holder":1},"five_day":{"world":{}}}
	chapter.public=view
	compare(1,{"flashlight":2,"food":3,&"dirty_laundry":1,&"radio":2,"npc_101_key":1,"parcel":1},"shared inventory")
	var first="a".repeat(64); var second="b".repeat(64)
	var a={"repair_pliers":1.0,"flashlight":0}
	var b={"flashlight":2.0,"radio":1,"npc_101_key":1}
	view.physical_items={"members":{"1":first,"2":second},"bags":{first:a,second:b}}
	compare(1,{"parcel":1,"repair_pliers":1},"carried cargo comes before the personal bag")
	compare(2,{"flashlight":2,"radio":1,"npc_101_key":1},"teammate only sees their own gear")
	compare(3,{},"an unassigned peer gets no shared stock")
	view.supplies.parcel=1
	a.repair_pliers=0; a.flashlight=1; b.flashlight=1
	compare(1,{"flashlight":1},"shared supply reserved for the holder after a transfer")
	view.physical_items.members["1"]=second
	view.five_day.world={"well_lift":{"owner":1},"well_repair":{"selected":2},"cargo":{"holder":1,"item":"water"}}
	view.spiderbot={"owned":true,"packed":true,"inventory_holder":second}
	compare(1,{"flashlight":1,"radio":1,"npc_101_key":1,&"spiderbot":1,"water_cargo":1,&"well_bypass":1},"reconnected peer gets story items too")
	print("INVENTORY_PROJECTION ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
