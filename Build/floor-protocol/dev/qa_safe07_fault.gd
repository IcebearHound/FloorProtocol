extends SceneTree
## Deterministic presentation edges, without a save or an audio device.
const Signs=preload("res://scripts/campaign/safe07_signs.gd")
const Fault=preload("res://scripts/campaign/safe07_fault.gd")
const Display=preload("res://scripts/campaign/section_display.gd")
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
var state={"terraced":true,"elapsed":0.,"intake_arrival":{},"power_done":false}
var fault
var display=Display.new()

func expect(pass_test: bool,label: String):
	if not pass_test:
		failures+=1
		push_error(label)

func attach():
	display.reset_supply()
	fault=Fault.new(); shift.add_child(fault)
	fault.install({"game":shift})

func show_at(age):
	state.elapsed=7.+age
	display.supply(state)
	fault.follow(state,age)

func _initialize(): run.call_deferred()

func printed_faces():
	# The two sides of a sign may share a sheet, never a mirrored arrow.
	var seen={}
	for sheet in Signs.CATALOGUE:
		var atlas=load(Signs.Press.STOCK%sheet)
		if not atlas is Texture2D:
			expect(false,"missing enamel "+sheet)
			continue
		var bounds=Rect2i(Vector2i.ZERO,Vector2i(atlas.get_size()))
		var clips=[]
		for key in Signs.CATALOGUE[sheet]:
			var spec=Signs.stock[key]
			var rect: Rect2i=spec[1]
			expect(not seen.has(key) and spec[0]==sheet and bounds.encloses(rect) and rect.has_area() and not clips.any(func(other):return rect.intersects(other)),"own printed face "+key)
			clips.append(rect)
			seen[key]=true
	var size=Vector2(2.14,.32)
	var front=Signs.place(shift.get_node("Floor07"),Vector3.ZERO,size,"←西寝室",Basis.IDENTITY,.5).material_override
	var back=Signs.place(shift.get_node("Floor07"),Vector3.ZERO,size,"西寝室→",Basis(Vector3.UP,PI),.3).material_override
	expect(front.albedo_texture==back.albedo_texture and front.uv1_offset!=back.uv1_offset and back.uv1_scale.x>0.,"two different plates for opposite approaches")
	return [front,back]

func run():
	preload("res://scripts/sound.gd").ensure_buses()
	root.add_child(shift); shift.add_child(shift.local_player)
	var floor_root=Node3D.new(); floor_root.name="Floor07"; shift.add_child(floor_root)
	display.normal_air=Environment.new()
	display.air=display.normal_air.duplicate()
	display.lamps=shift.fixtures
	for at in [Vector3(0,2.8,16),Vector3(23,2.8,-16)]:
		shift.fixtures.append({"pos":at,"color":Color.WHITE,"room":shift.at(at).id,"well":false,
			"cut":at.distance_to(Fault.LIFT)*.005,"pickup":at.distance_to(shift.targets.power.position)*.032,
			"reserve":Display.reserve("tube",true,0)})
	var signs=printed_faces()
	var hall=shift.fixtures[0]; var plant=shift.fixtures[1]
	attach()
	display.supply(state)
	fault.follow(state,-100.)
	expect(hall.feeder==1. and Fault.on_grid(state) and Fault.quiet(state),"ride remains fully lit without fuse guidance")
	state.intake_arrival.trip_at=7.
	show_at(-.02)
	expect(shift.cues.is_empty() and hall.feeder==1. and Fault.on_grid(state),"no advance trip")
	expect(not Fault.on_grid({"elapsed":7.,"intake_arrival":{"trip_at":7.}}),"the utility interlock releases at the trip itself")
	expect(not Fault.on_grid({"elapsed":0.,"intake_arrival":{"trip_at":7.},"power_done":true}),"restored reserve never becomes utility power")
	show_at(.22); show_at(.22); show_at(.07); show_at(.26)
	expect(shift.cues.size()==1 and shift.cues[0][0]=="safe07_trip" and hall.feeder<.04,"one cut, including duplicate and out-of-order snapshots")
	expect(signs[0].emission_energy_multiplier==0. and signs[1].emission_energy_multiplier==0.,"dark enamel still reflects light")
	show_at(.93); show_at(1.21)
	expect(shift.moves==["hurt","crouch_idle"] and shift.cues.size()==4,"clerk takes cover; the first two zones sound")
	expect(hall.feeder>.09 and hall.feeder<.13 and fault.beacons[0].spill.light_energy>1.,"dim emergency supply and illuminated sounder")
	show_at(3.62)
	expect(is_equal_approx(signs[0].emission_energy_multiplier,.145),"emergency strip lights the plate at 29 percent")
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
	expect(is_equal_approx(signs[0].emission_energy_multiplier,.5) and is_equal_approx(signs[1].emission_energy_multiplier,.3),"independent plate exposure restored")
	expect(hall.feeder==1. and hall.backup_tint==hall.color,"removing the incident does not alter restored lighting")
	shift.cues.clear(); attach()
	show_at(13.5)
	expect(hall.feeder==1. and not Fault.on_grid(state) and shift.cues.is_empty(),"powered checkpoint does not replay the contactor")
	fault.free(); attach()
	state.power_done=false; show_at(6.); show_at(9.)
	expect(shift.cues.is_empty(),"mid-incident checkpoint does not replay elapsed cues")
	fault.free(); attach()
	state.erase("intake_arrival"); show_at(-3.); show_at(.02); show_at(1.2)
	expect(not Fault.on_grid(state) and not Fault.quiet(state) and shift.cues.is_empty() and is_equal_approx(hall.feeder,hall.reserve),"direct and legacy entry use battery light without replaying the incident")
	shift.free()
	print("SAFE07_FAULT failures=",failures)
	quit(1 if failures else 0)
