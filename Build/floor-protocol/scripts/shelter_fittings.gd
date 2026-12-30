extends "res://scripts/campaign/field_hardware.gd"
## The louvres, hinges and pull are part of the authored leaves; only
## the inset pilot and inside latch respond to the occupant and search.
const MARKS={"hide_supply":"01","hide_archive":"02","hide_medical":"03","hide_office":"04","hide_pump":"05"}
const IDLE=Color("9eccff")
const BUSY=Color("ff9146")
const ALERT=Color("ff6240")
var lamp: StandardMaterial3D
var handle: Node3D
var pilot: OmniLight3D
var tint=IDLE

func build(rig):
	for leaf in rig.leaves:
		var plate_at=Vector3(-leaf.side*.249,2.042,.037)
		if leaf.side<0:
			var n=int(MARKS[rig.key])-1
			preload("res://scripts/campaign/safe07_print.gd").number(leaf.node,plate_at,Vector2(.124,.058),n)
			continue
		lamp=lit(plate(leaf.node,plate_at,Vector3(.127,.025,.006),IDLE),IDLE)
		lamp.emission_energy_multiplier=1.9
		var axis=Vector3(-.405,.657,-.036)
		handle=mount(leaf.node,axis)
		plate(handle,Vector3(0,.039,0),Vector3(.029,.134,.018),TRIM)
		plate(handle,Vector3(0,.092,-.017),Vector3(.023,.031,.037),INK)
		pilot=light(leaf.node,Vector3(-.175,1.864,-.213),BUSY,0.,.71)

func sync(occupied: bool,check: Dictionary,now: float):
	if not is_instance_valid(handle): return
	var stage=check.get("stage","")
	var next=BUSY if occupied else IDLE
	if stage=="opening": next=ALERT
	if tint!=next:
		tint=next; lamp.emission=next; lamp.albedo_color=next; pilot.light_color=next
	handle.rotation.z=-.9+.18*sin(now*35.) if stage=="opening" else -.15 if occupied else 0.
	pilot.light_energy=(.38+.18*sin(now*16.)) if stage=="opening" else .14 if occupied else 0.
