extends "res://scripts/campaign/casting_surface.gd"
## Wash basket near the emergency cupboard; the seam, towels and bent
## cane follow the actual outer profile rather than a billboard.
const NATURAL=Color("eed5a7")
const LOOM=Color("855738")
const HEMP=Color("c89760")
const TWILL=Color("6c7370")
const WINE=Color("a14742")
const INDIGO=Color("425879")
const SACK=12

func surface(finish: int) -> StandardMaterial3D:
	if finish!=SACK:return super.surface(finish)
	var film=super.surface(RUBBER)
	film.albedo_color=Color("7b8286")
	film.roughness=.346
	film.metallic_specular=.54
	film.cull_mode=BaseMaterial3D.CULL_DISABLED
	return film

func wicker():
	# Dark cotton liner, visible between strips. The alternating colour
	# of the weave is the narrow shadow under the adjacent strip.
	turn(Vector3.ZERO,[Vector2(.281,.008),Vector2(.289,.019),Vector2(.35,.494),Vector2(.361,.516),Vector2(.339,.515),Vector2(.315,.367),Vector2(.0,.354)],LOOM,CLOTH,40)
	for i in 34:
		var a=TAU*i/34.
		var ray=Vector3(cos(a),0,sin(a))
		var rot=Basis(Vector3.UP,-a)*Basis(Vector3.BACK,-.126)
		box(ray*.326+Vector3.UP*.263,Vector3(.012,.498,.017),NATURAL,WOOD,rot)
	for j in 16:
		use(WOOD)
		var y=.052+j*.028
		var r=.3+.127*y
		var tint=NATURAL.darkened(.105+.092*cos(8.*j))
		var parity=1 if j%2 else -1
		for h in [-.012,.008,.012]:
			for i in 68:
				var a=TAU*i/68.
				var n=Vector3(cos(a),0,sin(a))
				var weave=parity*cos(17.*a)
				var dark=.174*(.5-.5*weave)
				var lip=h>.009
				var p=Vector3.UP*(y+h)+n*(r+.009*weave-(.004 if lip else 0.))
				point(p,(n+Vector3.UP*(.68 if lip else -.12)).normalized(),tint.darkened(dark))
			if h>-.012:join(count-136,68)
	for i in [0,1]:
		var y=.017 if not i else .503
		var r=.306 if not i else .369
		turn(Vector3(0,y,0),[Vector2(r-.015,-.017),Vector2(r,-.015),Vector2(r+.008,-.008),Vector2(r+.009,.017),Vector2(r+.006,.025),Vector2(r-.003,.029),Vector2(r-.03,.021),Vector2(r-.031,-.013)],NATURAL,WOOD,48)
		turn(Vector3(0,y,0),[Vector2(r+.0092,-.006),Vector2(r+.0092,.003)],HEMP,WOOD,48)
	for sign_x in [-1.,1.]:
		for i in 3:
			var path=[]
			for j in 13:
				var t=PI*j/12.
				path.append(Vector3(sign_x*(.326+.014*sin(t)+i*.009),.448+.169*sin(t),.151*cos(t)))
			tube(path,.007,NATURAL,WOOD)
	for i in 4:
		var at=Vector3(.158,0,0).rotated(Vector3.UP,PI*.5*i+.3)+Vector3.UP*(.405+.041*i)
		soft(at,Vector3(.348,.162,.26),.098,[INDIGO,TWILL,IVORY,WINE][i],CLOTH,Basis.from_euler(Vector3(-.12,i*1.37,.138*i)),.062)
	sheet()

func sheet():
	# Double selvedge returning over the near rim. Transverse waves
	# become deeper on the hanging end as it loses support.
	var path=[Vector2(-.246,.528),Vector2(-.191,.586),Vector2(-.061,.624),Vector2(.042,.617),Vector2(.162,.642),
		Vector2(.221,.627),Vector2(.31,.577),Vector2(.374,.556),Vector2(.393,.537),Vector2(.396,.475),
		Vector2(.381,.382),Vector2(.372,.341),Vector2(.371,.323),Vector2(.367,.302),Vector2(.365,.285),Vector2(.363,.246)]
	use(CLOTH)
	for i in path.size():
		var p=path[i]
		var d=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var face=Vector3(0,d.x,-d.y)
		var col=INDIGO if i in [11,12,14] else Color("fff3df")
		for j in 21:
			var t=j*.05
			var fold=.009*sin(t*24.+p.x*7.)+.006*sin(t*37.-i*.132)
			var slope=.782*cos(t*24.+p.x*7.)+.6*cos(t*37.-i*.132)
			var at=Vector3(-.066+.292*(t-.5),p.y,p.x)+face*fold
			var edge=.009*cos(t*12.+.5)
			at.y+=edge
			point(at,(face-Vector3.RIGHT*slope).normalized(),col.darkened(.092*(1.-cos(t*24.+p.x*7.))))
		if i:join(count-42,21,false)

# A tucked bottom, low creases and a pinched knot. Radius varies along
# each radial fold so highlighted edges do not run straight to the floor.
func crease(p: Vector2,a: float) -> Vector3:
	var t=p.y
	var twist=.37*sin(9.*t)
	var rib=sin(11.*a+twist)
	var ripple=.079*sin(3.*a+t*3.)+.052*cos(7.*a-t*17.)-.025*pow(rib+1.,2.)
	ripple+=smoothstep(.21,.51,t)*(.09*cos(18.*a+twist)+.054*sin(27.*a-t*11.))
	var r=p.x*(1.+ripple)
	var bend=smoothstep(.07,.68,t)
	var wrinkle=.009*cos(5.*a-t*7.)+.006*sin(14.*a+t*22.)
	return Vector3(r*cos(a)+.076*bend,t+wrinkle*smoothstep(.03,.12,t),.954*r*sin(a)-bend*.056)

func sack():
	var profile=[Vector2(.126,0),Vector2(.223,0.),Vector2(.259,.012),Vector2(.297,.07),Vector2(.286,.113),
		Vector2(.294,.162),Vector2(.311,.233),Vector2(.315,.272),Vector2(.298,.332),Vector2(.254,.431),
		Vector2(.228,.466),Vector2(.17,.527),Vector2(.078,.57),Vector2(.039,.596),Vector2(.057,.627),
		Vector2(.088,.649),Vector2(.111,.712)]
	use(SACK)
	for j in profile.size():
		for i in 72:
			var a=TAU*i/72.
			var tangent=crease(profile[j],a+.021)-crease(profile[j],a-.021)
			var up=crease(profile[mini(j+1,profile.size()-1)],a)-crease(profile[maxi(0,j-1)],a)
			var shade=Color("565d5f").darkened(.12+.11*cos(11.*a)+.049*sin(6.*a+11.*profile[j].y))
			point(crease(profile[j],a),up.cross(tangent).normalized(),shade)
		if j:join(count-144,72)
	var tie=Vector3(.071,.6,-.054)
	turn(tie,[Vector2(.057,-.014),Vector2(.058,-.009),Vector2(.052,.009),Vector2(.055,.016)],WINE,CLOTH)
	soft(tie+Vector3(.054,0,.015),Vector3(.062,.031,.052),.018,WINE,CLOTH,Basis(Vector3.UP,.6))
	tube([tie+Vector3(.066,0,.015),tie+Vector3(.142,-.019,.018),tie+Vector3(.181,-.064,.004)],.006,WINE,CLOTH)
	tube([tie+Vector3(.066,0,.015),tie+Vector3(.112,.012,.059),tie+Vector3(.117,-.012,.094),tie+Vector3(.093,-.024,.089),tie+Vector3(.066,0,.015)],.006,WINE,CLOTH)

static func install(home: Node3D,visual: Node3D,layer: int):
	if home.has_node("Willow"):return
	var hamper=new(); hamper.wicker()
	var basket=hamper.mount(home,"Willow",layer,11.)
	basket.position=Vector3(4.12,3.79,2.281)
	basket.rotation.y=PI-.31
	var tied=new(); tied.sack()
	var bag=tied.mount(home,"Twine",layer,13.)
	bag.position=Vector3(2.821,.453,-2.731)
	bag.rotation.y=PI*.76
	for name in ["Basket_01","Dirty _clothes_01","Garbage_bags_001"]:visual.get_node(name).hide()
