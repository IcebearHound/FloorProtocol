extends RefCounted
## Near-field parts. The collision and these pieces both use the host's
## metres and seconds; a spectator never starts a private hazard timer.
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Capsize=Trial.Capsize
const Signals=Trial.Signals
const Light=preload("res://scripts/campaign/night_gallery.gd")
var arms=[]
var carts=[]
var bells=[]
var seals=[]
var lights=[]
var waves=[]
var guides=[]
var stage: Node3D
var moving: Node3D
var ready: MeshInstance3D
var danger: MeshInstance3D
var warning: OmniLight3D

func build(s,room: Dictionary):
	stage=s.root
	match room.kind:
		"ward":
			for d in Signals.ROUNDS:
				for side in [-1,1]:
					var arm=s.piece("lift_arm",stage,Vector3(1.176*side,0,-d-Signals.ROUND_GATE))
					arm.scale.x=.495
					arms.append(arm)
			for i in Signals.BEDS:
				var trolley=s.piece("crash_cart",stage)
				trolley.rotation.y=PI
				trolley.scale.x=1.493
				carts.append(trolley)
			ready=Light.projection(stage,Vector3.ZERO,Vector2(2.16,14.3),0,Light.COLD)
			danger=Light.projection(stage,Vector3.ZERO,Vector2(2.458,14.3),1,Light.RED)
			moving=s.bays("pilot_lane",stage,5,0.,2.53)
			warning=s.light(stage,Vector3.ZERO,Light.RED,1.,4.762)
			lights.append(s.light(stage,Vector3.ZERO,Light.COLD,2.24,4.96))
		"kiln":
			for i in Trial.COVERS.size():
				var x=Trial.shade(room,i)
				var z=-Trial.COVERS[i]
				var bell=s.piece("requiem",stage,Vector3(x,3.083,z+.373),.509)
				bells.append(bell)
				var at=Vector3(x,.039,z)
				guides.append(Light.projection(stage,at,Vector2(2.313,2.412),2,Light.GOLD))
				lights.append(s.light(stage,Vector3(x,1.822,z+.724),Light.GOLD,1.1,3.272))
				seals.append(s.piece("pilot_bell",stage,at,1.128))
			for i in 2:
				var front=Light.projection(stage,Vector3.ZERO,Vector2(14.7,8.94),3,Color("ff6b21" if i==0 else "ffc65e"))
				waves.append(front)
				s.light(front,Vector3(0,-.54,.41),Color("ff6323"),4.697,6.57)
				Light.Masks.drift(front,Vector3(0,0,.024),Vector3(9.1,5.63,1.72),163,Color("ffb653c8"),.711,.024,5.8)
		"claim":
			var at=Vector3(Signals.PRESS.x,.037,-Signals.PRESS.y)
			moving=s.piece("claim_jaws",stage,at)
			ready=Light.projection(stage,at,Vector2.ONE*1.786,2,Light.GOLD)
			danger=Light.projection(stage,at,Vector2.ONE*Signals.PRESS_RADIUS*2.142,2,Light.RED)
			warning=s.light(stage,at+Vector3.UP*1.303,Light.GOLD,1.7,4.733)
			seals.append(s.piece("pilot_case",stage,at,1.176))
			s.light(moving,Vector3(-.926,-.318,1.48),Color("ff9942"),1.592,4.81)
		"veil":
			moving=s.bays("pilot_bow",stage,8,-1.527,3.014)
			moving.position.y=.021
			danger=Light.projection(stage,Vector3.ZERO,Vector2(4.173,3.66),1,Light.RED)
			ready=Light.projection(stage,Vector3.ZERO,Vector2.ONE*1.833,2,Light.GOLD)
		"hooks":
			var free=Capsize.escape_lane(room,Trial.gap(room,2))
			for x in Trial.LANES:
				if x==free: continue
				var claw=s.piece("crane_hand",stage,Vector3(x,3.144,-Capsize.LAST_RACK),4.311)
				claw.rotation.y=.268*signf(x)
				arms.append(claw)
			moving=s.piece("pilot_lane",stage,Vector3(free,.018,-Capsize.LAST_RACK+.81))
			ready=Light.projection(stage,Vector3(free,.037,-Capsize.LAST_RACK+.13),Vector2(1.133,3.09),0,Light.COLD)
			warning=s.light(stage,Vector3(free,.824,-Capsize.LAST_RACK),Light.COLD,1.82,3.634)
		"flood":
			# The caustic is projected straight onto the water. A second
			# copy would disappear behind it when the tide is on the roof.
			ready=Light.projection(stage,Vector3.ZERO,Vector2(1.647,6.273),0,Light.COLD)
			danger=Light.projection(stage,Vector3.ZERO,Vector2(1.717,5.69),1,Light.RED)
			ready.material_override.render_priority=1
			danger.material_override.render_priority=1
			warning=s.light(stage,Vector3.ZERO,Light.COLD,1.867,4.197)
		"switch":
			for side in [-1,1]:
				var arm=s.piece("lift_arm",stage,Vector3(Signals.TRACK*side,0,-Signals.SIGNAL_GATE))
				arm.scale.x=.678
				arms.append(arm)
				guides.append(Light.projection(stage,Vector3.ZERO,Vector2(3.38,26.87),1,Light.RED))
			ready=Light.projection(stage,Vector3.ZERO,Vector2(2.803,26.87),0,Light.COLD)
			moving=s.bays("pilot_lane",stage,9,-1.453,2.556)
			warning=s.light(stage,Vector3.ZERO,Light.COLD,2.67,4.173)

func animate(row: Dictionary,r: Dictionary,t: float,tide: MeshInstance3D):
	match r.kind:
		"ward": rounds(r,t)
		"kiln": foundry(r,t)
		"claim": stamp(r,t)
		"switch": track(row,r,t)
		"veil":
			var age=Signals.lantern(r)
			var bow=smoothstep(Signals.BELL,Signals.STILL,age)
			var low=row.pitch<=Signals.BOW
			ready.visible=age>Signals.BELL
			ready.position=Vector3(row.x,.051,-row.d-.974)
			Light.cue(ready,t,1.28 if low else .78,bow)
			danger.position=Vector3(0,.045,-Signals.procession(r))
			Light.cue(danger,t,bow*.94)
		"hooks":
			var final=r.get("act","") in ["fall","flight"]
			var grab=1. if r.get("act","")=="flight" else smoothstep(.28,Capsize.TURN,r.beat) if final else 0.
			for i in arms.size():
				arms[i].position.y=6.748-3.584*grab+.128*sin(t*4.82+2.*i)
				arms[i].rotation.x=-.233*grab
			moving.visible=final
			ready.visible=final
			warning.visible=final
			Light.cue(ready,t,1.214)
		"flood":
			var last=Capsize.breaking(r)
			var aim=Capsize.charging(r) and Capsize.rush(r)<1.
			ready.visible=last and aim
			warning.visible=ready.visible
			danger.visible=aim
			if not aim: return
			var h=tide.position.y+.023*(1.-2.*Capsize.from_roof(r))
			ready.position=Vector3(-signf(r.x)*1.156,h,-r.d-.64)
			warning.position=ready.position+Vector3.UP*.773
			danger.position=Vector3(r.x,h,-r.d+(.946 if r.marks==1 else -.946))
			danger.scale.x=1.399 if last else 1.
			Light.cue(ready,t,1.27)
			Light.cue(danger,-t if r.marks==1 else t,.651+.609*smoothstep(0.,Capsize.wind(r),r.beat))

func rounds(r: Dictionary,t: float):
	var active=r.marks<Signals.ROUNDS.size() and r.round_time>=Signals.LOOK
	var side=Signals.round_side(r)
	var dt=r.round_time-Signals.LOOK
	var rush=dt-Signals.SIREN
	for i in arms.size():
		var index=i>>1
		var up=1. if index<r.marks else 0.
		if active and index==r.marks:
			# The first half lifts to admit the steel beds, not to let
			# anyone through. The second follows the last pair of wheels.
			up=smoothstep(.14,.71,dt) if (i%2)*2-1==side else smoothstep(Signals.RUSH-.25,Signals.RUSH,rush)
		arms[i].position.y=3.811*up
	var clear=r.marks==Signals.ROUNDS.size()
	for item in [ready,moving,lights[0]]: item.visible=active or clear
	danger.visible=active
	warning.visible=active
	for cart in carts: cart.visible=active
	# Retreating eyes cannot see the doorway. Keep a centreline in
	# front of the patient until the passenger has backed all the way out.
	if clear:
		var end=Trial.LENGTH["ward"]
		moving.position=Vector3(0,.034,-end+10.59)
		ready.position=Vector3(0,.039,-end+7.)
		ready.scale.x=.92
		lights[0].position=Vector3(0,.976,-end+3.81)
		Light.cue(ready,t,1.19)
		return
	if not active: return
	var d=Signals.ROUNDS[int(r.marks)]
	# The passenger is facing the patient, walking backwards. Keep the
	# first three arrows in that view as the beds emerge from the floor.
	moving.position=Vector3(-side*1.121,.034,-d+7.01)
	ready.position=Vector3(-side*1.132,.039,-d+2.53)
	ready.scale.x=1.
	danger.position=Vector3(side*1.028,.039,-d+2.53)
	Light.cue(ready,t,1.41)
	Light.cue(danger,-t,1.21)
	lights[0].position=Vector3(-side*1.162,.976,-d-.124)
	warning.position=Vector3(side*1.142,1.44,-Signals.bed_depth(r,0)-1.231)
	warning.light_energy=2.701+.72*cos(9.211*t)
	for i in carts.size():
		var depth=Signals.bed_depth(r,i)
		var emerge=smoothstep(.0,.497,dt)
		var sink=smoothstep(d+3.718,d+5.972,depth)
		carts[i].position=Vector3(side*(1.098+sin(17.*t+i)*.037),.024-3.815*(1.-emerge+sink),-depth)
		carts[i].rotation.z=.041*sin(t*14.11+i)+sink*.618*side

func foundry(r: Dictionary,t: float):
	for i in bells.size():
		var age=Signals.wave(r,Trial.COVERS[i])
		var echo=age-Signals.ECHO
		var struck=(age>=0. and age<.77) or (Signals.double_bell(r) and echo>=0. and echo<.77)
		var active=i==r.chimes
		var shake=sin(age*13.17)*.326 if struck else .038*cos(t*2.31+i)
		bells[i].rotation.z=shake
		seals[i].visible=active
		guides[i].visible=active
		Light.cue(guides[i],t,1.364+.291*sin(t*4.74))
		lights[i].light_energy=3.657 if active else 1.02 if i<r.chimes else .27
		lights[i].light_color=Light.COLD if i<r.chimes else Light.GOLD
	for i in waves.size():
		var travel=Signals.furnace(r)-Signals.POUR-Signals.ECHO*i
		waves[i].visible=travel>=0. and travel<1.314 and (i==0 or Signals.double_bell(r))
		waves[i].position=Vector3(0,2.192,-23.+travel*Signals.SOUND_SPEED)
		Light.cue(waves[i],t,1.37)

func stamp(r: Dictionary,t: float):
	var danger_now=Signals.pressing(r)
	var drop=Signals.ram_height(r)
	moving.position.y=lerpf(4.389+.133*cos(2.314*t),.056,drop)
	moving.rotation.y=.091*sin(1.741*t)*(1.-drop)
	ready.visible=r.marks==1 and not danger_now
	danger.visible=danger_now
	seals[0].visible=ready.visible
	Light.cue(ready,t,1.358+.214*sin(t*2.3),r.drop_time/Signals.WEIGH)
	Light.cue(danger,t,1.751,(r.drop_time-Signals.WEIGH)/(Signals.DROP-Signals.WEIGH))
	warning.light_color=Light.RED if danger_now else Light.GOLD
	warning.light_energy=3.271+drop if danger_now else 2.541 if ready.visible else .11

func track(row: Dictionary,r: Dictionary,t: float):
	var leg=Signals.run(r)
	var side=Signals.rail_side(r)
	var clear=Trial.board_clear(r)
	moving.position=Vector3(-Signals.TRACK*side,.044,0)
	ready.position=Vector3(moving.position.x,.041,-11.728)
	ready.scale.x=.49 if leg>=2 else 1.
	Light.cue(ready,t,1.271)
	warning.position=Vector3(moving.position.x,.851,-row.d-2.16)
	for i in 2:
		var s=i*2-1
		var danger_here=leg<3 and (leg==2 or s==side)
		var offset=Signals.car_offset(r,Signals.SIGNAL_GATE)
		var passing=smoothstep(-7.1,-.31,offset)*(1.-smoothstep(Signals.TRAIN,Signals.TRAIN+4.22,offset))
		arms[i].position.y=3.71*(1. if clear else passing if danger_here else 0.)
		guides[i].position=Vector3(s*(Signals.SPLIT if leg==2 else Signals.TRACK),.042,-11.728)
		guides[i].visible=danger_here and not clear
		Light.cue(guides[i],t if leg==1 else -t,1.123)
