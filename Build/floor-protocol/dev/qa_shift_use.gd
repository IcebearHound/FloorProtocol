extends SceneTree
## No scene, network or input. Read the same player before and after each
## threshold, first with a real inventory and then with the HUD's data rows.
const Use=preload("res://scripts/shift_use.gd")
const Inventory=preload("res://scripts/inventory.gd")
var checks=0
var failures=0

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _initialize():
	var s={"elapsed":20.,"noise_at":0.,"noise_active":false,"case_carrier":0}
	var bag=Inventory.new()
	bag.counts.merge({"battery":1,"aid":1,"lure":1,"detector":1},true)
	var p={"game":{"state":s,"campaign":null},"peer_id":7,"inventory":bag,"supplies":bag.counts,
		"role":2,"battery":85.,"exposure":9.99,"tool_charges":1,"detector":true,"emf_until":0.,"flashlight":true}
	var before=bag.snapshot()
	check(Use.verb(p,"battery")=="换电池","85 percent can still use a spare")
	p.battery=85.01
	check(Use.verb(p,"battery").is_empty() and Use.verb(p,"tool")=="补电","spare and role tool have different thresholds")
	p.battery=100.
	check(Use.verb(p,"tool").is_empty() and bag.available("tool",p),"full terminal does not remove the physical tool")
	p.role=1
	check(Use.verb(p,"tool")=="驱散","security carries a flash, not a charger")
	p.tool_charges=0
	check(Use.verb(p,"tool").is_empty(),"spent flash")
	check(Use.verb(p,"aid").is_empty(),"do not use the last pack on a stable identity")
	p.exposure=10.
	check(Use.verb(p,"aid")=="急救","aid threshold is inclusive")
	s.noise_at=23.
	check(Use.verb(p,"lure").is_empty(),"shared channel armed")
	s.noise_at=0.; s.noise_active=true
	check(Use.verb(p,"lure").is_empty(),"shared channel playing")
	s.noise_active=false
	check(Use.verb(p,"lure")=="放诱饵","channel clear")
	p.battery=0.
	check(Use.verb(p,"terminal").is_empty() and Use.verb(p,"detector").is_empty(),"empty terminal")
	p.battery=4.99
	check(Use.verb(p,"terminal")=="看监控" and Use.verb(p,"detector").is_empty(),"monitor still works below scan cost")
	p.battery=5.; p.emf_until=.01
	check(Use.verb(p,"detector").is_empty(),"scan cooldown")
	p.emf_until=0.
	check(Use.verb(p,"detector")=="扫描","exact scan cost")
	p.detector=false
	check(Use.verb(p,"detector").is_empty(),"unissued detector")
	check(Use.verb(p,"flashlight")=="关灯" and Use.verb(p,"badge")=="出示","issued equipment")
	p.flashlight=false
	check(Use.verb(p,"flashlight")=="开灯","same torch switches back on")
	s.case_carrier=p.peer_id
	check(Use.verb(p,"flashlight").is_empty(),"case carrier cannot toggle a torch")
	s.case_carrier=0
	check(bag.snapshot()==before,"reading action labels never spends, equips or rewrites the bag")
	bag.equipped="aid"
	check(Use.verb(p,"flashlight").is_empty(),"equip before toggling over another held item")
	bag.begin(p,"battery"); bag.bag_open=true
	check(Use.verb(p,"lure").is_empty(),"opening the bag cannot skip a live action")
	s.elapsed=bag.action_until
	check(Use.verb(p,"lure")=="放诱饵","cooldown expires without reselection")
	bag.begin(p,"bag")
	check(Use.verb(p,"aid")=="急救","opening the bag alone does not block use")
	bag.counts.aid=0; bag.counts.terminal=0; bag.counts.badge=0
	check(Use.verb(p,"aid").is_empty() and Use.verb(p,"terminal").is_empty() and Use.verb(p,"badge").is_empty(),"missing stock and dropped devices")
	p.inventory={"equipped":"battery","action_until":s.elapsed+.5,"action":"equip"}
	check(Use.verb(p,"battery").is_empty(),"equipping from a HUD row")
	s.elapsed+=.5
	check(Use.verb(p,"battery")=="换电池","HUD row settles")
	for key in ["fuse","case","none"]: check(Use.verb(p,key).is_empty(),"no generic use for "+key)
	print("SHIFT_USE checks=",checks," failures=",failures)
	quit(int(failures>0))
