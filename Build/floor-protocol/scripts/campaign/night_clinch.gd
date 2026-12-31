extends Node3D
## A close piece of the passenger in the aisle. It lives in the existing
## train camera's world. No extra viewport, camera, collision or hit timer.
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Coach=preload("res://scripts/campaign/night_cast.gd")
const Cast=preload("res://scripts/campaign/visitor_cast.gd")
const Hand=preload("res://scripts/campaign/extra_hand.gd")
const Forge=preload("res://scripts/campaign/night_forge.gd")
const SEAM=preload("res://shaders/night_fracture.gdshader")
const ROLES={"hooks":"Strap","veil":"Bride","ward":"Patient","claim":"Bearer"}
# The face joint in the metres of each last_service costume. The inverted
# passenger is hung from the ceiling, the others stand on the floor.
const NECK={"hooks":Vector3(.048,-1.131,.123),"veil":Vector3(0,1.731,.147),
	"ward":Vector3(.101,1.995,.416),"claim":Vector3(.162,1.706,.495)}
const CLOTH={"hooks":.793,"veil":.814,"ward":.601,"claim":.574}
const ENTRY={"hooks":Vector3(-.12,.64,-.71),"veil":Vector3(0,.13,-1.19),
	"ward":Vector3(.44,-.11,-.84),"claim":Vector3(-.51,-.28,-.79),
	"flood":Vector3(-.43,-1.29,-1.51),"kiln":Vector3(.09,.48,-3.41),
	"switch":Vector3(.48,.226,-5.84),"print":Vector3(-.372,-.812,-2.14)}
const FOLEY={"hooks":["other_ratchet","lung_tangle"],"veil":["other_sheet","strike_silk"],
	"ward":["other_bed","lung_draw"],"claim":["other_stamp","lung_parcel"],
	"flood":["strike_gulp","lung_spit"],"kiln":["other_bellows","strike_bolt"],
	"switch":["spindle_stop","strike_bolt"],"print":["lung_shutter","other_sheet"]}
const COLOUR={"hooks":"b1dbcf","veil":"ffdbad","ward":"9ecedf","claim":"f7c787","flood":"7cd6cf","kiln":"ff7639","switch":"ffe89c","print":"efba94"}
var code=""
var age=Trial.HOLD
var last=0.
var pivot: Node3D
var skin: MeshInstance3D
var shell: MeshInstance3D
var gum: MeshInstance3D
var prop: Node3D
var coupling: Node3D
var fingers=[]
var key: OmniLight3D
var rim: OmniLight3D

func install(stage,kind: String):
	name="Contact"
	hide()
	code=kind
	pivot=Node3D.new()
	add_child(pivot)
	var parts=Cast.surfaces(stage.store.fetch(Forge.CONTACT))
	if ROLES.has(code):
		portrait(stage,parts)
	elif code=="switch":
		prop=stage.piece("runaway",pivot,Vector3(0,-.923,0))
		coupling=stage.fit_engine(prop)
		skin=prop.find_child("LS_Enamel",true,false) as MeshInstance3D
	elif code=="print":
		prop=stage.piece("proof",pivot)
		skin=prop.find_child("LS_Negative",true,false) as MeshInstance3D
	elif code=="flood":
		var fish=stage.piece("flood",pivot)
		# Keep the pharynx and the snout on the same axis. Don't stop
		# the actual eel swimming in the room behind the victim.
		for node in fish.find_children("*","MeshInstance3D",true,false):
			var lining=node.material_override.duplicate()
			lining.set_shader_parameter("warp",0)
			node.material_override=lining
		skin=Cast.part(pivot,"Grinder",Vector3.ZERO,parts)
		gum=Cast.part(pivot,"Papilla",Vector3.ZERO,parts)
	else:
		stage.piece("kiln",pivot)
		prop=stage.piece("iris",pivot,Vector3.BACK*.33)
		skin=Cast.part(prop,"Damper",Vector3.ZERO,parts)
	# A close copy must never throw a second moving shadow on the wall.
	for part in pivot.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# These lights sit on the camera side of the miniature, not in the
	# actor's eye sockets. Use the room's own fog and exposure.
	key=stage.light(self,Vector3(-.27,.216,-.032),Color(COLOUR[code]),.16,.83)
	rim=stage.light(self,Vector3(.34,.073,-.46),Color("ff8156" if code in ["veil","claim","kiln"] else "9fcee1"),.21,.73)
	key.light_specular=.61
	rim.light_specular=.67

func portrait(stage,parts: Dictionary):
	var role=ROLES[code]
	var costume=stage.piece("bride" if code=="veil" else code,pivot,Vector3.ZERO,CLOTH[code])
	# Keep the headdress, coat, trolley, lamps and baggage. The fixed
	# transfer covering the nose is replaced by a hinged physical cast.
	for node in costume.find_children("*","MeshInstance3D",true,false):
		var finish=String(node.name).trim_prefix("LS_")
		if finish in ["Face","Mask"]: node.hide()
		else: node.material_override=stage.dress(finish,0)
	costume.rotation.z=PI if code=="hooks" else 0.
	costume.position=-(costume.basis*NECK[code])+Vector3.FORWARD*.074
	skin=Cast.part(pivot,role,Vector3.ZERO,parts)
	shell=Cast.part(pivot,role+"Shell",Vector3.ZERO,parts)
	var chalk=ShaderMaterial.new()
	chalk.shader=SEAM
	var transfer="Face" if code in ["veil","ward"] else "Mask"
	chalk.set_shader_parameter("face",stage.store.fetch(Forge.Stock.TABLE[transfer][0]))
	chalk.set_shader_parameter("china",code=="veil")
	shell.material_override=chalk
	if code=="veil":
		prop=stage.piece("veil",pivot,Vector3.ZERO,.594)
	elif code=="claim":
		prop=stage.piece("ticket",pivot,Vector3.ZERO,.224)
	for side in [-1.,1.]:
		var hand=Hand.new()
		add_child(hand)
		hand.hang(-.272)
		hand.scale=Vector3(-side,1.11,1.)
		hand.flesh.set_shader_parameter("ambient",.122)
		hand.flesh.set_shader_parameter("stain",Color(COLOUR[code]))
		fingers.append(hand)

func seize(t: float,rush: float,bite: float,tan_half: float):
	var open=smoothstep(.107,.231,t)*(1.-smoothstep(.364,.51,t))
	var center=Vector3(.0,.018,-(.107+.196/tan_half)+.021*bite)
	var pitch=0.
	var turn=.18*(1.-rush)
	var roll=0.
	var parting=.64
	var jaw=.13+.43*open+.26*bite
	match code:
		"hooks":
			# The ring is clamped between the upside-down incisors.
			center.y=-.044+.026*bite
			roll=PI-.48+.41*rush-.29*bite
			pitch=.137-.28*bite
			jaw=.14+.56*open+.28*bite
		"veil":
			var lift=smoothstep(.019,.158,t)
			prop.position=Vector3(.053*sin(t*12.),.027+.394*lift,-.049)
			prop.rotation.z=-.28+.46*lift
			parting=.58
			roll=.61*(1.-rush)-.136+.21*bite
			turn=-.35+.23*rush
			jaw=.047+.285*open+.375*bite
		"ward":
			center.y=.031+.038*bite
			center.z-=.041
			turn=.61*(1.-rush)-.187*bite
			pitch=-.083+.106*bite
			roll=-.24+.23*bite
			jaw=.246+.52*open+.23*bite
		"claim":
			var stamp=smoothstep(.246,.346,t)*(1.-smoothstep(.383,.517,t))
			center.z-=.044
			prop.position=Vector3(.218-.202*stamp,-.13+.093*stamp,.126+.069*stamp)
			prop.rotation=Vector3(-.44+.48*stamp,-.617+.54*stamp,-.5+.96*stamp)
			turn=-.61*(1.-rush)+.227*bite
			roll=-.47+.66*rush+.31*stamp
	pivot.position=ENTRY[code].lerp(center,rush)
	pivot.rotation=Vector3(pitch,turn,roll)
	Cast.pose(skin,jaw,.94 if code=="hooks" else 0.,.054,.37+.41*bite)
	var trail=smoothstep(.143,.254,t)*(1.-smoothstep(.391,.514,t))
	Cast.pose(shell,open*parting,trail*(parting+.046),.044,t)
	for i in 2:
		var hand=fingers[i]
		var s=2.*i-1.
		var pull=smoothstep(.034+i*.026,.152+i*.041,t)*(1.-smoothstep(.351,.501,t))
		var upper=code=="hooks" or code=="veil" and i==1 or code=="ward" and i==0
		var sign_y=1. if upper else -1.
		var wrist=Vector3(.184*s,(.138-.047*bite)*sign_y,-.26+.027*bite)
		if code=="hooks":
			wrist.x*=.89
			wrist.y+=.1
		if code=="veil": wrist.y+=.12*s
		if code=="claim" and i==1: wrist.x+=.037
		hand.position=Vector3(.558*s,.53*sign_y,-.569).lerp(wrist,pull)
		hand.rotation=Vector3(.316*sign_y,.338*s,(0. if upper else PI)-s*sign_y*(.48-.25*pull))
		hand.reach(t+i,.13+.37*pull+.21*bite,.91-.29*pull,.52 if code=="hooks" else 0.)

func strike(t: float,rush: float,bite: float,tan_half: float):
	var end=Vector3.ZERO
	if code=="switch":
		# Rush from the broad headlights into the grille, never a furnace
		# or a human contact model on the wrong branch.
		end=Vector3(.037*sin(t*29.),.032,-.156-.604/tan_half+.143*bite)
		pivot.rotation=Vector3(.064*bite,-.183*(1.-rush),.059*rush-.117*bite)
		Coach.gape(coupling,clampf(.45+.72*rush-.714*bite,0.,1.))
	elif code=="print":
		end=Vector3(.02*sin(t*13.),-.036,-.209-.236/tan_half+.064*bite)
		pivot.rotation=Vector3(.122*bite,.43*(1.-rush),.591*(1.-rush)-.119*rush)
		prop.scale=Vector3(1.+.21*bite,1.,1.+.53*bite)
	elif code=="flood":
		# The outer teeth are still turning when the inner ring fires.
		end=Vector3(.036*sin(t*19.),-.054+.093*bite,-.452-.341/tan_half+.062*bite)
		pivot.rotation=Vector3(-.74*(1.-rush)-.082*bite,.227*(1.-rush),-.64+.97*rush)
		skin.rotation.z=-.32-.39*bite
		Cast.pose(gum,.17*rush+.83*bite,0.,.036,.94)
		Cast.pose(skin,.29*rush+.71*bite,0.,.037,.76)
	else:
		end=Vector3(0.,.0,-.654-.652/tan_half+.093*bite)
		pivot.rotation.z=-.13*rush
		prop.rotation.z=-.62*rush+.39*bite
		prop.scale=Vector3.ONE*(.77+.48*rush)
		Cast.pose(skin,.22*rush+.78*bite,0.,.12,.0)
	pivot.position=ENTRY[code].lerp(end,rush)

func advance(eye: Camera3D,hurt: float,observing: bool,dt: float,sound):
	var hit=hurt>last+.22
	last=hurt
	if observing or hurt<=Trial.BRUISE-Trial.HOLD:
		if hit and observing: sound.effect(FOLEY[code][0],-17.,.924)
		hide()
		age=Trial.HOLD
		return
	var before=age
	if hit:
		before=-1.
		age=maxf(0.,Trial.BRUISE-hurt)
		sound.effect(FOLEY[code][0],-12.,.924)
	else:
		# Interpolate between packets. If the last conscious player fell,
		# their optical performance can still end on the local clock.
		age=maxf(Trial.BRUISE-hurt,age+dt)
	if age>=Trial.HOLD:
		hide()
		return
	if before<.202 and age>=.202: sound.effect(FOLEY[code][1],-15.,1.041)
	show()
	var rush=smoothstep(.0,.132,age)*(1.-smoothstep(.371,Trial.HOLD,age))
	var bite=smoothstep(.19,.262,age)*(1.-smoothstep(.303,.406,age))
	var magnification=.56 if shell or code=="print" else .354 if code=="flood" else .197
	global_transform=eye.global_transform*Transform3D(Basis.from_scale(Vector3.ONE*magnification),Vector3.ZERO)
	var tan_half=tan(deg_to_rad(eye.fov*.5))
	if shell: seize(age,rush,bite,tan_half)
	else: strike(age,rush,bite,tan_half)
	key.light_energy=.11+.074*rush+.038*bite
	rim.light_energy=.127+.115*rush
