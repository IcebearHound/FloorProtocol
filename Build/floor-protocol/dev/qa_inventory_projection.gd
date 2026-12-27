extends SceneTree
## The equipped-item query and the full grid must agree on the same live
## snapshot, including transfers that occur before the next rendered frame.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Inventory=preload("res://scripts/inventory.gd")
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

func _initialize():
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
