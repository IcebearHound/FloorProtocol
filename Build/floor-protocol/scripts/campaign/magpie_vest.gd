extends "res://scripts/campaign/night_tailor.gd"
## Local depot colours: indigo drill, bound amber armholes, pocket slips,
## and the fork-tailed bird stitched on the illuminated sign behind him.
const TWILL=Color("193447")
const DEEP=Color("102937")
const EDGING=Color("cf7027")
const THREAD=Color("f3ce81")
const LABEL=Color("fff4d2")

func sew():
	cut([[-.046,.186,.139,.001],[-.035,.189,.14,.002],[.028,.182,.139,.004],[.086,.18,.156,.01],[.154,.184,.156,.013],[.215,.198,.161,.017],[.239,.202,.166,.017],[.303,.21,.166,.022],[.396,.212,.153,.022],[.432,.195,.137,.018],[.468,.161,.109,.016],[.484,.101,.085,.002]],TWILL,.017,48,CLOTH,false)
	band(-.029,.19,.144,.024,DEEP,.001,.003,CLOTH)
	band(.21,.204,.173,.021,EDGING,.017,-.012,CLOTH)
	band(.22,.205,.174,.004,THREAD,.017,-.012,CLOTH)
	for s in [-1.,1.]:
		var hem=[Vector3(.185*s,.287,.052),Vector3(.169*s,.372,.088),Vector3(.158*s,.439,.089),Vector3(.142*s,.475,.041),Vector3(.142*s,.482,-.013),Vector3(.157*s,.44,-.079),Vector3(.176*s,.37,-.076),Vector3(.188*s,.29,-.045)]
		for i in hem.size():
			hem[i]+=Vector3(.006*s,.002,.044 if i<3 else .015)
		tube(hem,.009,DEEP,CLOTH)
		var bias=[]
		for p in hem: bias.append(p+Vector3(-.006*s,.002,.002))
		tube(bias,.006,EDGING,CLOTH)
		tube([Vector3(.007*s,-.029,.148),Vector3(.008*s,.14,.173),Vector3(.007*s,.282,.19),Vector3(.012*s,.357,.186),Vector3(.062*s,.426,.157),Vector3(.094*s,.469,.111),Vector3(.094*s,.488,.036)],.009,DEEP,CLOTH)
		tube([Vector3(.003*s,.025,.155),Vector3(.003*s,.196,.188),Vector3(.003*s,.318,.199),Vector3(.008*s,.36,.19),Vector3(.059*s,.429,.161),Vector3(.09*s,.472,.114)],.0025,BRASS,METAL)
	seal()
	pocket()

func seal():
	# The depot bird, stitched rather than another floating name tag.
	var old=pose
	pose=Transform3D(Basis(Vector3.UP,.39),Vector3(.089,.329,.177))
	soft(Vector3.ZERO,Vector3(.09,.007,.053),.009,DEEP,CLOTH,FRONT)
	soft(Vector3(0,.001,.004),Vector3(.084,.004,.045),.009,TWILL,CLOTH,FRONT)
	var points=[Vector2(-.041,.022),Vector2(.002,.004),Vector2(.019,.014),Vector2(.037,.011),Vector2(.021,.008),Vector2(.012,-.004),Vector2(-.001,-.008),Vector2(-.029,-.019),Vector2(-.017,-.007),Vector2(-.036,-.012),Vector2(-.011,.002)]
	use(PAINT)
	for i in points.size():
		var start=count
		var a=points[i]; var b=points[(i+1)%points.size()]
		for v in [Vector2.ZERO,a,b]: point(Vector3(v.x,v.y,.007),Vector3.BACK,LABEL)
		tri(start,start+1,start+2)
	box(Vector3(.024,-.005,.007),Vector3(.013,.013,.004),EDGING,CLOTH,Basis(Vector3.BACK,.22))
	pose=old

func pocket():
	var old=pose
	pose=Transform3D(Basis(Vector3.UP,-.385),Vector3(-.088,.296,.178))
	soft(Vector3.ZERO,Vector3(.101,.016,.102),.009,DEEP,CLOTH,FRONT)
	soft(Vector3(0,.035,.009),Vector3(.105,.011,.025),.005,TWILL,CLOTH,FRONT)
	for i in 10:
		box(Vector3(i*.01-.045,.029,.015),Vector3(.005,.001,.001),THREAD)
	var cap=Vector3(.031,.067,.007)
	rod(cap+Vector3.DOWN*.024,cap+Vector3.UP*.007,.006,Color("8c2e23"))
	rod(cap+Vector3(0,-.03,.009),cap+Vector3(0,.005,.008),.0018,BRASS)
	receipt(Vector3(-.007,.059,.005),Basis(Vector3.BACK,-.084),.058,.052)
	pose=old

# A single skinned underlayer, knitted from cuff to shoulder. The rings
# straddling the bent elbow share its two real arm bones. Nothing is
# skinned to the fingers, so the hand's support plane stays unchanged.
const KNIT=Color("4f697c")
const RIB=Color("263f51")
const RINGS=[
	[.065,.029,.66],[.065,.041,.76],[.076,.044,.98],[.092,.044,1.],
	[.101,.044,1.],[.109,.044,1.],[.167,.046,.97],[.183,.047,.82],
	[.19,.051,.74],[.225,.052,.98],[.258,.048,.84],[.294,.055,1.02],
	[.388,.056,.99],[.465,.061,1.],[.575,.064,.92],[.63,.063,.88],
	[.704,.067,1.],[.763,.069,1.01],[.815,.066,.81],[.866,.072,.96],
	[.905,.074,1.],[.938,.073,.9],[.979,.079,1.],[1.013,.077,.89],
	[1.051,.075,.87],[1.111,.074,1.],[1.175,.072,.95],[1.215,.069,.87],
	[1.248,.071,1.],[1.352,.077,.95],[1.465,.079,.96],[1.55,.082,.91],
	[1.61,.086,1.],[1.694,.089,1.],[1.749,.087,.84],[1.78,.091,.97],
	[1.85,.096,1.],[1.94,.096,1.],[2.,.092,.94],[2.095,.08,.86],
	[2.18,.06,.79],[2.24,.043,.72],[2.29,.013,.67]
]

func underlayer(e):
	var bind=Skin.new()
	var rig=e.rig
	var joints=e.socket
	use(CLOTH)
	pose=rig.global_transform.affine_inverse()*e.actor.global_transform
	for side in ["left","right"]:
		var chain=e.chains[side]
		var fore=bind.get_bind_count()
		for index in [chain.forearm,chain.arm]:
			bind.add_bind(index,rig.get_bone_global_rest(index).affine_inverse())
		var wrist=joints[chain.hand].origin
		var elbow=joints[chain.forearm].origin
		var shoulder=joints[chain.arm].origin
		var axis=(shoulder-wrist).normalized()
		var x=Vector3.BACK.slide(axis).normalized()
		var z=x.cross(axis)
		tool.set_bones(PackedInt32Array([fore,fore+1,0,0]))
		var total=32
		for i in RINGS.size():
			var row=RINGS[i]
			var t=float(row[0])
			var width=float(row[1])
			var weight=smoothstep(.89,1.11,t)
			var at=wrist.lerp(elbow,t) if t<=1. else elbow.lerp(shoulder,t-1.)
			var prev=RINGS[maxi(i-1,0)]
			var next=RINGS[mini(i+1,RINGS.size()-1)]
			var slope=(next[1]-prev[1])/(maxf(.019,next[0]-prev[0])*.258)
			var pleat=smoothstep(.15,.39,t)*(1.-smoothstep(1.08,1.83,t))
			tool.set_weights(PackedFloat32Array([1.-weight,weight,0.,0.]))
			for j in total:
				var a=TAU*j/total
				var out=x*cos(a)+z*sin(a)
				var bias=sin(3.*a+t*7.)*.0023+.0015*cos(6.*a+t*3.)
				var fold=pleat*(.015*sin(a*2.+1.77*t)+.006*sin(4.*a+8.*t))
				var tint=KNIT
				if t<.19:
					tint=Color("aec1c3") if i in [4,5] else RIB
					if j%2==1: tint=tint.darkened(.12)
					bias*=.24
				var shade=row[2]*(.79 if j==26 else 1.)
				var dye=Color(tint.r*shade,tint.g*shade,tint.b*shade)
				point(at+out*(width+bias)+axis*fold,(out-axis*slope).normalized(),dye)
			if i>0: join(count-2*total,total)
	var shirt=mount(e,"RibbedSleeves",1,24.)
	shirt.skeleton=shirt.get_path_to(rig)
	shirt.skin=bind
