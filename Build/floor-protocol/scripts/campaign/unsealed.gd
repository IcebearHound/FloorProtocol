extends Node3D
## Only visible during a grab. These parts grow out of the original hood
## or the moving camera aperture; none of them steer the AI or receive hits.
const Suit=preload("res://scripts/campaign/airless.gd")
const PIECES={"blister":"Marble","ragged_socket":"Seam","rack":"Bite","tongue":"Feeler","struts":"Corners"}
# Local anchors on seven overlapping carbon slips. The tips of the
# outermost slips are angled back; their blisters surface later.
const HOLES=[
	Vector4(.004,.091,.235,1.18),Vector4(-.06,.043,.231,.65),
	Vector4(.057,.131,.22,.63),Vector4(-.053,.156,.218,.52),
	Vector4(.049,.02,.24,.81),Vector4(.102,.072,.208,.41),
	Vector4(-.098,.103,.21,.47)]
var kind=""
var sockets=[]
var pupils=[]
var racks=[]
var tongues=[]
var corners: MeshInstance3D

static func part(parent: Node3D,key: String,at:=Vector3.ZERO) -> MeshInstance3D:
	if key=="clinch": return Suit.grip(parent,at,-.117)
	return Suit.Cast.part(parent,PIECES[key],at)

func mount(actor):
	kind=actor.kind
	name="UnderTheSeal"
	if kind in ["stalker","watcher"]:
		var optic=kind=="watcher"
		if optic: actor.eye.add_child(self)
		else: actor.head.add_child(self)
		for i in (1 if optic else HOLES.size()):
			var h=Vector4(0.,0.,.031,1.) if optic else HOLES[i]
			var socket=part(self,"ragged_socket",Vector3(h.x,h.y,h.z))
			socket.rotation.z=.24*sin(float(i)*4.7)
			sockets.append(socket)
			pupils.append(part(socket,"blister",Vector3.BACK*.013))
		return
	actor.head.add_child(self)
	# The phone operator's receiver splits along its vertical sewn line.
	if kind=="listener":
		position=Vector3(.006,.105,.184)
		rotation.z=PI*.5-.105
	else:
		position=Vector3(.012,.086,.222)
		rotation.z=-.13
	sockets.append(part(self,"ragged_socket"))
	corners=part(self,"struts")
	for i in 2: racks.append(part(self,"rack"))
	for i in (5 if kind=="listener" else 2): tongues.append(part(self,"tongue"))

func animate(t: float,rush: float,grasp: float):
	var snap=smoothstep(.31,.415,t)*(1.-smoothstep(.465,.61,t))
	var peel=smoothstep(.129,.286,t)*(1.-smoothstep(.68,.842,t))
	visible=peel>.01
	if not visible: return
	if not pupils.is_empty():
		var lens=kind=="watcher"
		for i in pupils.size():
			var space=sockets[i]
			var pupil=pupils[i]
			var weight=1.54 if lens else HOLES[i].w
			var delay=.028*i
			var growth=smoothstep(.129+delay,.30+delay,t)*(1.-smoothstep(.65,.842,t))
			space.visible=growth>.01
			var r=maxf(.005,weight*growth*(.91+.21*snap+.028*sin(46.*t+3.*i)))
			var blink=1.-.91*pow(maxf(0.,cos(23.*t+1.83*i)),26.)
			space.scale=Vector3(r,r*(.19+.81*growth)*blink,r)
			# Flick once at the viewer, then track the lens.
			var saccade=(1.-snap*.88)*.35
			pupil.rotation=Vector3(saccade*cos(17.*t+i),saccade*sin(27.*t+3.*i),-t*2.)
			pupil.position.z=.011+.023*snap+.006*sin(t*18.+float(i))
		return
	var narrow=kind=="listener"
	var gape=grasp*(1.-.82*snap)+.14*peel*sin(28.*t+.4)
	gape=clampf(gape,0.,1.)
	var width=(.96 if narrow else 1.04)*(.69+.31*peel)
	var height=(.025+gape*(.041 if narrow else .064))*peel
	var thrust=.007*rush+.019*snap
	sockets[0].scale=Vector3(2.27*width,(height+.012)*25.4,.82*peel)
	sockets[0].position.z=thrust-.006
	corners.scale=Vector3(width,maxf(.01,height*15.9),peel)
	corners.position.z=thrust+.008
	corners.rotation.z=.051*sin(t*24.)
	for i in racks.size():
		var row=racks[i]
		var side=1. if i==0 else -1.
		row.scale=Vector3(width,peel*(.74 if narrow else 1.),peel)
		row.position=Vector3(-.003*side+.003*sin(t*69.+i),side*height,thrust+.014+.008*side)
		row.rotation=Vector3(-.19*gape*side,.087*side*sin(t*22.),PI*i+side*.064*sin(t*33.))
	for i in tongues.size():
		var wire=tongues[i]
		var f=i-float(tongues.size()-1)*.5
		var bend=sin(t*29.+f*3.)
		var reach=peel*(.34+.61*gape+.13*bend+.38*snap)
		wire.position=Vector3(f*.028,bend*.013*gape,thrust+.007)
		wire.rotation=Vector3(.29*cos(29.*t+f*2.),.226*f+.22*bend,i*2.53+1.23*sin(17.*t+i))
		wire.scale=Vector3(1.,1.,.99+.19*cos(float(i)*2.5))*reach*(1. if narrow else .86)
