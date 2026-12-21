extends "res://scripts/campaign/residential_mesh.gd"
## The broken light is still part of a two-leaf window. Generate clockwise
## fracture fans in the local YZ plane. Faces, dark green thickness and the
## whitish reverse bevel are drawn separately; no screen-space refraction.
const SHEET=0
const BREAK=1
const GLARE=2
const FROST=Color("d4f9ec")
const GREEN=Color("427977")
const OPEN=Vector3(0,-.26,.38)
const FALL=.91
var random=RandomNumberGenerator.new()

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(PAINT)
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.roughness=.16
	if finish==SHEET:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic=.23
		m.metallic_specular=.68
	elif finish==GLARE:
		m.emission_enabled=true; m.emission=Color("acdddf"); m.emission_energy_multiplier=.36
	return m

func facet(a: Vector3,b: Vector3,d: Vector3,tint: Color,mat: int):
	var n=(d-a).cross(b-a)
	if n.length_squared()<.00000000001: return
	n=n.normalized()
	use(mat)
	for v in [a,b,d]: point(v,n,tint)
	tri(count-3,count-2,count-1)

func edge(a: Vector3,b: Vector3,normal: Vector3):
	var shin=normal*.006
	var lip=shin*.27
	var height=normal.cross((b-a).normalized())*.002
	facet(a,b,b+shin,GREEN,BREAK)
	facet(a,b+shin,a+shin,GREEN,BREAK)
	facet(a+lip+height,b+lip,b-lip,FROST,GLARE)
	facet(a+lip+height,b-lip,a-lip,FROST,GLARE)

func score(a: Vector3,b: Vector3,width: float):
	var across=Vector3.RIGHT.cross((b-a).normalized())*width
	var back=Vector3.LEFT*.0028
	facet(a+across+back,b+back,a+back,FROST,GLARE)
	facet(a+back,b+back,a-across+back,GREEN,BREAK)

func cut(bound: Vector2,right: bool):
	var center=OPEN if right else Vector3(0,-.082,-.31)
	var x0=.021 if right else -bound.x
	var x1=bound.x if right else -.021
	var bank=[Vector3(0,-bound.y,x0),Vector3(0,-bound.y,x1),Vector3(0,bound.y,x1),Vector3(0,bound.y,x0)]
	var root=[]
	var tear=[]
	for side in 4:
		var end=bank[(side+1)%4]
		var steps=15 if side%2 else 8
		for j in steps:
			var u=(j+random.randf_range(-.24,.24) if j else 0.)/steps
			var on_edge=bank[side].lerp(end,u)
			var part=random.randf_range(.47,.91)
			if right:
				part=random.randf_range(.67,.95)
				if j%5==1: part-=.23
				if side==0 and j in [3,4]: part=.986
			elif j%5==2: part-=.25
			var tip=center.lerp(on_edge,part)
			tip.x=random.randf_range(-.012,.01)
			root.append(on_edge)
			tear.append(tip)
	for i in root.size():
		var j=(i+1)%root.size()
		var a=root[i]; var b=root[j]; var p=tear[i]; var q=tear[j]
		var tint=Color("82b8c2") if i%3 else Color("b6d1d5")
		tint.a=random.randf_range(.13,.32)
		facet(a,p,q,tint,SHEET)
		facet(a,q,b,tint,SHEET)
		edge(p,q,Vector3.RIGHT)
		var split=p.lerp(a,random.randf_range(.31,.84))
		score(p,split,.0024)
		if i%5==0: score(split,a,.0015)
		if i%2==1:
			var seam=split.lerp(b.lerp(q,.4),.62)
			score(split,seam,.0016)
			score(seam,q.lerp(b,.63),.0011)

func debris(extent: float,tile: int):
	# Several chips share each ballistic path. No cosmetic body can stop a
	# visitor or block the sweep interaction while the boards are in place.
	for i in 8:
		var span=extent if i==0 else random.randf_range(.009,.046)
		var n=3 if i%3 else 5
		var offset=Vector3(random.randf_range(-.088,.088),.0007*(i+1),random.randf_range(-.092,.092))
		var ring=[]
		for j in n:
			var a=TAU*(j+random.randf_range(-.18,.18))/n+tile*1.61
			var ratio=random.randf_range(.64,1.)
			ring.append(offset+Vector3(cos(a)*ratio*span,random.randf_range(0.,.002),sin(a)*span*.54))
		for j in range(1,n-1):
			facet(ring[0],ring[j],ring[j+1],Color(.45,.81,.88,.52),SHEET)
		for j in n: edge(ring[j],ring[(j+1)%n],Vector3.UP)
		score(ring[0]+Vector3.UP*.004,ring[1]+Vector3.UP*.004,.002)

class Sill extends Node3D:
	var loose=Node3D.new()
	var fall=[]
	var flying=false
	var impact: Vector3

	func settle():
		for data in fall:
			data.pack.position=data.to
			data.pack.rotation=Vector3.ZERO
		flying=false

	func update(broken: bool,clean: bool,impulse: bool,elapsed: float):
		visible=broken; loose.visible=broken and not clean
		if impulse and loose.visible: flying=true
		if not flying: return
		if not loose.visible or elapsed>=FALL:
			settle()
			return
		for data in fall:
			var u=clampf((elapsed-data.delay)/data.time,0,1)
			var ricochet=sin(PI*clampf((u-.81)/.19,0.,1.))
			var f=minf(1.,u/.81)
			var at=data.from.lerp(data.to,u)
			at.y=lerpf(data.from.y,data.to.y,f*f)+.09*ricochet
			data.pack.position=at
			data.pack.rotation=data.spin*(1.-f)

static func make(root: Node3D,frame: AABB,ground: float) -> Sill:
	var sill=Sill.new()
	sill.name="ShearedEdges"; root.add_child(sill)
	sill.position=frame.get_center()
	sill.impact=sill.to_global(OPEN)
	var sheet=new(); sheet.random.seed=75038
	var bounds=Vector2(frame.size.z*.5-.034,frame.size.y*.5-.037)
	for right in [false,true]: sheet.cut(bounds,right)
	var rim=sheet.mount(sill,"CrackedReturns",1,21.)
	rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sill.loose.name="SideWindowFragments"; sill.add_child(sill.loose)
	var rng=sheet.random
	for k in 11:
		var chip=new(); chip.random=rng
		chip.debris(rng.randf_range(.067,.145),k)
		var pack=chip.mount(sill.loose,"Splinters"+str(k+1),1,13.)
		pack.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var z=rng.randf_range(-.08,.08)+(k/10.-.5)*(frame.size.z-.46)
		var destination=Vector3(rng.randf_range(-1.036,-.34),ground+.001-frame.get_center().y,z)
		var origin=Vector3(0,rng.randf_range(-.54,.41),z*.6+OPEN.z*.4)
		var spin=Vector3(rng.randf_range(-3.,3.),rng.randf_range(-2.,2.),rng.randf_range(-5.,4.))
		sill.fall.append({"pack":pack,"from":origin,"to":destination,"spin":spin,
			"delay":rng.randf_range(0.,.13),"time":rng.randf_range(.51,.76)})
	sill.settle()
	return sill
