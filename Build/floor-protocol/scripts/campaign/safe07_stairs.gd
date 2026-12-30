extends "res://scripts/campaign/safe07_joinery.gd"
## Folded concrete shells. Only handrails, landings, walls and one smooth
## pitch per flight affect movement. The nosings sit on that pitch line.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const PLASTER=Color("eee8df")
const CONCRETE=Color("aaa7a2")
const TREAD=Color("c1bdb9")
const SLATE=Color("495975")
const TONES=[Color("2a5092"),Color("95b3db"),Color("e9a82d"),Color("824633")]
const PLATES=["storeys","staircases","landing","section"]
const RISE=L.HALF
const COVER=2.85
const SOLE=.18
var stock
var depth

static func fit(map: Node3D,world):
	var stairs=Node3D.new()
	stairs.name="Staircases"; map.add_child(stairs)
	var metal={}
	for run in L.RETURNS+L.STRAIGHTS:
		var step=new()
		step.begin(stairs,["Atrium","Records","West","Centre","East","Continuation"][run.tag],metal)
		step.stock=world.checkpoint.stock
		step.depth=world.depth
		if run.has("jamb"): step.turning(run)
		else: step.straight(run)
		step.finish()
	# A short fire-rated lightwell between C and D. Both sets of stairs
	# and anybody crossing them are visible through the observation slit.
	var shaft=new()
	shaft.begin(stairs,"Sightline",metal)
	shaft.light_well()
	shaft.finish()

static func crop(section: int,index: int) -> Rect2i:
	match section:
		0: return Press.tile([0,627,1254],[0,627,1254],index)
		1: return Press.tile([0,512,1024],[0,384,768,1152,1536],index)
		_: return Press.tile([0,887,1774],[0,222,443,665,887],index)

func plaque_at(p: Vector3,yaw: float,section: int,index: int,width: float) -> MeshInstance3D:
	var die=crop(section,index)
	var size=Vector2(width,width*die.size.y/die.size.x)
	var sheet=PLATES[section]
	var axes=Basis(Vector3.UP,yaw)
	box(p,Vector3(size.x+.043,size.y+.043,.045),ALLOY,BRUSH,axes)
	var plate=Press.face(room,p+axes.z*.024,size,sheet,die,axes,.32)
	plate.visibility_range_end=20.
	return plate

func slab(center: Vector3,w: float,d: float):
	box(center-Vector3.UP*.095,Vector3(w,.19,d),TREAD,SHEET)
	solid(center-Vector3.UP*.095,Vector3(w,.19,d),"")
	# The dark expansion strips are inlaid, not painted across the stair.
	for i in range(1,roundi(d/.62)):
		var z=d*(float(i)/roundi(d/.62)-.5)
		box(center+Vector3(0,.0005,z),Vector3(w,.001,.004),OXIDE)
	for i in range(1,roundi(w/.62)):
		var x=w*(float(i)/roundi(w/.62)-.5)
		box(center+Vector3(x,.0005,0),Vector3(.004,.001,d),OXIDE)

func ramp(p: Vector3,side: float,w: float):
	var piece=stock.piece("check_flight",room,p)
	piece.rotation.y=0. if side>0. else PI
	piece.scale.z=w/2.16
	ramp_support(p,side,w)

func ramp_support(p: Vector3,side: float,w: float):
	var length=Vector2(L.RUN,RISE).length()
	var angle=-side*atan(RISE/L.RUN)
	var center=p+Vector3(side*L.RUN*.5,-RISE*.5,0.)
	var pitch=solid(center-Vector3.UP*(SOLE*.5/cos(angle)),Vector3(length,SOLE,w),"")
	pitch.rotation.z=angle
	pitch.set_meta("stair_run",true)
	for s in [-1,1]:
		var guard=solid(center+Vector3(0,.457,(w*.5-.067)*s),Vector3(length+.123,.95,.139),"")
		guard.rotation.z=angle
		guard.set_meta("stair_run",true)

func sconce(at: Vector3,yaw: float):
	var lamp=stock.piece("check_bulkhead",room,at)
	lamp.rotation.y=yaw
	var glow=OmniLight3D.new()
	glow.position=at+lamp.basis.z*.47
	glow.omni_range=4.79; glow.omni_attenuation=1.31
	glow.light_energy=.94 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 1.44
	glow.light_color=Color("fff2dd")
	glow.distance_fade_enabled=true; glow.distance_fade_begin=12.; glow.distance_fade_length=4.
	room.add_child(glow)
	return glow

func partition(p: Vector3,size: Vector3,tint: Color=PLASTER,ink="wall"):
	box(p,size,tint,SHEET)
	solid(p,size,ink)

func turning(r: Dictionary):
	var side=r.sign
	var span=r.span
	var q=L.DEPTH
	var x=r.x
	var z=r.z
	var width=span-.174
	var off=.5*span
	var lip=TONES[r.upper-1]
	var back=3.40 if r.tag==0 else 3.2 if r.tag==4 else 3.
	if r.tag==3:
		# The filter hall continues at B2 alongside the low end of D.
		# Cap that edge at B2 too, above the B3 return's existing wall.
		partition(Vector3(9.5,L.datum(2)+1.6,-44.675),Vector3(.18,3.2,1.85))
	var rise_center=(COVER-L.RISE)*.5
	var height=COVER+L.RISE
	var sign_yaw=PI*.5*side
	# Full height divider down the spine of the existing gallery. No
	# direct, planar shortcut between its two doors remains in collision.
	partition(L.corner(r,-back*.5,rise_center,0.),Vector3(back+.02,height,.17))
	for s in [-1,1]:
		var base=0. if s==1 else -L.RISE
		var tint=TONES[r.upper-1 if s==1 else r.upper]
		var p=L.corner(r,-back*.5,base,.092*s)
		box(p+Vector3.UP*.525,Vector3(back,1.05,.017),SAGE,SHEET)
		box(p+Vector3.UP*1.139,Vector3(back,.083,.026),tint,GLAZED)
		box(p+Vector3.UP*.074,Vector3(back,.148,.036),OXIDE)
		var yaw=0. if s==1 else PI
		# Paired directory: level and flight over the legal depth and its
		# reference. The stamp halfway down should be between the two.
		var floor_index=r.upper-1 if s==1 else r.upper
		var board=L.corner(r,-back*.5,base+1.92,.137*s)
		plaque_at(board+Vector3(-.429*s,0,0),yaw,0,floor_index,.587)
		plaque_at(board+Vector3(.33*s,0,0),yaw,1,r.tag,.785)
		plaque_at(board+Vector3(-.378*s,-.466,0),yaw,3,floor_index*2,.679)
		plaque_at(board+Vector3(.378*s,-.466,0),yaw,2,2 if s==1 else 3,.679)
		var mouth=L.corner(r,.0,base+1.18,s*off)
		for e in [-1,1]:
			box(mouth+Vector3(0,.09,e*(width*.5+.016)),Vector3(.18,2.54,.064),OXIDE,BRUSH)
		box(mouth+Vector3.UP*1.36,Vector3(.194,.121,width+.12),OXIDE,GLAZED)
		box(mouth+Vector3.UP*1.29,Vector3(.132,.026,width*.86),MILK,STRIP)
		# Close the blind space over the lower entrance and under the upper.
		partition(L.corner(r,0.,-RISE if s==1 else COVER-RISE,s*off),Vector3(.16,L.RISE,span),CONCRETE,"")
		task_light(room,mouth+Vector3.UP*1.171,3.68,1.43,s==-1)
		partition(L.corner(r,q*.5,rise_center,s*span),Vector3(q+.16,height,.17),PLASTER)
		for k in range(4):
			var xx=q*(k+.5)/4.
			box(L.corner(r,xx,rise_center,s*(span-.087)),Vector3(.01,height,.007),CONCRETE)
		# The dado runs parallel to the pitch, then levels at the landing.
		var slope=Basis(Vector3.BACK,-side*s*atan(RISE/L.RUN))
		for band in [[.41,.74,SAGE],[.922,.096,tint],[1.035,.028,OXIDE]]:
			box(L.corner(r,L.RUN*.5,base-s*RISE*.5+band[0],s*(span-.093)),Vector3(4.048,band[1],.012),band[2],SHEET,slope)
			box(L.corner(r,L.RUN+L.APRON*.5,-RISE+band[0],s*(span-.094)),Vector3(L.APRON,band[1],.013),band[2],SHEET)
	# Concrete stringer and fire glass make the return leg visible.
	partition(L.corner(r,L.RUN*.5,-2.845,0),Vector3(L.RUN,2.724,.15),CONCRETE)
	# The safety glass continues down over the return flight. Keep a
	# solid collision pane through the open part, even if a player jumps.
	var glass_at=L.corner(r,L.RUN*.5,.686,0.)
	box(glass_at,Vector3(L.RUN,4.34,.039),Color("dceaff"),SCREEN)
	solid(glass_at,Vector3(L.RUN,4.34,.105))
	for j in range(4):
		var xx=L.RUN*(j+.5)/4.
		box(L.corner(r,xx,.686,0.),Vector3(.041,4.34,.171),ALLOY,BRUSH)
	box(L.corner(r,L.RUN*.5,.411,0.),Vector3(L.RUN,.097,.181),lip,GLAZED)
	ramp(L.corner(r,0.,0.,off),side,width)
	ramp(L.corner(r,L.RUN,-RISE,-off),-side,width)
	slab(L.corner(r,L.RUN+L.APRON*.5,-RISE,0.),L.APRON,span*2.)
	box(L.corner(r,q*.5,COVER+.088,0.),Vector3(q+.2,.176,span*2.+.18),CONCRETE,SHEET)
	# Turn marker, independent benchmark and the always-present wet riser.
	var gallery=r.tag in [2,3]
	var far=L.corner(r,q,-RISE,0.)
	if gallery:
		var delta=-43.94-z
		for e in [-1,1]:
			var length=span-.83-e*delta
			partition(far+Vector3(0,1.421,span*e-length*.5*e),Vector3(.17,height,length))
		partition(far+Vector3(0,-.655,delta),Vector3(.17,2.99,1.66))
		partition(far+Vector3(0,3.68,delta),Vector3(.17,2.59,1.66))
		var port=far+Vector3(0,1.61,delta)
		box(port,Vector3(.047,1.54,1.66),Color("e5efff"),SCREEN)
		solid(port,Vector3(.117,1.54,1.66))
		for e in [-1,1]:
			box(port+Vector3(0,.754*e,0),Vector3(.294,.083,1.85),OXIDE,BRUSH)
			box(port+Vector3(0,0,.835*e),Vector3(.283,1.61,.086),OXIDE,BRUSH)
		box(port+Vector3(0,.359,0),Vector3(.119,.029,1.66),ALLOY,BRUSH)
	else:
		partition(far+Vector3.UP*1.425,Vector3(.17,height,span*2.))
		if r.tag!=0:
			plaque_at(far+Vector3(-.128*side,1.694,0.),-sign_yaw,1,r.tag,.996)
			plaque_at(far+Vector3(-.128*side,1.032,0.),-sign_yaw,2,3,1.032)
	var meter=plaque_at(far+Vector3(-.13*side,1.563,span*.635),-sign_yaw,3,r.upper*2-1,.619)
	depth.datums[r.tag]=meter
	depth.lamps[r.tag]=sconce(far+Vector3(-.091*side,2.944,0),-sign_yaw)
	box(far+Vector3(-.104*side,.071,0.),Vector3(.042,.142,span*2.),OXIDE,SHEET)
	box(far+Vector3(-.104*side,.155,0.),Vector3(.031,.026,span*2.),ALLOY,BRUSH)
	for k in [-1,1]:
		box(far+Vector3(-.086*side,1.388,k*span*.419),Vector3(.008,height,.011),CONCRETE)
	var pipe=stock.piece("check_riser",room,far+Vector3(-.09*side,0,-span*.685))
	pipe.rotation.y=-sign_yaw
	if r.tag==0: drain(pipe,r.tag)
	for end in [-1,1]:
		rod(far+Vector3(-.147*side,4.52,end*span),far+Vector3(-.147*side,4.52,0),.045,ALLOY,BRUSH)
	# Back drop and steel nosing over the unused void under the landing.
	partition(L.corner(r,L.RUN,-RISE*1.5,0),Vector3(.115,RISE,span*2.),CONCRETE,"")

func drain(pipe: Node3D,id: int):
	# The same gauge tree is installed against the left wall of the
	# turning stair and on the opposite side of the straight landing.
	depth.risers[id]=pipe
	# Bind the grate to the riser so it stays under the water on both
	# the surveyed landing and its extended camera layer.
	var shelf=new()
	shelf.panes=panes
	var tray=Vector3(-.115,.007,.353)
	shelf.box(tray,Vector3(.547,.01,.296),ALLOY,BRUSH)
	shelf.box(tray+Vector3.UP*.006,Vector3(.502,.006,.25),INK)
	for i in 16:
		shelf.box(tray+Vector3((i-7.5)*.031,.011,.0),Vector3(.013,.009,.26),ALLOY,BRUSH)
	shelf.mount(pipe,"DrainGrate",1,18.)

func straight(r: Dictionary):
	var span=r.span
	var length=r.first+L.RUN*2.+r.mid+r.last
	var end=r.first+L.RUN*2.+r.mid
	for s in [-1,1]:
		var span_length=length-r.last+.38 if s==1 and r.tag==5 else length
		partition(L.corner(r,span_length*.5,-.61,span*s),Vector3(span_length,7.39,.17),PLASTER)
		# Segmented wall tile and floor-parallel service bands.
		for i in range(2):
			var x=r.first+L.RUN*.5+i*(L.RUN+r.mid)
			var angle=Basis(Vector3.BACK,-r.sign*atan(RISE/L.RUN))
			var center=L.corner(r,x,-RISE*(i+.5),s*(span-.095))
			for band in [[.41,.84,SAGE],[.97,.083,OXIDE],[1.068,.038,GOLD]]:
				box(center+Vector3.UP*band[0],Vector3(4.062,band[1],.013),band[2],SHEET,angle)
	for step in [[0.,r.first,0.],[r.first+L.RUN,r.mid,-RISE],[end,r.last,-L.RISE]]:
		slab(L.corner(r,step[0]+step[1]*.5,step[2],0),step[1],span*2.)
	ramp(L.corner(r,r.first,0.,0.),r.sign,span*2.-.18)
	ramp(L.corner(r,r.first+L.RUN+r.mid,-RISE,0.),r.sign,span*2.-.18)
	# The soffit steps down with both flights. Slab, beam and service
	# conduits all belong to the same section, including the low landing.
	for part in [[0.,r.first,0.],[r.first+L.RUN,r.mid,-RISE],[end,r.last,-L.RISE]]:
		box(L.corner(r,part[0]+part[1]*.5,part[2]+3.01,0.),Vector3(part[1]+.06,.314,span*2.),CONCRETE,SHEET)
	for j in 2:
		var x=r.first+j*(L.RUN+r.mid)
		var high=-j*RISE
		var frame=Basis(Vector3.BACK,-r.sign*atan(RISE/L.RUN))
		box(L.corner(r,x+L.RUN*.5,high+1.964,0),Vector3(4.18,.31,span*2.),CONCRETE,SHEET,frame)
		for z in [-.24,.14,.26]:
			rod(L.corner(r,x,high+2.701,z),L.corner(r,x+L.RUN,high+2.701-RISE,z),.031,ALLOY,BRUSH)
		for edge in [0.,L.RUN]:
			var y=high+2.719-(0. if edge==0. else RISE)
			box(L.corner(r,x+edge,y,0.),Vector3(.124,.311,span*2.),OXIDE,SHEET)
	for s in [-1,1]:
		var yaw=PI if s>0 else 0.
		var stop=L.corner(r,r.first+L.RUN+.5*r.mid,-RISE,s*(span-.131))
		if s>0:
			if r.tag==1:
				# W: pipes pass through a sleeve in the flat soffit. Leave
				# the other wall clear for the three sight glasses.
				var pipe=stock.piece("check_riser",room,stop+Vector3(-.576,0,.04))
				pipe.rotation.y=PI
				drain(pipe,r.tag)
				box(pipe.position+Vector3(-.029,2.84,-.132),Vector3(.558,.04,.262),OXIDE,BRUSH)
				stop.x+=.224
			depth.datums[r.tag]=plaque_at(stop+Vector3.UP*1.45,yaw,3,r.upper*2-1,.783)
			depth.lamps[r.tag]=sconce(stop+Vector3.UP*2.47,yaw)
		elif r.tag==5:
			plaque_at(stop+Vector3.UP*1.795,yaw,1,r.tag,.938)
			plaque_at(stop+Vector3.UP*1.227,yaw,2,5,.938)
		else: plaque_at(stop+Vector3(-1.373,.342,0)+Vector3.UP*1.773,yaw,1,r.tag,.853)
	if r.tag==5:
		partition(L.corner(r,length-1.66,.91,span),Vector3(3.32,4.18,.17))
	for i in 2:
		var x=r.first*.5 if not i else end+.549
		var c=L.corner(r,x,-i*L.RISE,0.)
		plaque_at(c+Vector3(0,1.706,-span+.133),0.,0,r.upper+i-1,.611)
		sconce(c+Vector3(0,2.363,-span+.121),0.)
		if r.tag==5 and i:
			var point=L.corner(r,length-.13,-L.RISE+2.557,.011)
			box(point,Vector3(.126,.431,1.625),OXIDE,BRUSH)
			for side in [-1,1]:
				rod(point+Vector3(0,.201,side*.613),point+Vector3(0,.397,side*.613),.014,ALLOY,BRUSH)
			# Looking east from the survey flight, +Z is on the right.
			Press.face(room,point+Vector3.LEFT*.065,Vector2(1.568,.387),"survey",Press.tile([0,887,1774],[0,222,444,665,887],7),Basis(Vector3.UP,-PI*.5),.32)
			Press.face(room,point+Vector3.RIGHT*.065,Vector2(1.569,.389),"reverse",Press.tile([0,887,1774],[0,223,444,665,887],2),Basis(Vector3.UP,PI*.5),.29)
		var high=.0 if not i else L.RISE
		if high:
			partition(L.corner(r,length,COVER-RISE,0),Vector3(.11,high,span*2.),CONCRETE,"")
		else:
			partition(L.corner(r,0.,-RISE,0),Vector3(.11,L.RISE,span*2.),CONCRETE,"")

func series(model: String,frames: Array):
	var pilot=stock.piece(model,room)
	for sheet in pilot.find_children("*","MeshInstance3D",true,false):
		var local=pilot.global_transform.affine_inverse()*sheet.global_transform
		var repeated=MultiMesh.new()
		repeated.transform_format=MultiMesh.TRANSFORM_3D
		repeated.mesh=sheet.mesh
		repeated.instance_count=frames.size()
		for i in frames.size():
			repeated.set_instance_transform(i,frames[i]*local)
		var layer=MultiMeshInstance3D.new()
		layer.multimesh=repeated
		layer.material_override=sheet.material_override
		layer.cast_shadow=sheet.cast_shadow
		layer.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		room.add_child(layer)
	pilot.free()

func light_well():
	var c=Vector3(.50,-4.69,-43.94)
	for side in [-1,1]:
		box(c+Vector3(0,0,.857*side),Vector3(1.48,1.627,.096),OXIDE,BRUSH)
		box(c+Vector3(0,.811*side,0),Vector3(1.48,.089,1.66),CONCRETE,SHEET)
	for i in range(5):
		var x=-.134+i*.311
		box(c+Vector3(x,.744,0.),Vector3(.051,.046,1.662),ALLOY,BRUSH)
		for s in [-1,1]:
			rod(c+Vector3(x,-.815,.71*s),c+Vector3(x,.747,.71*s),.026,ALLOY)
	box(c+Vector3(0,.695,0.),Vector3(1.234,.053,.086),MILK,STRIP)
	task_light(room,c+Vector3(0,.659,0.),2.71,.81,false)
