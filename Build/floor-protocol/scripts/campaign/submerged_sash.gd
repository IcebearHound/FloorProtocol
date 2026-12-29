extends "res://scripts/campaign/casting_surface.gd"
## Cross sections are in the bridge wall's local metres. Each side of the
## bridge reuses the same soffit, numbered lantern and moving leaf extrusion.
## Nothing here takes a support grip or creates a physics surface.
const BRONZE=Color("cb955d")
const FERN=Color("4b706b")
const SOOT=Color("292e2b")

static func framework() -> ArrayMesh:
	var m=new()
	# Return flanges on both ends, capped drains and a bolted sill.
	for side in [-1,1]:
		var post=Vector3(side*2.977,1.156,.038)
		m.box(post,Vector3(.096,2.302,.084),SOOT,ZINC)
		m.box(post-Vector3.RIGHT*side*.035+Vector3.BACK*.047,Vector3(.016,2.13,.026),BRONZE,ZINC)
		m.box(post-Vector3.RIGHT*side*.051+Vector3.BACK*.01,Vector3(.026,2.132,.089),FERN,ZINC)
		for i in 8:
			var pin=Vector3(post.x+.011*side,.165+.269*i,.079)
			m.rod(pin,pin+Vector3.BACK*.017,.017,BRONZE,ZINC,6)
	m.box(Vector3(0.,.116,.024),Vector3(6.034,.177,.075),SOOT,ZINC)
	m.box(Vector3(0.,.201,.036),Vector3(6.048,.032,.089),FERN,ZINC)
	m.rod(Vector3(-3.,.215,.076),Vector3(3.,.215,.076),.013,BRONZE,ZINC,10)
	m.box(Vector3(0.,2.223,.045),Vector3(6.04,.158,.112),FERN,ZINC)
	m.box(Vector3(0.,2.184,.104),Vector3(6.05,.073,.029),SOOT,ZINC)
	m.rod(Vector3(-3.,2.142,.107),Vector3(3.,2.142,.107),.013,BRONZE,ZINC,10)
	for i in 29:
		var x=(i-14)*.199
		m.box(Vector3(x,.122,.063),Vector3(.127,.021,.006),Color("121915"),ZINC)
		m.box(Vector3(x,.134,.068),Vector3(.127,.008,.012),BRONZE,ZINC)
		m.box(Vector3(x,2.182,.12),Vector3(.151,.008,.009),Color("788781"),ZINC)
	return m.bake()

static func blade() -> ArrayMesh:
	var m=new()
	# Stepped waterproof seal and rounded safety bead. A polished grip is
	# screwed into the leading edge, not painted on the passenger image.
	m.box(Vector3(.012,.0,.027),Vector3(.022,1.876,.046),SOOT,ZINC)
	m.box(Vector3(.035,.0,.025),Vector3(.029,1.869,.039),Color("a39678"),ZINC)
	m.rod(Vector3(.025,-.932,.048),Vector3(.025,.932,.048),.007,BRONZE,ZINC,10)
	for y in [-.81,-.439,.083,.472,.841]:
		var pin=Vector3(.039,y,.043)
		m.rod(pin,pin+Vector3.BACK*.007,.007,Color("e3dbc7"),ZINC,7)
	var grip=PackedVector3Array([Vector3(.057,-.269,.014),Vector3(.057,-.269,.051),
		Vector3(.057,-.253,.073),Vector3(.057,-.236,.078),Vector3(.057,.065,.078),
		Vector3(.057,.079,.073),Vector3(.057,.094,.053),Vector3(.057,.094,.014)])
	m.sweep(grip,.011,Color("e3bc7c"),ZINC,10)
	for y in [-.269,.094]:
		var pin=Vector3(.057,y,.002)
		m.rod(pin,pin+Vector3.BACK*.027,.021,SOOT,ZINC,12)
	return m.bake()

static func lantern() -> ArrayMesh:
	var m=new()
	m.casting(Vector3.ZERO,Vector3(1.04,.18,.051),.033,ZINC,BRONZE)
	m.casting(Vector3(0.,0.,.028),Vector3(1.018,.156,.027),.027,ZINC,SOOT)
	m.casting(Vector3(0.,0.,.041),Vector3(.981,.126,.008),.017,ZINC,Color("251c16"))
	for s in [-1.,1.]:
		var pin=Vector3(.46*s,0.,.045)
		m.rod(pin,pin+Vector3.BACK*.006,.011,BRONZE,ZINC,8)
		m.box(Vector3(s*.392,.052,-.067),Vector3(.054,.061,.105),SOOT,ZINC)
	return m.bake()

static func fit(parent: Node3D,mesh: ArrayMesh,key: String) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.name=key
	node.mesh=mesh
	node.set_meta("optical_only",true)
	node.visibility_range_end=18.
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
