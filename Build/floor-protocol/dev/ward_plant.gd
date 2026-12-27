extends "res://dev/registry_fascia.gd"
## Surgical return and utility circuits charged from the existing pump
## housings. Each run terminates in an actual sleeve in the ceiling.
const CAST=Color("758480")
const LAG=Color("e0d3ad")
const FEED=Color("cc6a48")
const FLEX=Color("373835")
const BOLT=Color("cabc94")
const PANEL=Color("36574f")

func neck(p: Vector3,axis: Vector3,r: float,half: float,tint: Color):
	rod(p-axis*half,p+axis*half,r,tint,ZINC,12)

func gasket(point: Vector3,axis: Vector3,radius: float,heavy: bool):
	neck(point,axis,radius*1.119,.069,CAST)
	neck(point,axis,radius*1.26,.014,FLEX)
	for i in [-1.,1.]:
		neck(point+axis*i*.026,axis,radius*1.42,.014,LAG)
	if not heavy: return
	var up=Vector3.RIGHT if absf(axis.y)>.65 else Vector3.UP
	for i in 8:
		var normal=Basis(axis,TAU*i/8.)*up
		var bolt=point+normal*radius*1.264
		rod(bolt-axis*.049,bolt+axis*.049,.013,FLEX,ZINC,6)

func riser(x: float):
	var here=Vector3(x,1.772,-56.79)
	var line=PackedVector3Array()
	line.append(here)
	for i in 9:
		var a=PI*.5*i/8.
		line.append(here+Vector3(0,1.125+.316*sin(a),.316-.316*cos(a)))
	line.append(Vector3(x,3.213,-46.05))
	sweep(line,.151,CAST,ZINC,16)
	gasket(here+Vector3.UP*.32,Vector3.UP,.151,true)
	gasket(here+Vector3.UP*.899,Vector3.UP,.151,true)
	for z in [-55.22,-50.82,-47.42]:
		gasket(Vector3(x,3.213,z),Vector3.BACK,.151,true)
		for side in [-1.,1.]:
			rod(Vector3(x+side*.24,3.,z),Vector3(x+side*.24,3.713,z),.022,FLEX,ZINC,8)
		box(Vector3(x,2.98,z),Vector3(.57,.049,.084),BOLT,ZINC)
	for i in [0,1,2]:
		neck(here+Vector3.UP*(.542+i*.076),Vector3.UP,.155, .026,FEED if i!=1 else LAG)
		neck(Vector3(x,3.213,-52.82+i*.094),Vector3.BACK,.155,.034,FEED if i!=1 else LAG)

func return_pipe(a: Vector2,b: Vector2,ceiling:=2.85,r:=.068,isolated:=false):
	var travel=b-a
	var length=travel.length()
	var frame=Basis(Vector3.UP,atan2(travel.x,travel.y))
	pose=Transform3D(frame,Vector3(a.x,ceiling-.195,a.y))
	for n in (1 if isolated else 2):
		var d=r*(1.52 if n else -1.42)
		var radius=r*(.64 if n else 1.)
		var line=PackedVector3Array()
		for end in [0,1]:
			var k=-1. if end else 1.
			var z=length if end else 0.
			for i in 7:
				var theta=(6-i if end else i)*PI/12.
				line.append(Vector3(d,.201-.201*sin(theta),z+k*.201*(1.-cos(theta))))
			neck(Vector3(d,.181,z),Vector3.UP,radius*1.516,.017,FLEX)
		sweep(line,radius,LAG if n else CAST,ZINC,10)
		# One compression joint between hangers. The coloured rings are
		# wrapped round both pipes, not projected through the ceiling.
		var stations=maxi(2,ceili(length/3.1))
		for station in stations:
			var z=(station+.44)*length/stations
			gasket(Vector3(d,0,z),Vector3.BACK,radius,false)
			for j in [-.63,.63]:
				neck(Vector3(d,0,z+j*.34),Vector3.BACK,radius*1.036,.053,PANEL if n else FEED)
			if n==0:
				box(Vector3(0,-r-.013,z+.38),Vector3(r*7.,.021,.041),CAST,ZINC)
				for side in [-1.,1.]:
					neck(Vector3(side*r*3.13,.058,z+.38),Vector3.UP,.011,.154,CAST)
	if length>5.:
		var wires=PackedVector3Array()
		var stops=ceili(length/.35)
		for i in stops+1:
			var t=float(i)/stops
			var sag=.117*sin(t*PI*3.)*sin(t*PI*3.)
			wires.append(Vector3(.276+.034*sin(t*TAU),.196-sag,t*length))
		sweep(wires,.018,FLEX,ZINC,6)
	pose=Transform3D.IDENTITY

func bar(at: Vector3,end: Vector3):
	rod(at,end,.034,CAST,ZINC)
	for t in [.08,.29,.50,.71,.92]:
		var p=at.lerp(end,t)
		rod(p,p+Vector3.UP*.16,.012,CAST,ZINC,7)

func pump_room():
	for x in [4.,11.]:
		riser(x)
		# Visual-only stamped sheet on the two original 2.6 m housings.
		# Keep both pressure faces and the isolation wheel unobstructed.
		for s in [-1.,1.]:
			var r=Vector3(x+s*1.201,.902,-55.918)
			box(r,Vector3(.06,1.73,.058),FLEX,ZINC)
			for y in [-.752,.747]:
				box(r+Vector3(0,y,0),Vector3(.094,.186,.076),CAST,ZINC)
		box(Vector3(x,.089,-55.927),Vector3(2.521,.151,.066),FLEX,ZINC)
		for k in 9:
			box(Vector3(x-1.067+k*.262,.092,-55.886),Vector3(.171,.069,.023),LAG if k%2==0 else FEED,ZINC,Basis(Vector3.BACK,.186))
		box(Vector3(x,1.751,-55.913),Vector3(2.458,.077,.08),CAST,ZINC)
		for i in 3:
			var z=-56.37-i*.39
			box(Vector3(x,1.811,z),Vector3(2.41,.031,.064),CAST,ZINC)
		for sign_x in [-1.,1.]:
			var v=Vector3(x+sign_x*.884,1.82,-56.87)
			for h in [-.162,.162]:
				rod(v+Vector3.BACK*h,v+Vector3.BACK*h+Vector3.UP*.157,.031,BOLT,ZINC)
			rod(v+Vector3(0,.157,-.193),v+Vector3(0,.157,.193),.034,BOLT,ZINC)
		# Strainers on the rear risers under the existing valves.
		gasket(Vector3(x-.6,2.561,-59),Vector3.UP,.24,true)
		gasket(Vector3(x-.6,.884,-59),Vector3.UP,.24,true)
		neck(Vector3(x-.6,3.238,-59),Vector3.UP,.201,.476,CAST)
		gasket(Vector3(x-.6,3.55,-59),Vector3.UP,.204,true)
	for z in [-55.54,-48.48]:
		return_pipe(Vector2(1.48,z),Vector2(13.26,z),3.7,.071)
	# Enamel pressure ratings are descriptive, never a false dial or code.
	var origin=Vector3(7.13,2.28,-59.84)
	casting(origin,Vector3(2.07,.68,.063),.052,ZINC,PANEL)
	metal_text(origin+Vector3(0,.095,.034),"循环泵房",1.39,.264,.007,TEA)
	metal_text(origin+Vector3(0,-.166,.034),"RETURN    /    07",.907,.094,.004,MILK,Narrow)

func backbone():
	return_pipe(Vector2(1.063,-25.63),Vector2(1.063,-38.117))
	return_pipe(Vector2(-1.126,-13.985),Vector2(-1.126,-21.03))
	return_pipe(Vector2(-2.943,-23.964),Vector2(6.202,-23.964),2.85,.052)

func crossover():
	return_pipe(Vector2(-15.73,-40.88),Vector2(7.53,-40.88))
	return_pipe(Vector2(7.172,-41.436),Vector2(7.172,-45.012),2.85,.047,true)

func west():
	return_pipe(Vector2(-14.733,.88),Vector2(-26.74,.88),2.85,.056)
	return_pipe(Vector2(-26.808,-.179),Vector2(-26.808,-6.74),2.85,.06)
	return_pipe(Vector2(-19.75,-19.9),Vector2(-19.75,-22.053),2.85,.045,true)

func west_drain():
	return_pipe(Vector2(-7.89,-41.67),Vector2(-7.89,-47.471))
	return_pipe(Vector2(-19.16,-57.33),Vector2(-19.16,-62.05))
	return_pipe(Vector2(-19.11,-63.83),Vector2(-2.821,-63.83))
	return_pipe(Vector2(-2.103,-62.61),Vector2(-2.103,-51.33))

func east():
	return_pipe(Vector2(11.01,-3.784),Vector2(14.72,-3.784),2.85,.051)
	return_pipe(Vector2(23.816,-4.878),Vector2(30.54,-4.878),2.85,.06)
	return_pipe(Vector2(30.721,-5.46),Vector2(30.721,-13.28))
	return_pipe(Vector2(7.854,-10.115),Vector2(10.04,-10.115),2.85,.051)

func east_drain():
	return_pipe(Vector2(26.08,-46.961),Vector2(26.08,-51.80))
	return_pipe(Vector2(26.301,-53.819),Vector2(17.93,-53.819))
	return_pipe(Vector2(8.,-37.033),Vector2(8.,-39.29),2.85,.052,true)

func power_house():
	for x in [13.11,17.54,21.116]:
		return_pipe(Vector2(x,-8.721),Vector2(x,-19.923),3.2,.094)
	for z in [-6.72,-16.94]:
		var end=18.45 if z>-7 else 25.13
		bar(Vector3(11.122,3.045,z),Vector3(end,3.045,z))
