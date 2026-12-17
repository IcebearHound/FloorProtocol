extends "res://scripts/campaign/casting_surface.gd"
## Rounded trunk, hand-welted corners and tarnished hardware, in a single
## indexed mesh. No need for a node per stitch.
const HIDE=11
const SEAT=12
const TOBACCO=Color("a06339")
const CALF=Color("76412d")
const OXBLOOD=Color("593025")
const FLAX=Color("d5a96d")
const GOLD=Color("ffe3a3")
const DULL=Color("d3bb90")
const WAX=preload("res://assets/fieldwork/vulcanite.png")

func surface(finish: int) -> StandardMaterial3D:
	if finish!=HIDE and finish!=SEAT: return super.surface(finish)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true; mat.vertex_color_is_srgb=true
	mat.uv1_triplanar=true
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if finish==SEAT:
		mat.albedo_texture=preload("res://assets/fieldwork/night_seats.png")
		mat.roughness=.94
		mat.uv1_scale=Vector3.ONE*1.37
	else:
		mat.albedo_texture=WAX
		mat.albedo_color=Color(2.69,2.64,2.45)
		mat.roughness=.48
		mat.uv1_scale=Vector3.ONE*2.83
	return mat

func trunk(root: Node3D):
	soft(Vector3(0,-.046,0),Vector3(1.24,.412,.598),.077,CALF,HIDE,Basis.IDENTITY,.043)
	soft(Vector3(0,.151,0),Vector3(1.239,.039,.596),.074,Color("220f0d"),HIDE)
	soft(Vector3(0,.228,0),Vector3(1.253,.118,.612),.072,TOBACCO,HIDE,Basis.IDENTITY,.03)
	for y in [-.211,.134,.18,.256]:
		var top=y>.15
		var z=.305 if top else .298
		var start=.554 if top else .545
		for side in [-1,1]:
			var last=Vector3(side*start,y,z)
			for n in range(1,9):
				var a=PI*n/16.
				var p=Vector3(side*(start+.072*sin(a)),y,z-.072+.072*cos(a))
				rod(last,p,.006,OXBLOOD,HIDE,8)
				last=p
		rod(Vector3(-start,y,z),Vector3(start,y,z),.005,OXBLOOD,HIDE,8)
		for i in 62:
			var x=i*.0176-.543
			box(Vector3(x,y-.010,z+.001),Vector3(.010,.0018,.0018),FLAX)
	for side in [-1,1]:
		var x=.427*side
		# A broad belt, a rolled end and a buckle through an actual opening.
		casting(Vector3(x,.002,.310),Vector3(.093,.51,.019),.018,HIDE,OXBLOOD)
		soft(Vector3(x,.287,0),Vector3(.094,.014,.54),.019,OXBLOOD,HIDE)
		rod(Vector3(x,.254,.309),Vector3(x,.284,.265),.011,OXBLOOD,HIDE)
		for j in [-1,1]:
			var rib=x+.041*j
			rod(Vector3(x-.053,.147+j*.048,.343),Vector3(x+.053,.147+j*.048,.343),.008,GOLD,COPPER)
			rod(Vector3(x+.052*j,.101,.343),Vector3(x+.052*j,.193,.343),.008,GOLD,COPPER)
			for i in 27:
				var y=.246-i*.017
				box(Vector3(rib,y,.320),Vector3(.002,.011,.0015),FLAX)
				box(Vector3(rib,.295,y),Vector3(.002,.0015,.011),FLAX)
		casting(Vector3(x,.084,.327),Vector3(.082,.211,.014),.031,HIDE,CALF)
		for i in 4:
			var at=Vector3(x,.143-i*.042,.335)
			rod(at,at+Vector3.BACK*.001,.006,INK,PAINT)
		rod(Vector3(x,.143,.335),Vector3(x,.196,.354),.005,GOLD,COPPER)
		# Worn guards wrap the face. Rivets catch the lamp as the train rolls.
		for y in [-.171,.203]:
			var at=Vector3(.547*side,y,.297)
			casting(at,Vector3(.079,.091,.021),.024,COPPER,DULL)
			stud(at+Vector3.BACK*.012,.71)
		casting(Vector3(.154*side,.082,.306),Vector3(.056,.091,.018),.014,COPPER,DULL)
		for j in [-1,1]: stud(Vector3(.154*side,.082+j*.03,.317),.73)
		rod(Vector3(.154*side,.082,.31),Vector3(.133*side,.082,.389),.018,GOLD,COPPER)
		rod(Vector3(.111*side,.082,.387),Vector3(.129*side,.082,.387),.029,DULL,COPPER)
	rod(Vector3(-.122,.082,.389),Vector3(.122,.082,.389),.027,OXBLOOD,HIDE,22)
	rod(Vector3(-.177,.036,.310),Vector3(.177,.036,.310),.002,INK,PAINT)
	casting(Vector3(0,.231,.309),Vector3(.245,.056,.012),.017,COPPER,GOLD)
	casting(Vector3(0,.231,.317),Vector3(.189,.039,.006),.009,RUBBER)
	for side in [-1,1]: stud(Vector3(.105*side,.231,.317),.47)
	attach(root,"NightTrunk")

func seating(root: Node3D):
	for i in range(-4,5):
		var x=i*.63
		casting(Vector3(x,0,0),Vector3(.612,.71,.25),.067,SEAT)
		casting(Vector3(x,.305,.125),Vector3(.516,.008,.008),.003,ZINC)
		soft(Vector3(x,-.295,.578),Vector3(.612,.197,1.25),.075,Color.WHITE,SEAT,Basis.IDENTITY,.049)
	attach(root,"LastRow")
