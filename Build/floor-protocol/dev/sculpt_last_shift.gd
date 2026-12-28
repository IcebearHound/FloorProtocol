extends "res://dev/sculpt_airless.gd"
## Contact-only detail. The four uniforms are deliberately plain until
## they get close. The individual ceramic hooks do not exist on patrol.
const ENAMEL=Color("c7b69c")
const SICK=Color("736859")
const BLOOM=Color("88443e")

# A changing section along each crooked nail, finger or wire. Carry the
# normal frame with the bend rather than capping a cylinder at each joint.
func segment(path: Array,radii: Array,pigment: Array,finish: int,steps:=14,flat:=1.):
	use(finish)
	var u=Vector3.RIGHT
	for j in path.size():
		var axis=(path[mini(j+1,path.size()-1)]-path[maxi(0,j-1)]).normalized()
		if absf(axis.dot(u))>.97: u=Vector3.UP
		var across=u.cross(axis).normalized()
		u=axis.cross(across).normalized()
		for i in steps:
			var angle=TAU*i/steps
			var rib=1.+.054*sin(angle*4.+j*.4)
			var radial=u*cos(angle)+across*sin(angle)*flat
			point(path[j]+radial*radii[j]*rib,radial.normalized(),pigment[j])
		if j: join(count-steps*2,steps)
	cap(count-steps*path.size(),steps,false)
	cap(count-steps,steps,true)

func clinch():
	# Opposed thumb, sunken palm, four extensor cords and receded cuticles.
	egg(Vector3(-.003,-.046,.002),Vector3(.052,.058,.018),WAX,SKIN,Basis(Vector3.BACK,-.1),28)
	egg(Vector3(.026,-.042,-.004),Vector3(.024,.048,.021),ENAMEL,SKIN,Basis(Vector3.BACK,-.26),18)
	turn(Vector3.ZERO,[Vector2(.026,-.065),Vector2(.029,-.025),Vector2(.024,.019),Vector2(.013,.028)],WAX,SKIN,24)
	for i in 5:
		var f=i-1.5
		var x=f*.0247
		var p=Vector3(x,-.083+.006*absf(f),0.)
		var a=p+Vector3(x*.67,-[.058,.083,.091,.076,.05][i],.011+.021*cos(i*1.6))
		var b=a+Vector3(x*.21-.009,-.041,-.04)
		var c=b+Vector3(.003,-.011,-.029)
		var root=Vector3(.22*x,-.009,.006)
		if i==4:
			root=Vector3(.013,.002,0)
			p=Vector3(.041,-.039,-.006)
			a=Vector3(.081,-.071,-.032)
			b=Vector3(.091,-.101,-.064)
			c=Vector3(.088,-.107,-.095)
		var edge=Vector3.BACK
		var v=(p+a)*.5+edge*.003
		var w=(a+b)*.5+edge*.005
		segment([root,p.lerp(root,.27),p,v,a.lerp(v,.24),a,w,b,c],
			[.015,.012,.014,.009,.011,.014,.0094,.0103,.0087],
			[WAX,ENAMEL,BLOOM,WAX,WAX,SICK,ENAMEL,BLOOM,WET],SKIN)
		var vein=PackedVector3Array([root+edge*.015,p.lerp(root,.5)+edge*.018,p+edge*.013,v+edge*.009,a+edge*.013,w+edge*.009,b+edge*.0098])
		sweep(vein,.0016,SICK,LASH,6)
		for j in 3:
			var pinch=a.lerp(w,.16+j*.13)+edge*(.012-j*.00068)
			rod(pinch+Vector3.LEFT*.006,pinch+Vector3.RIGHT*.006,.00085,WET,LASH,5)
		var nail=c+Vector3(x*.181,.008,-.037)
		segment([b+edge*.004,c,nail,nail+Vector3(-.004,.018,-.019),nail+Vector3(-.009,.039,-.025)],
			[.009,.011,.0078,.0042,.00035],[GUM,VOID,WET,COAL,WET],LASH,14,.54)
		for j in [-1.,1.]:
			var side=Vector3.RIGHT*j*.009
			rod(p+side,p+side*.91+Vector3.UP*.04,.0014,Color("8a715d"),SKIN,6)
	for i in 4:
		var root=Vector3(.031-.015*i,-.009,.023)
		sweep(PackedVector3Array([root,root+Vector3(-.004,-.023,-.002),root+Vector3(.007,-.046,-.002)]),.00094,WOUND,SKIN,6)

func blister():
	# The eyeball itself. The corneal glints turn with the punctured papers.
	egg(Vector3.ZERO,Vector3(.037,.036,.028),Color("ab9672"),SKIN,Basis.IDENTITY,32)
	egg(Vector3(0,0,.013),Vector3(.032,.032,.02),Color("190f10"),GLAZE,Basis.IDENTITY,32)
	for i in 78:
		var a=TAU*i/78.
		var d=Vector3(cos(a),sin(a),0.)
		var tone=Color("c57634").lerp(Color("45221c"),rng.randf())
		rod(d*.021+Vector3.BACK*.0295,d*.012+Vector3.BACK*.032,rng.randf_range(.00029,.00086),tone,GLAZE,5)
		if i%3==0:
			sweep(PackedVector3Array([d*.034+Vector3.BACK*.011,d.rotated(Vector3.BACK,.05)*.032+Vector3.BACK*.015,d*.029+Vector3.BACK*.021]),.00038,WOUND,LASH,5)
	egg(Vector3(0,0,.029),Vector3(.013,.015,.007),VOID,LASH,Basis.IDENTITY,26)
	egg(Vector3(.002,-.001,.036),Vector3(.0028,.0022,.001),Color("cb8248"),EYE)
	egg(Vector3(-.009,.009,.035),Vector3(.0019,.0027,.001),Color.WHITE,EYE)
	egg(Vector3(-.015,.007,.033),Vector3(.0007,.0012,.001),BONE,EYE)

func ragged_socket():
	egg(Vector3.ZERO,Vector3(.052,.047,.025),VOID,SCRIM,Basis.IDENTITY,26)
	for i in 23:
		var a=TAU*i/23.
		var out=Vector3(cos(a),sin(a),0.)
		var point_=out*Vector3(.039,.033,1.)
		egg(point_+Vector3.BACK*.011,Vector3(.012,.0075,.009),WOUND.lerp(BLOOM,rng.randf()),GLAZE,Basis(Vector3.BACK,a+.04),12)
		var far=point_*rng.randf_range(1.37,1.94)
		var b=far.rotated(Vector3.BACK,.14)+Vector3.FORWARD*.009
		var m=point_*1.24+Vector3.BACK*.016
		var e=m.lerp(b,.64)+Vector3.BACK*.006
		segment([point_+Vector3.BACK*.015,m,e,b],[.0034,.002,.0012,.00032],[WET,WOUND,COAL,WET],LASH,8)
		if i%2==0:
			var v=m+out*.01+Vector3.BACK*.007
			segment([point_+Vector3.BACK*.013,m,v,v+out.rotated(Vector3.BACK,-.44)*.008+Vector3.BACK*.006],[.003,.0018,.0009,.00018],[BLOOM,SICK,WAX,ENAMEL],SKIN,7)
	for j in 3:
		var circle=PackedVector3Array()
		for i in 64:
			var a=TAU*i/63.
			circle.append(Vector3((.039+.003*j)*cos(a),(.030+.003*j)*sin(a),.017+.002*sin(a*7.+j)))
		sweep(circle,.002,BLOOM if j else WET,GLAZE,7)

func rack():
	# One half of a biting seam. Turn it over and stagger the two sets.
	for n in 4:
		var cord=PackedVector3Array()
		for i in 29:
			var u=i/14.-1.
			cord.append(Vector3(u*.101,.006+.006*n-.025*u*u,.013-.019*u*u+.003*sin(11.*u+n)))
		sweep(cord,.007,WOUND.lerp(BLOOM,n*.23),GLAZE,9)
	for i in range(-8,9):
		var x=i*.0119
		var root=Vector3(x,.003-.027*x*x*100.+.002*cos(5.2*i),.019-.021*x*x*100.+.002*sin(4.7*i))
		var length=rng.randf_range(.022,.041)+(.021 if i in [-4,-5,6] else 0.)
		var tip=root+Vector3(-x*.12+.003*cos(i*1.7),-length,-.005+rng.randf_range(-.005,.005))
		egg(root,Vector3(.0084,.012,.0076),BLOOM.lerp(GUM,.44+.35*sin(i*4.7)),GLAZE,Basis.IDENTITY,12)
		segment([root,root.lerp(tip,.28)+Vector3.BACK*.004,root.lerp(tip,.75)+Vector3.BACK*.003,tip],
			[.0033,.0067,.0042,.0007],[GUM,WAX,ENAMEL,BONE],SKIN,12)
		if i%2:
			var b=root+Vector3.FORWARD*.016
			segment([b,b+Vector3.DOWN*.015,b+Vector3(-.004,-.036,.003)],[.0041,.0033,.0003],[WET,SICK,WAX],SKIN,9)

func tongue():
	segment([Vector3.ZERO,Vector3(.003,-.008,.019),Vector3(.012,-.021,.053),Vector3(.017,-.019,.081),Vector3(.007,.01,.109),Vector3(-.007,.032,.126),Vector3(-.016,.041,.138)],
		[.0042,.0084,.006,.0047,.0038,.0031,.00039],[WET,GUM,BLOOM,WOUND,WET,COAL,BLOOM],GLAZE,16,.73)
	for i in 4:
		var q=Vector3(.003,-.008,.019).lerp(Vector3(.012,-.021,.053),i/3.)
		segment([q,q+Vector3(.003,.008,0),q+Vector3(.009,.016,-.004)],
			[.0027,.0017,.0002],[BLOOM,SICK,WAX],SKIN,6)

func struts():
	# A second set of fibres bridges the lip corners. The rows of
	# teeth stay rigid while the strips stretch and go translucent-thin.
	for s in [-1.,1.]:
		for i in 14:
			var x=s*(.061+.0028*i)
			var z=.011+.012*sin(i*4.7)
			var a=Vector3(x,.056,z)
			var b=Vector3(x+.009*sin(i*1.6),-.056,z+.005)
			var mid=a.lerp(b,.57)+Vector3(-.014*s,.004,-.006)
			var col=GUM.lerp(WET,rng.randf())
			segment([a,a.lerp(mid,.57),mid,mid.lerp(b,.45),b],
				[.0061,.0026,.0014,.003,.006],[WOUND,col,BLOOM,col,WOUND],GLAZE,7)
		for i in 3:
			var a=Vector3(s*(.033+i*.012),.064,.031+.006*cos(i*4.))
			var b=Vector3(s*(.02+i*.018),-.064,.036)
			var mid=a.lerp(b,.62)+Vector3(-.006*s,.004,.001)
			var glaze=Color("bc806d")
			segment([a,a.lerp(mid,.34),mid,mid.lerp(b,.83),b],
				[.0024,.00048,.00031,.00051,.0019],[GUM,glaze,WAX,glaze,GUM],GLAZE,7)
