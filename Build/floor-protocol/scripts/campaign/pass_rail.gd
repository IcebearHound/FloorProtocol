extends "res://scripts/campaign/casting_surface.gd"
## SAFE-07, canteen. Eight inset hot pads and a clear centre slide.
## The relief of the morning scale is exactly the additional height
## of the disputed serving. It only appears with the morning ledger.
const BLACK=Color("303940")
const CREAM=Color("fff2cd")
const BOTTLE=Color("65867b")
const PORCELAIN=Color("e9e7ce")
const SERVICE=Vector3(0,.990,-5.)
const EXTRA=Vector3(-.242,1.004,-4.821)
const COUNTER=Vector3(0,.990,-4.548)
const FOOT=.035
const TOP=.955
const RADIUS=.135
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")

static func well(slot: int) -> Vector3:
	var x=[-.367,.367,-.725,.725][slot%4]
	return SERVICE+Vector3(x,0,-.326+floorf(slot/4.)*.308)

static func pass_at(start: Vector3,t: float) -> Vector3:
	# Vertically outside the other bowls until we reach the slide.
	# In particular the rear servings used to cut through the front row.
	var lift=smoothstep(.22,.305,t)*(1.-smoothstep(.475,.56,t))
	var x=lerpf(start.x,0.,smoothstep(.269,.509,t))
	var z=lerpf(start.z,SERVICE.z-.161,smoothstep(.28,.51,t))
	var carried=Vector3(x,start.y+.152*lift,z)
	return carried.lerp(COUNTER,smoothstep(.56,.929,t))

func stove():
	# Deep rounded returns hide the timber of the donated trestle.
	soft(Vector3(0,.912,0),Vector3(2.012,.076,1.17),.038,IVORY,IRON)
	soft(Vector3(0,.943,0),Vector3(2.012,.0235,1.173),.035,LIGHT,ZINC)
	soft(Vector3(0,.889,0),Vector3(2.007,.023,1.164),.035,INK,RUBBER)
	soft(Vector3(0,.858,0),Vector3(2.,.05,1.155),.027,BOTTLE,IRON)
	for side in [-1,1]:
		var rail=Vector3(.968*side,.959,0)
		for dz in [-.449,.441]:
			turn(rail+Vector3(0,0,dz),[Vector2(.026,-.008),Vector2(.023,.006),Vector2(.016,.009),Vector2(.014,.051)],SHADE,METAL,16)
		rod(rail+Vector3(0,.044,-.462),rail+Vector3(0,.044,.453),.014,IVORY,METAL,16)
		rod(rail+Vector3(0,.044,-.275),rail+Vector3(0,.044,.27),.018,Color("9a7560"),WOOD,16)
		for dx in [-.068,.068]:
			rod(rail+Vector3(0,.044,dx),rail+Vector3(0,.044,dx+.011),.019,BRASS,METAL,16)
	# Glazed, flat hob. A lip would stop the next bowl.
	for i in 8:
		var mid=well(i)-SERVICE+Vector3.UP*TOP
		turn(mid,[Vector2(.138,-.0018),Vector2(.138,-.00012),Vector2(.132,0),Vector2(0.,0.)],BLACK,GLAZE,40)
		for r in [.089,.124]:
			turn(mid,[Vector2(r+.003,.0003),Vector2(r,.0003)],Color("ac9071"),PAINT,40)
		var side=signf(mid.x)
		# Meter slot in the top beside each plate. It stays with the hob.
		casting(Vector3(mid.x+side*.16,.943,mid.z),Vector3(.026,.032,.081),.01,RUBBER)
	# Chamfered drip line lets the bowl slide all the way to the lip.
	for side in [-1,1]:
		for j in 5:
			soft(Vector3(side*(.666+.026*j),.957,.324),Vector3(.011,.006,.255),.005,SHADE,METAL)
		soft(Vector3(side*.681,.957,-.518),Vector3(.39,.007,.022),.01,INK,RUBBER)
		for i in 5:
			soft(Vector3(side*(.527+i*.077),.960,-.518),Vector3(.036,.003,.012),.005,CREAM,METAL)
	# The front panel folds round the two existing legs and their collision.
	casting(Vector3(0,.474,.478),Vector3(1.938,.773,.141),.045,IRON,BOTTLE)
	casting(Vector3(0,.468,.551),Vector3(1.867,.679,.034),.037,ZINC,SHADE)
	casting(Vector3(0,.465,.571),Vector3(1.792,.632,.023),.033,IRON,BOTTLE)
	casting(Vector3(0,.558,.593),Vector3(.752,.225,.03),.047,IRON,CREAM)
	for side in [-1.,1.]:
		casting(Vector3(side*.687,.507,.589),Vector3(.335,.397,.026),.026,ZINC,BLACK)
		for n in 9:
			# Air louvers alternate shade and highlight at grazing angles.
			box(Vector3(side*.687,.355+.038*n,.607),Vector3(.305,.018,.023),SHADE,ZINC,Basis(Vector3.RIGHT,.413))
		for y in [.181,.762]:
			stud(Vector3(side*.873,y,.582),.86)
	rod(Vector3(-.81,.243,.629),Vector3(.81,.243,.629),.021,SHADE,ZINC,16)
	for x in [-.78,.78]:
		rod(Vector3(x,.243,.57),Vector3(x,.243,.633),.026,BRASS,COPPER,16)

func scale_pan():
	turn(Vector3.ZERO,[Vector2(.151,0.),Vector2(.151,.004),Vector2(.144,.006),Vector2(.144,.01),Vector2(.139,.014),Vector2(0,.014)],SHADE,ZINC,42)
	turn(Vector3.ZERO,[Vector2(.126,.0144),Vector2(.121,.0144)],BLACK,PAINT,42)
	turn(Vector3.ZERO,[Vector2(.063,.0143),Vector2(0.,.0143)],Color("b4ada1"),GLAZE,32)
	# Return under the clipboard. No top-heavy tablet balanced on its edge.
	for dx in [-.135,.135]:
		var toe=Vector3(.56+dx,.005,.036)
		rod(toe+Vector3(0,0,-.129),toe+Vector3(0,0,.051),.005,BLACK,RUBBER)
		rod(toe+Vector3(0,0,-.122),toe+Vector3(0,.217,-.032),.006,BRASS,METAL)

func apothecary():
	# Glazed amber bottles on a narrow zinc tray. Roll the label 220°
	# around the actual radius instead of hanging a card in the air.
	soft(Vector3(0,.003,0),Vector3(.388,.006,.258),.03,SHADE,ZINC)
	for i in 3:
		pose=Transform3D(Basis(Vector3.UP,.161-i*.263),Vector3(.124*(i-1),.006,.04 if i==1 else -.041))
		turn(Vector3.ZERO,[Vector2(.039,0),Vector2(.047,.007),Vector2(.051,.019),Vector2(.051,.16),Vector2(.048,.174),Vector2(.04,.181),Vector2(.026,.19),Vector2(.026,.213)],Color(["683c20","673724","245a54"][i]),GLAZE,22)
		for strip in [[.033,.048,CREAM],[.048,.058,Color("94351e")],[.058,.12,CREAM],[.12,.138,Color("94351e")],[.138,.142,CREAM]]:
			use(PAINT)
			var start=count
			for h in [strip[0],strip[1]]:
				for j in 21:
					var theta=(j-10)*.211
					var n=Vector3(sin(theta),0,cos(theta))
					point(n*.0514+Vector3.UP*h,n,strip[2])
			# Arc goes from negative X to positive X, around +Z.
			for j in 20:
				var v=start+j
				tri(v,v+21,v+22); tri(v,v+22,v+1)
		for dim in [Vector3(.029,.009,.001),Vector3(.009,.032,.001)]:
			box(Vector3(0,.089,.052),dim,Color("8c3526"))
		turn(Vector3.ZERO,[Vector2(.028,.193),Vector2(.032,.197),Vector2(.032,.228),Vector2(.029,.232),Vector2(0.,.232)],IVORY,IRON,24)
		for j in 19:
			var a=TAU*j/19.
			box(Vector3(.032*sin(a),.212,.032*cos(a)),Vector3(.003,.024,.002),LIGHT,GLAZE,Basis(Vector3.UP,a))
	pose=Transform3D.IDENTITY

func cradle():
	casting(Vector3(0,-.01,-.013),Vector3(.485,.338,.125),.04,JADE,SHADE)
	casting(Vector3(0,0,.04),Vector3(.469,.301,.054),.033,ZINC)
	for x in [-.173,.173]:
		soft(Vector3(x,-.151,0),Vector3(.071,.018,.193),.02,BLACK,RUBBER)
		for y in [-.121,.124]: stud(Vector3(x*1.19,y,.071),.51)
		rod(Vector3(x,.147,.008),Vector3(x,.177,.008),.016,BLACK,METAL)
	casting(Vector3(0,.172,0),Vector3(.262,.052,.076),.013,RUBBER)

func jotter():
	# Board, sheet and signature still move as a unit.
	casting(Vector3(0,-.004,-.181),Vector3(.22,.035,.044),.01,ZINC)
	for side in [-1.,1.]:
		var x=side*.084
		rod(Vector3(x,.015,-.183),Vector3(x,.036,-.183),.007,BRASS,METAL,12)
		rod(Vector3(x,.033,-.183),Vector3(x,.033,-.141),.006,BRASS,METAL)
	rod(Vector3(-.086,.033,-.141),Vector3(.086,.033,-.141),.008,BRASS,METAL)

var pilots=[]
var ghost: MeshInstance3D

func install(ward,c):
	var map=c.map
	map.get_node("office_mug").hide()
	for node in map.get_children():
		if node is MeshInstance3D and node.position.is_equal_approx(Vector3(0,.935,-5)):
			node.hide()
		elif node is Label3D and node.text=="03  /  配餐台":
			node.hide()
	stove()
	var body=attach(ward,"BainMarie")
	body.position=Vector3(0,0,-5)
	Print.pass_plate(ward)
	# Each indicator follows a particular physical bowl as it leaves.
	var lens=StandardMaterial3D.new()
	lens.albedo_color=Color("ffc26c"); lens.emission_enabled=true
	lens.emission=Color("ff7b25"); lens.emission_energy_multiplier=1.4
	var lamp=BoxMesh.new(); lamp.size=Vector3(.011,.004,.041); lamp.material=lens
	for i in 8:
		var at=well(i)
		var node=MeshInstance3D.new()
		node.mesh=lamp; node.position=at+Vector3(signf(at.x)*.16,-.03,0.)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ward.add_child(node); pilots.append(node)
	var mat=new(); mat.scale_pan()
	var scale=mat.attach(ward.vacant,"Thirteen")
	scale.position=EXTRA-Vector3.UP*(FOOT+.014)
	# When the log claims the other diner took the bowl, steam is all
	# that's left on the empty scale. Taking the paper alone leaves it cold.
	ghost=plume()
	ghost.name="AfterHeat"
	ward.vacant.add_child(ghost); ghost.position=EXTRA+Vector3.UP*.107
	ghost.rotation.y=-.19
	ghost.scale=Vector3(.82,.88,.82); ghost.hide()

func follow(v: Dictionary,rack: Array):
	for i in pilots.size():
		pilots[i].visible=v.stage=="intake" and i<rack.size() and rack[i].visible and rack[i].position.distance_squared_to(well(i))<.0001
	var facts=v.evidence
	ghost.visible=v.stage=="morning" and facts.has("morning_bowl") and facts.has("morning_log")

static func plume() -> MeshInstance3D:
	var steam=MeshInstance3D.new()
	var sheet=QuadMesh.new(); sheet.size=Vector2(.285,.27)
	var mist=ShaderMaterial.new()
	mist.shader=Shader.new()
	mist.shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	float a=1.-UV.y;
	float w=UV.x-.5;
	float s=0.;
	for(int i=0;i<3;i++){
		float k=float(i)-1.;
		float x=w-.185*k-.082*sin(10.*a+4.*k-TIME*2.6)-a*.08*cos(19.*a+3.*k-TIME*3.);
		float pulse=.55+.45*cos(11.*a+5.*k-TIME*4.);
		s+=pulse*exp(-x*x/(.0018+.012*a));
	}
	ALBEDO=vec3(.92,.87,.74);
	ALPHA=.31*s*smoothstep(.0,.15,a)*(1.-smoothstep(.32,1.,a));
}"""
	steam.mesh=sheet; steam.material_override=mist
	steam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return steam
