extends SceneTree
## Deterministic presentation edges, without a save or an audio device.
const Fault=preload("res://scripts/campaign/safe07_fault.gd")
const Hearing=preload("res://scripts/nearby_sounds.gd")

class Floor extends Node3D:
	var fixtures=[]
	var targets={"power":{"position":Vector3(24.5,1.4,-16.)}}
	var local_player=Node3D.new()
	var world:
		get: return self
	var layout:
		get: return self
	var reception_npc:
		get: return self
	var sound:
		get: return self
	var dialogue_active=false
	var moves=[]
	var cues=[]
	var spatial_pool=[true]
	var samples={}
	func at(pos): return {"id":"elevator" if pos.z>11 else "power"}
	func spatial(key,pos,_gain): cues.append([key,pos])
	func mark_spatial_cue(key,pos,_gain): cues.append([key,pos])
	func play_action(key,_duration): moves.append(key)

var failures=0
var shift=Floor.new()
var state={"elapsed":0.,"intake_arrival":{},"power_done":false}
var fault

func expect(pass_test: bool,label: String):
	if not pass_test:
		failures+=1
		push_error(label)

func attach():
	fault=Fault.new(); shift.add_child(fault)
	fault.install({"game":shift})

func show_at(age):
	state.elapsed=7.+age
	fault.follow(state,age)

func _initialize(): run.call_deferred()

func run():
	preload("res://scripts/sound.gd").ensure_buses()
	root.add_child(shift); shift.add_child(shift.local_player)
	for at in [Vector3(0,2.8,16),Vector3(23,2.8,-16)]:
		shift.fixtures.append({"pos":at,"color":Color.WHITE})
	var hall=shift.fixtures[0]; var plant=shift.fixtures[1]
	attach()
	fault.follow(state,-100.)
	expect(hall.feeder==1. and Fault.on_grid(state) and Fault.quiet(state),"ride remains fully lit without fuse guidance")
	state.intake_arrival.trip_at=7.
	show_at(-.02)
	expect(shift.cues.is_empty() and hall.feeder==1. and Fault.on_grid(state),"no advance trip")
	expect(not Fault.on_grid({"elapsed":7.,"intake_arrival":{"trip_at":7.}}),"the utility interlock releases at the trip itself")
	expect(not Fault.on_grid({"elapsed":0.,"intake_arrival":{"trip_at":7.},"power_done":true}),"restored reserve never becomes utility power")
	show_at(.22); show_at(.22); show_at(.07); show_at(.26)
	expect(shift.cues.size()==1 and shift.cues[0][0]=="safe07_trip" and hall.feeder<.04,"one cut, including duplicate and out-of-order snapshots")
	show_at(.93); show_at(1.21)
	expect(shift.moves==["hurt","crouch_idle"] and shift.cues.size()==4,"clerk takes cover; the first two zones sound")
	expect(hall.feeder>.15 and hall.feeder<.3 and fault.beacons[0].spill.light_energy>1.,"dim emergency supply and illuminated sounder")
	show_at(3.62)
	expect(shift.cues.back()==["safe07_horn",Fault.DOOR] and fault.beacons[1].spill.light_energy>1.,"the second horn comes from the way out")
	show_at(5.18); show_at(5.69)
	expect(shift.cues.back()==["safe07_radio",Fault.DOOR] and fault.intercom.active and fault.intercom.duration()>2. and fault.heard_until>8.,"the duty desk calls through the door grille after the horns")
	show_at(9.92)
	expect(not Fault.on_grid(state) and Fault.quiet(state) and shift.moves.back()=="interact","repairs possible while route card is still quiet")
	show_at(10.05)
	expect(not Fault.quiet(state) and hall.feeder<.7,"briefing released on the incident clock")
	for key in ["safe07_trip","safe07_horn","safe07_close"]:
		var stream=shift.samples[key]
		var peak=0
		var data=stream.data
		for i in range(0,data.size(),2): peak=maxi(peak,absi(data.decode_s16(i)))
		expect(stream.get_length()>.7 and stream.get_length()<2. and peak>12000 and peak<31100 and Hearing.kind(key)>=0,"bounded, audible sample and hearing cue "+key)
	state.power_done=true
	show_at(10.15); show_at(10.64)
	expect(plant.feeder>.88 and hall.feeder<.7,"the distribution room picks up before the hall")
	show_at(13.5)
	expect(hall.feeder==1. and fault.beacons[0].spill.light_energy==0.,"mains restored and alarms off")
	fault.free()
	expect(not hall.has("feeder") and not hall.has("backup_tint"),"independent shift keeps its fixture defaults")
	shift.cues.clear(); attach()
	show_at(13.5)
	expect(hall.feeder==1. and not Fault.on_grid(state) and shift.cues.is_empty(),"powered checkpoint does not replay the contactor")
	fault.free(); attach()
	state.power_done=false; show_at(6.); show_at(9.)
	expect(shift.cues.is_empty(),"mid-incident checkpoint does not replay elapsed cues")
	fault.free(); attach()
	state.erase("intake_arrival"); show_at(-3.); show_at(.02); show_at(1.2)
	expect(not Fault.on_grid(state) and not Fault.quiet(state) and shift.cues.is_empty() and hall.feeder>.5,"direct and legacy entry have no false emergency sequence")
	shift.free()
	print("SAFE07_FAULT failures=",failures)
	quit(1 if failures else 0)
