extends SceneTree
## Real physics rays and inventory commands; no server, saves or rendered map.
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Layout=preload("res://scripts/hud_layout.gd")
const Inventory=preload("res://scripts/inventory.gd")

class Shift extends Node:
	var phase="playing"
	var authority=true
	var enabled=true
	var active=false
	var players={}
	var public={}
	var notices=[]
	var state={"elapsed":1.0,"team_fuses":2,"case_carrier":0,"tapes":["tape_3","tape_1"]}
	var rescue=null
	var receipts=[]
	var saved=[]
	var campaign:
		get: return self
	var game:
		get: return self
	var subway:
		get: return self
	var vitals:
		get: return self
	var facility_story:
		get: return self
	func notify_player(id,text,_duration): notices.append([id,text])
	func frozen(): return false
	func target(_p): return rescue
	func checkpoint():
		saved.append([players[1].inventory.snapshot(),players[2].inventory.snapshot(),state.case_carrier])
	func introduce_items(id,entries):
		receipts.append([id,entries[0].flow,entries[0].key])

class Employee extends CharacterBody3D:
	var game
	var peer_id=0
	var name_tag="周岚"
	var inventory=preload("res://scripts/inventory.gd").new()
	var camera=Node3D.new()
	var local=false
	var downed=false
	var lost=false
	var hidden=false
	var captured=false
	var traversing=false
	var monitor=false
	var revive_target=0
	var crouching=false
	var death_until=0.
	var yaw=0.
	var pitch=0.

var shift=Shift.new()
var p
var q
var failed=0
var checks=0

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func body(id: int,at: Vector3):
	var b=Employee.new()
	b.peer_id=id; b.game=shift; b.position=at; b.collision_layer=2
	b.add_child(b.camera); b.camera.position.y=1.64
	var hit=CollisionShape3D.new(); hit.shape=BoxShape3D.new()
	hit.shape.size=Vector3(.56,1.86,.56); hit.position.y=.93; b.add_child(hit)
	shift.add_child(b); shift.players[id]=b
	return b

func reject(label: String):
	var empty=Physical.facility_give_target(p,"fuse")==0
	p.inventory.handle(p,"inventory_give","fuse")
	check(empty and p.inventory.counts.fuse==2 and shift.receipts.is_empty() and shift.saved.is_empty(),label)

func _initialize(): run.call_deferred()

func run():
	root.add_child(shift)
	p=body(1,Vector3.ZERO); q=body(2,Vector3(0,0,-1.8))
	p.local=true
	var closer=body(3,Vector3(.72,0,-.65))
	var wall=body(4,Vector3(0,0,-.9)); wall.collision_layer=1; shift.players.erase(4)
	p.inventory.counts.fuse=2; p.inventory.equipped="fuse"; q.inventory.counts.fuse=0
	await physics_frame
	await physics_frame
	reject("a wall beats both employees")
	wall.position.x=5; q.position.z=-3.1
	await physics_frame
	reject("beyond reach, never auto-give to a closer bystander")
	q.position.z=-1.8
	await physics_frame
	p.inventory.equipped="none"; reject("a stowed stack cannot be handed off")
	p.inventory.equipped="fuse"; p.inventory.bag_open=true; reject("open bag")
	p.inventory.bag_open=false; p.inventory.action_until=1.2; reject("hand still busy")
	p.inventory.action_until=0.; shift.rescue=closer; reject("revival has priority")
	shift.rescue=null; q.downed=true; reject("recipient down")
	q.downed=false; q.inventory.counts.fuse=2; reject("full receiver")
	q.inventory.counts.fuse=0; shift.active=true; reject("home uses its own transfer rules")
	shift.active=false; shift.authority=false
	check(Physical.facility_give_target(p,"fuse")==2 and Layout.handoff_verb(p,q)=="把保险丝递给周岚","client prompt names the aimed colleague and actual item")
	check(not Physical.facility_give(p,"fuse") and shift.receipts.is_empty(),"client cannot commit a transfer")
	shift.authority=true; p.local=false
	# The client saw employee 2. Before the host handles E, employee 3
	# steps in front. Neither a stale target nor bad syntax can retarget.
	closer.position.x=0
	await physics_frame
	check(Physical.facility_give_target(p,"fuse")==3,"the bystander is now directly in the host ray")
	for stale in ["fuse:2","fuse:0","fuse:","fuse:3:2","fuse:3x"]:
		p.inventory.handle(p,"inventory_give",stale)
	check(p.inventory.counts.fuse==2 and q.inventory.amount("fuse",q)==0 and closer.inventory.amount("fuse",closer)==0 and shift.saved.is_empty() and shift.receipts.is_empty() and shift.notices.size()==1,"moving across the reticle never redirects the selected item")
	closer.position.x=.72
	await physics_frame
	q.inventory.counts.fuse=2
	p.inventory.handle(p,"inventory_give","fuse:2")
	check(p.inventory.counts.fuse==2 and q.inventory.counts.fuse==2 and shift.receipts.is_empty() and shift.notices.size()==2,"a targeted handoff still checks receiver capacity on the host")
	q.inventory.counts.fuse=0
	p.inventory.handle(p,"inventory_give","fuse:2")
	check(p.inventory.counts.fuse==1 and q.inventory.counts.fuse==1 and shift.state.team_fuses==2,"remote ray conserves fuse count")
	check(shift.receipts==[[1,"give","fuse"],[2,"receive","fuse"]] and shift.saved.size()==1,"one bidirectional receipt and one checkpoint")
	p.inventory.handle(p,"inventory_give","fuse:2")
	check(shift.receipts.size()==2 and shift.saved.size()==1,"repeated E cannot issue a stale receipt")

	shift.state.elapsed+=1.
	p.inventory.tape_ids=shift.state.tapes.duplicate(); p.inventory.equipped="tapes"
	check(Physical.facility_give_target(p,"tapes")==2 and "录音 04" in Layout.handoff_verb(p,q),"prompt identifies the outgoing original")
	p.inventory.handle(p,"inventory_give","tapes")
	var restored=Inventory.new()
	restored.restore(shift.saved.back()[1],shift.state.elapsed)
	check(shift.saved.back()[0].tape_ids==["tape_1"] and restored.tape_ids==["tape_3"] and shift.state.tapes==["tape_3","tape_1"],"first original changes hands; both saved inventories and shared evidence agree")
	shift.state.elapsed+=1.; p.inventory.equipped="case"
	check(Physical.facility_give_target(p,"case")==0,"non-holder cannot pass the unique case")
	shift.state.case_carrier=1
	p.inventory.handle(p,"inventory_give","case")
	check(shift.saved.back()[2]==2 and shift.state.case_handoffs==1 and shift.state.case_last_owner==2,"case ownership and handoff count commit together")
	shift.state.elapsed+=1.; p.inventory.equipped="flashlight"
	check(Physical.facility_give_target(p,"flashlight")==0,"personal equipment does not claim E")
	shift.queue_free()
	await process_frame
	print("QA_FACILITY_HANDOFF ",checks," checks; ",failed," failures")
	quit(0 if failed==0 else 1)
