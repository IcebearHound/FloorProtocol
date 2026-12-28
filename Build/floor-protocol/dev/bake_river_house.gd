extends SceneTree
## A03, the sealed workers' house. Static castings are generated offline:
## no mesh building during a connection or when a surveillance view opens.
class Cast extends "res://scripts/campaign/river_eaves.gd":
	const FACADE=Basis(Vector3.UP,-PI*.5)
	const REED=Color("77887d")
	const WASH=Color("c1c3a8")
	const LAKE=Color("39766b")
	const STEEL=Color("4e5859")
	const CHALK=Color("d8d0ba")
	const SUN=Color("e6ab62")
	const TARNISH=Color("a06a4d")
	const DUST=Color("49534f")
	const ANGLE=Vector3.BACK

	func bead(x: float,y: float,z: float,w: float,h: float,d: float,c: Color,kind: int=ZINC,spin:=0.):
		box(Vector3(x,y,z),Vector3(w,h,d),c,kind,Basis(ANGLE,spin))

	func gable():
		pose=Transform3D(FACADE,Vector3(-7.725,5.521,-1.135))
		for side in [-1.,1.]:
			bead(.617*side,0,.038,.102,1.927,.091,REED,WOOD)
			bead(.565*side,0,.028,.026,1.761,.128,CHALK,WOOD)
			bead(.601*side,0,.081,.038,1.723,.026,IVORY,WOOD)
			# Louvered shutters stand proud of the architrave. The unpainted
			# backs of the slats pick up light below the rain cap.
			var centre=side*1.003
			bead(centre,0,.027,.601,1.807,.033,INK,WOOD)
			for edge in [-1.,1.]:
				bead(centre+edge*.272,0,.066,.066,1.811,.095,LAKE,WOOD)
				bead(centre,edge*.876,.063,.522,.071,.092,REED,WOOD)
				var hinge=Vector3(centre-side*.245,edge*.59,.126)
				box(hinge,Vector3(.181,.042,.024),STEEL,ZINC)
				rod(hinge-Vector3.RIGHT*.07*side-Vector3.UP*.037,hinge-Vector3.RIGHT*.07*side+Vector3.UP*.037,.017,TARNISH,ZINC)
			for i in 17:
				box(Vector3(centre,.798-.099*i,.081),Vector3(.484,.114,.037),LAKE.lerp(REED,fract01(i*.65)*.76),WOOD,Basis(Vector3.RIGHT,-.45))
			bead(centre,-.152,.108,.504,.066,.048,LAKE,WOOD)
			bead(side*.526,-1.043,.076,.092,.161,.174,REED,WOOD)
		bead(0.,-.924,.064,1.457,.111,.231,REED,WOOD)
		bead(0.,-.854,.091,1.548,.066,.296,CHALK,WOOD)
		bead(0.,.906,.075,1.477,.147,.19,REED,WOOD)
		bead(0.,.92,.159,1.523,.046,.061,CHALK,WOOD)
		bead(0.,.963,.078,2.817,.029,.301,REED,ZINC)
		bead(0.,.94,.217,2.815,.052,.027,TARNISH,ZINC)
		# Old diamond vent in the attic; behind the slats is a recess.
		pose.origin=Vector3(-7.731,7.568,-.888)
		bead(0.,0.,.026,.665,.665,.063,DUST,ZINC,PI*.25)
		for i in range(-3,4):
			bead(0.,.089*i,.075,.81-.175*abs(i),.041,.074,REED,ZINC)
		for i in 4:
			var turn_by=PI*.25+i*PI*.5
			var corner=Vector2.from_angle(turn_by)*.347
			bead(corner.x,corner.y,.077,.087,.781,.121,WASH,WOOD,turn_by)

	func fract01(x: float) -> float:
		return x-floorf(x)

	func service():
		pose=Transform3D(FACADE,Vector3(-7.737,0,0))
		# Two old spurs converge on a single junction before the boxed meter.
		for offset in [0.,.045]:
			var wire=PackedVector3Array()
			for i in 38:
				var x=-6.41+i*.304
				var y=3.463-.147*absf(sin(x*1.29))+(x+1.)*.008
				wire.append(Vector3(x,y+offset,.044+offset))
			for side in [-1,1]:
				var a=wire[0 if side<0 else -1]
				var shoe=a+Vector3(.082*side,-.038,-a.z-.009)
				rod(a,shoe,.013,STEEL,ZINC,8)
				rod(shoe,shoe+ANGLE*.031,.053,TARNISH,ZINC,12)
			sweep(wire,.012 if offset==0. else .008,INK if offset==0. else TARNISH,ZINC)
		for x in [-4.86,-2.43,0.,2.43]:
			rod(Vector3(x,3.495,-.01),Vector3(x,3.495,.126),.034,REED,ZINC)
			rod(Vector3(x,3.495,.042),Vector3(x,3.495,.109),.044,CHALK,ZINC)
		for x in [-5.814,4.527]:
			var side=signf(x)
			var f=Vector3(x,0,.137)
			var catch=4.542 if side<0. else 4.19
			var path=PackedVector3Array([f+Vector3(0,.136,.215),f+Vector3(0,.208,.048),
				f+Vector3.UP*.275,f+Vector3.UP*(catch-.327),f+Vector3(side*.084,catch-.168,0),
				f+Vector3(side*.292,catch-.063,-.01),f+Vector3(side*.312,catch,-.065)])
			sweep(path,.058,WASH,ZINC,12)
			for y in [.319,1.462,2.941,3.456]:
				var a=f+Vector3.UP*y
				rod(a-Vector3.UP*.033,a+Vector3.UP*.033,.068,TARNISH,ZINC,14)
				box(a-ANGLE*.102,Vector3(.261,.046,.093),REED,ZINC)
				for sign_x in [-1.,1.]: stud(a+Vector3(sign_x*.106,0,-.035),.84)
			var inlet=path[-1]
			turn(inlet,[Vector2(.058,-.081),Vector2(.067,-.068),Vector2(.113,.006),Vector2(.115,.054)],STEEL,ZINC,14)
			var boot=path[0]
			var along=boot.direction_to(path[1])
			rod(boot-.007*along,boot+.028*along,.063,TARNISH,ZINC,14)
			rod(boot-.009*along,boot-.008*along,.052,INK,ZINC,14)
		# A battered meter cupboard. Its seal and both pipes end in the wall.
		pose.origin=Vector3(-7.737,1.582,-4.851)
		for sign_x in [-1.,1.]:
			var top=Vector3(.052*sign_x,1.891,.059)
			var foot=Vector3(.052*sign_x,-1.53,.059)
			rod(top,foot,.029,STEEL,ZINC)
			for h in [-.983,-.467,.615,1.491]:
				rod(Vector3(foot.x,h,.059),Vector3(foot.x,h+.069,.059),.038,TARNISH,ZINC)
		casting(Vector3(0,0,.151),Vector3(.65,.77,.305),.034,ZINC,DUST)
		casting(Vector3(0,0,.303),Vector3(.664,.786,.049),.033,ZINC,REED)
		bead(0.,.409,.162,.72,.031,.385,WASH)
		casting(Vector3(-.037,.122,.341),Vector3(.435,.238,.039),.035,ZINC,STEEL)
		casting(Vector3(-.037,.122,.363),Vector3(.384,.186,.014),.023,GLAZE,Color("303232"))
		for i in 10: bead(-.18+i*.032,.131,.373,.017,.049,.01,CHALK if i<8 else TARNISH,ZINC)
		for i in 7: bead(-.098,-.106-i*.032,.332,.311,.019,.015,DUST,ZINC)
		bead(.257,-.084,.364,.058,.19,.092,TARNISH)
		for x in [-.297,.297]:
			for y in [-.358,.358]: stud(Vector3(x,y,.337),1.1)
		turn(Vector3(.257,-.139,.412),[Vector2(.017,0),Vector2(.018,.009),Vector2(0,.012)],DARK,ZINC,12,FACE)

	func pump():
		pose=Transform3D(FACADE,Vector3(-7.737,3.006,2.69))
		# Refrigeration coils and drip line, with a loop to the rainwater pipe.
		sweep(PackedVector3Array([Vector3(-1.653,1.848,0.),Vector3(-1.653,1.849,.097),
			Vector3(-1.562,1.796,.122),Vector3(-1.442,1.582,.136),Vector3(-1.26,1.464,.148),
			Vector3(.498,1.447,.148),Vector3(.667,1.393,.148),Vector3(.769,1.263,.148),
			Vector3(.792,.219,.152),Vector3(.807,-.251,.166),Vector3(.736,-.302,.193),Vector3(.423,-.295,.215)]),.046,WASH,ZINC,12)
		for y in [.479,.993,1.223]:
			rod(Vector3(.789,y,.149),Vector3(.789,y+.037,.149),.054,TARNISH,ZINC)
			bead(.79,y,.071,.161,.042,.143,STEEL)
		for x in [-1.236,-.083,.531]:
			rod(Vector3(x,1.45,.149),Vector3(x+.035,1.45,.149),.053,TARNISH,ZINC)
			bead(x,1.45,.072,.047,.172,.152,STEEL)
		sweep(PackedVector3Array([Vector3(0,-.198,.136),Vector3(.517,-.285,.173),Vector3(.547,-.471,.117),
			Vector3(.548,-2.481,.081),Vector3(.571,-2.613,.091),Vector3(.601,-2.672,.136)]),.023,TARNISH,ZINC,8)
		for y in [-.728,-1.648,-2.491]: bead(.551,y,.056,.108,.032,.114,REED)
		for side in [-1.,1.]:
			bead(side*.414,-.413,.249,.076,.061,.576,STEEL)
			bead(side*.414,-.557,.017,.067,.681,.043,STEEL)
			rod(Vector3(side*.414,-.428,.443),Vector3(side*.414,-.831,.021),.03,REED,ZINC,6)
			stud(Vector3(side*.414,-.778,.046),1.13)
			bead(side*.414,-.368,.26,.084,.062,.197,DUST)
		casting(Vector3(0,0,.266),Vector3(1.166,.694,.435),.054,ZINC,CHALK)
		bead(.361,0,.484,.015,.626,.016,TARNISH)
		bead(.482,.192,.489,.149,.061,.017,DUST)
		for i in 10: bead(.478,.044-.026*i,.49,.133,.014,.021,STEEL)
		# A deep bezel surrounds the four pitched blades.
		var spindle=Vector3(-.132,.0,.489)
		turn(spindle,[Vector2(0,-.004),Vector2(.301,-.004),Vector2(.301,.001),Vector2(0,.001)],INK,ZINC,32,FACE)
		turn(spindle,[Vector2(.331,-.021),Vector2(.332,.033),Vector2(.326,.054),Vector2(.321,.065),Vector2(.302,.065),Vector2(.297,.058),Vector2(.296,0)],WASH,ZINC,36,FACE)
		for i in 7:
			var r=.096+.031*i
			turn(spindle,[Vector2(r+.004,.063),Vector2(r+.004,.072),Vector2(r-.004,.072),Vector2(r-.004,.063)],REED,ZINC,36,FACE)
		for i in 12:
			var a=TAU*i/12.
			var tip=Vector3(cos(a),sin(a),0)
			rod(spindle+tip*.061+ANGLE*.076,spindle+tip*.308+ANGLE*.07,.008,STEEL,ZINC,6)
		rod(spindle+ANGLE*.056,spindle+ANGLE*.089,.074,CHALK,ZINC,20)
		rod(spindle+ANGLE*.089,spindle+ANGLE*.094,.054,LAKE,ZINC,18)
		for x in [-.527,.527]:
			for y in [-.294,.294]: stud(Vector3(x,y,.484),1.09)

	func wheel():
		for i in 4:
			var spin=Basis(ANGLE,i*PI*.5)
			box(spin*Vector3(0,.137,0.),Vector3(.09,.178,.017),REED,ZINC,spin*Basis(Vector3.UP,.196))
			turn(spin*Vector3(.041,.213,0.),[Vector2(.072,-.007),Vector2(.08,.007),Vector2(.061,.009),Vector2(0,.009)],REED,ZINC,14,spin*Basis(Vector3.UP,.17)*FACE)

	func entry():
		# Retain the old timber door behind the closed expanding grate.
		rainwater()
		portico()
		rod(Vector3(-1.778,3.32,5.327),Vector3(-1.732,3.32,5.25),.012,STEEL,ZINC)
		rod(Vector3(-1.743,3.32,5.244),Vector3(-1.743,3.32,5.269),.076,TARNISH,ZINC,16)
		pose=Transform3D(Basis.IDENTITY,Vector3(-1.655,1.781,5.26))
		for s in [-1.,1.]:
			bead(s*.495,0,.074,.079,2.644,.163,REED)
			bead(0,s*1.256,.113,.976,.093,.098,STEEL)
			bead(0,s*1.068,.113,.97,.044,.037,REED)
			bead(0,s*.376,.098,.965,.027,.026,WASH)
			bead(0,s*.343,.098,.965,.021,.027,WASH)
			bead(s*.036,0,.092,.05,2.48,.08,REED)
			for i in 5:
				var x=s*(.047+i*.089)
				var truss=STEEL.lerp(REED,.359*i/5.)
				bead(x,0.,.057,.023,2.476,.035,truss)
				for j in 10:
					var k=(j%2)*2.-1.
					var mid=Vector3(x,1.127-j*.248,.109)
					var p=Vector3(k*.042,.124,0)
					rod(mid-p,mid+p,.009,truss,ZINC,6)
					if i!=0 and j%3==1:
						rod(mid+Vector3(.042,0,0),mid+Vector3(.042,0,.017),.018,TARNISH,ZINC,9)
		bead(0.,.041,.127,.376,.066,.049,REED)
		for x in [-.123,.108]:
			bead(x,.043,.163,.072,.101,.063,STEEL)
			stud(Vector3(x,.043,.195),.98)
		# Forged hasp and an offset brass padlock, not a usable knob.
		rod(Vector3(-.188,.054,.189),Vector3(.206,.054,.189),.017,WASH,ZINC,12)
		rod(Vector3(.023,.054,.189),Vector3(.023,.054,.26),.022,TARNISH,ZINC)
		var iron=PackedVector3Array()
		for i in 13:
			var angle=i*PI/12.
			iron.append(Vector3(.052*cos(angle),.009+.092*sin(angle),.236))
		sweep(iron,.013,DUST,ZINC,12)
		casting(Vector3(.0,-.052,.236),Vector3(.148,.145,.079),.019,COPPER,SUN)
		rod(Vector3(0,-.046,.276),Vector3(0,-.046,.283),.013,INK,ZINC)
		bead(0.,-.059,.281,.011,.033,.006,INK)
		# The garage has its own factory-era pulls and drip mould.
		pose=Transform3D.IDENTITY
		bead(-5.311,3.005,5.307,3.684,.083,.126,STEEL)
		for i in 15:
			bead(-5.31,.231+i*.188,5.248,3.476,.013,.033,DUST)
		for side in [-1.,1.]:
			var x=-5.311+side*.142
			bead(x,.803,5.274,.123,.321,.069,STEEL)
			stud(Vector3(x,.919,5.312),1.)
			stud(Vector3(x,.685,5.312),1.)
			sweep(PackedVector3Array([Vector3(x,.709,5.297),Vector3(x,.736,5.376),Vector3(x,.869,5.376),Vector3(x,.894,5.297)]),.014,TARNISH,ZINC)
		bead(-5.31,1.521,5.255,.042,2.839,.042,STEEL)
		for sheet in [Vector3(.731,2.02,.966),Vector3(2.631,2.02,2.011),Vector3(4.508,2.02,.963)]:
			for s in [-1.,1.]:
				bead(sheet.x+s*sheet.z*.5,2.,7.551,.072,2.256,.077,LAKE,WOOD)
				bead(sheet.x,2.012+s*1.105,7.571,sheet.z+.117,.086,.131,WASH,WOOD)
				bead(sheet.x,1.996+s*.742,7.651,sheet.z+.115,.048,.047,STEEL)
			for i in int(sheet.z/.15):
				var x=sheet.x-sheet.z*.5+.115+i*.151
				bead(x,2.01,7.644,.017,2.249,.039,STEEL)
		bead(2.614,.821,7.612,5.08,.076,.196,LAKE,WOOD)

func curtains() -> ArrayMesh:
	# Offsets taken from Glass, 001, 004, 005, 006, 007 and 008 respectively.
	var linen=SurfaceTool.new()
	linen.begin(Mesh.PRIMITIVE_TRIANGLES)
	for panel in [[-5.332,5.54,4.867,2.192,1.964,0.],[1.709,5.45,-6.692,1.918,1.915,PI],
		[5.745,5.48,.822,1.237,1.921,PI*.5],[5.747,1.948,.778,4.961,2.554,PI*.5],
		[2.654,1.948,7.171,5.121,2.501,0.],[-.514,1.96,6.362,1.231,2.441,-PI*.5],
		[1.705,5.506,7.198,2.297,1.922,0.]]:
		var at=Vector3(panel[0],panel[1],panel[2])
		var rotation=Basis(Vector3.UP,panel[5])
		var wide=float(panel[3]); var tall=float(panel[4])
		var n=ceili(34.*wide)
		for i in n:
			for uv in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var x=(uv.x+i)/n
				linen.set_normal(rotation.z)
				linen.set_uv(Vector2(x*wide*.73,uv.y))
				linen.add_vertex(at+rotation*Vector3((x-.5)*wide,(.5-uv.y)*tall,0.))
	linen.index()
	return linen.commit()

func _initialize():
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty():
		quit(2); return
	var errors=0
	if ResourceSaver.save(curtains(),dir.path_join("dormer.res"),ResourceSaver.FLAG_COMPRESS)!=OK: errors+=1
	for name in ["glazing","summer","rotor","entry"]:
		var b=Cast.new()
		match name:
			"glazing":
				b.gable()
				b.service()
			"summer": b.pump()
			"rotor": b.wheel()
			"entry": b.entry()
		var mesh=b.bake()
		mesh.resource_name="槐荫里 · 旧宿舍 "+name
		print("CAST ",name," groups=",mesh.get_surface_count()," ",mesh.get_aabb())
		if ResourceSaver.save(mesh,dir.path_join(name+".res"),ResourceSaver.FLAG_COMPRESS)!=OK: errors+=1
	quit(errors)
