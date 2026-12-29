extends "res://scripts/campaign/display_stock.gd"
## The coin machine stands in a narrow pinch before the handover. Model
## backwards from the face, inside its existing collision, right to the feet.
const MIST=preload("res://assets/fieldwork/carriage_condensation.png")
const SUGAR=Color("b13025")
const BLACK=Color("111a1d")
const CREAM=Color("f8e1b7")
const GRILLE=Color("537076")
enum { BULB=20, PANE, FAILED }

# The cabinet has a fixed palette. Reuse it across visits: releasing
# the last copy of a Forward+ material during the film can synchronously
# wait for its pending pipelines. Never cache the machine or its stock.
static var finishes={}

func surface(finish: int) -> StandardMaterial3D:
	if not finishes.has(finish): finishes[finish]=make_finish(finish)
	return finishes[finish]

func make_finish(finish: int) -> StandardMaterial3D:
	if finish==PANE:
		var m=StandardMaterial3D.new()
		m.albedo_texture=MIST
		m.albedo_color=Color(.79,.93,.97,.13)
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness=.21
		return m
	if finish in [BULB,FAILED]:
		var m=super.surface(GLAZE)
		m.emission_enabled=true
		m.emission=Color("b1dfcf") if finish==BULB else Color("ef4322")
		m.emission_energy_multiplier=.84 if finish==BULB else .64
		return m
	var m=super.surface(finish)
	if finish==SUN:
		m.emission_enabled=true; m.emission_texture=TINS
		m.emission=Color("ffdbb2"); m.emission_energy_multiplier=.35
	return m

static func fit(parent: Node3D,source: MeshInstance3D,bound: AABB):
	var b=new()
	b.housing()
	b.motor()
	b.products()
	var unit=b.mount(parent,"Vendor",source.layers,0.)
	unit.position=Vector3(bound.get_center().x,bound.position.y,bound.position.z)
	unit.rotation.y=PI
	b.batch(unit,"Citrus",b.display_can(true),b.red,24.)
	b.batch(unit,"Plum",b.display_can(false),b.green,24.)
	if not Bottle.sealed: Bottle.cast_bottle()
	b.batch(unit,"Water",Bottle.sealed,b.water,22.)
	var sign=Label3D.new()
	sign.font=preload("res://scripts/registry_skin.gd").BODY
	sign.font_size=56; sign.pixel_size=.00073
	sign.text="暂停服务"; sign.name="SoldOut"; sign.modulate=Color("f09056")
	sign.double_sided=false; sign.outline_size=0; sign.visibility_range_end=9.
	sign.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unit.add_child(sign); sign.position=Vector3(.541,1.83,-.045)
	# Low reach inside the display, not another light over the exit route.
	var bulb=OmniLight3D.new()
	unit.add_child(bulb)
	bulb.position=Vector3(-.153,1.61,.077)
	bulb.omni_range=1.27; bulb.omni_attenuation=.58; bulb.light_color=Color("caf9e7")
	bulb.light_energy=.29; bulb.distance_fade_enabled=true
	bulb.distance_fade_begin=15.; bulb.distance_fade_length=6.
	source.hide()

func housing():
	# Sheet steel, split rubber feet and the folded return under the lamp.
	soft(Vector3(0,1.204,-.47),Vector3(1.455,2.212,.401),.032,Color.WHITE,IRON)
	for x in [-.652,.652]:
		for z in [-.096,-.598]:
			soft(Vector3(x,.056,z),Vector3(.123,.112,.129),.021,Color.WHITE,RUBBER)
			box(Vector3(x,.083,z),Vector3(.13,.043,.135),Color.WHITE,ZINC)
		box(Vector3(x,.098,-.355),Vector3(.121,.055,.546),BLACK)
	for x in [-.682,.684]:
		box(Vector3(x,1.211,-.161),Vector3(.091,2.221,.267),Color.WHITE,IRON)
		box(Vector3(x,1.182,-.026),Vector3(.038,2.048,.012),Color.WHITE,ZINC)
	for x in [-.73,.73]:
		box(Vector3(x,1.208,-.359),Vector3(.01,2.217,.614),Color.WHITE,JADE)
		for i in 3:
			box(Vector3(x*1.002+i*.001*signf(x),1.674+.063*i,-.36),Vector3(.016,.014,.572),SEAL)
		for j in 12:
			box(Vector3(x*1.01,.223+.027*j,-.479),Vector3(.006,.016,.271),INK)
	soft(Vector3(0,2.337,-.335),Vector3(1.491,.074,.668),.032,Color.WHITE,JADE)
	box(Vector3(0,2.33,-.02),Vector3(1.441,.011,.028),SEAL)
	box(Vector3(-.143,2.18,-.165),Vector3(1.021,.279,.228),BLACK)
	casting(Vector3(-.143,2.18,-.041),Vector3(1.005,.237,.047),.023,ZINC)
	sticker(Vector3(-.143,2.18,-.0165),.971,.205,SUN)
	box(Vector3(-.143,2.038,-.107),Vector3(.978,.012,.037),CREAM,BULB)
	casting(Vector3(-.143,.396,-.16),Vector3(1.015,.567,.263),.027,JADE)
	casting(Vector3(-.143,.49,-.025),Vector3(.841,.226,.018),.022,RUBBER)
	box(Vector3(-.143,.499,-.014),Vector3(.795,.176,.006),BLACK)
	box(Vector3(-.143,.521,-.008),Vector3(.759,.115,.008),GRILLE,METAL,Basis(Vector3.RIGHT,-.034))
	box(Vector3(-.143,.465,-.006),Vector3(.762,.012,.01),Color.WHITE,ZINC)
	for i in 4:
		for j in 6:
			box(Vector3(-.551+j*.163,.183+i*.029,-.023),Vector3(.143,.015,.014),BLACK)
	box(Vector3(-.143,.677,-.074),Vector3(1.006,.056,.131),Color.WHITE,ZINC)

func motor():
	var x=.541
	casting(Vector3(.505,1.205,-.185),Vector3(.335,2.207,.237),.024,IRON)
	casting(Vector3(x,1.601,-.074),Vector3(.257,.62,.039),.024,ZINC)
	casting(Vector3(x,1.601,-.056),Vector3(.23,.585,.018),.014,RUBBER)
	for z in [-.018,.018]:
		box(Vector3(x,1.83+z*1.75,-.0455),Vector3(.181,.003,.002),SUGAR)
	var coin=Vector3(x,1.646,-.047)
	turn(coin,[Vector2(.072,0),Vector2(.075,.013),Vector2(.062,.023),Vector2(0,.023)],SEAL,ZINC,24,FACE)
	casting(coin+Vector3.BACK*.023,Vector3(.017,.087,.006),.008,RUBBER)
	for side in [-1,1]:
		box(coin+Vector3(side*.014,0,.029),Vector3(.008,.076,.012),CREAM,METAL)
	box(Vector3(x,1.435,-.039),Vector3(.203,.061,.021),GRILLE)
	box(Vector3(x,1.442,-.026),Vector3(.171,.012,.009),BLACK)
	casting(Vector3(x,1.019,-.059),Vector3(.213,.23,.03),.02,RUBBER)
	tube([Vector3(x-.07,1.07,-.058),Vector3(x-.07,1.055,-.018),Vector3(x+.07,1.055,-.018),Vector3(x+.07,1.07,-.058)],.012,BELT,ORANGE)
	for y in [.18,.72,1.224,2.248]:
		for i in [-1,1]: stud(Vector3(x+.095*i,y,-.065),.74)
	for y in [2.08,.511]:
		var lock=Vector3(x,y,-.067)
		turn(lock,[Vector2(.032,0),Vector2(.032,.03),Vector2(.026,.034),Vector2(0,.034)],Color.WHITE,COPPER,16,FACE)
		box(lock+Vector3.BACK*.034,Vector3(.006,.031,.004),BLACK)

func products():
	box(Vector3(-.143,1.355,-.259),Vector3(1.026,1.38,.023),Color("183131"))
	for x in [-.62,.344]:
		box(Vector3(x,1.366,-.123),Vector3(.033,1.388,.212),Color.WHITE,IRON)
		box(Vector3(x,1.366,-.037),Vector3(.018,1.32,.022),CREAM,BULB)
	# The shelf directly across the empty slot ran out first.
	for j in 5:
		var y=.739+j*.265
		box(Vector3(-.143,y-.015,-.139),Vector3(.972,.021,.213),Color.WHITE,ZINC)
		box(Vector3(-.143,y-.01,-.052),Vector3(.971,.052,.032),BLACK)
		for i in 9:
			var x=-.143+.101*(i-4)
			var empty=(i*17+7*j)%9<2 or j==2 and i>=2 and i<7
			var point=Vector3(x,y-.005,-.112)
			if not empty:
				if j==2 or (j==0 and i>4):
					water.append(Transform3D(Basis(Vector3.UP,.43*cos(i)),point+Vector3.UP*.1))
				else: bottle(point,(i<5)!=(j==3),i*71+j)
			box(Vector3(x,y-.01,-.034),Vector3(.082,.029,.009),GRILLE if empty else CREAM)
			box(Vector3(x-.021,y-.011,-.027),Vector3(.016,.007,.005),SUGAR,FAILED)
			for k in 2: box(Vector3(x+.01+k*.007,y-.01,-.027),Vector3(.003,.015,.004),BLACK)
	# Clear cover. Separate surface from the glassy PET inside.
	use(PANE)
	var k=count
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE]:
		tool.set_uv(uv)
		point(Vector3(-.636+.987*uv.x,2.034-1.349*uv.y,-.018),Vector3.BACK,Color.WHITE)
	tri(k,k+1,k+2); tri(k,k+2,k+3)
