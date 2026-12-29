extends "res://scripts/campaign/casting_surface.gd"
## A single-speed step-through with a wire basket. The kickstand, not
## either wheel, projects toward the street. Axles run along local Z.
const MARINE=Color("2a5273")
const HIDE=Color("743c2d")
const SIGNAL=Color("bb301d")

func wheel(x: float):
	var hub=Vector3(x,.342,0)
	turn(hub,[Vector2(.311,-.016),Vector2(.332,-.022),Vector2(.342,-.009),
		Vector2(.342,.009),Vector2(.332,.022),Vector2(.311,.016),Vector2(.311,-.016)],INK,PAINT,28,FACE)
	turn(hub,[Vector2(.296,-.012),Vector2(.315,-.014),Vector2(.315,.014),Vector2(.296,.012),Vector2(.296,-.012)],LIGHT,ZINC,28,FACE)
	rod(hub-Vector3.BACK*.067,hub+Vector3.BACK*.067,.032,SHADE,ZINC)
	for i in 18:
		var ray=Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/18.)
		rod(hub+Vector3.BACK*(.022 if i%2 else -.022),hub+ray*.302,.0038,LIGHT,PAINT,4)
	var mudguard=[]
	for i in 12:
		var a=-.15+i*.285
		mudguard.append(hub+Vector3(cos(a),sin(a),0)*.363)
	tube(mudguard,.029,MARINE,PAINT)

func basket():
	# Flaring, painted wire basket with groceries wrapped in a cloth.
	var base=Vector3(-.718,.784,0)
	var top=base+Vector3.UP*.269
	soft(base,Vector3(.299,.018,.338),.04,INK)
	for i in 3:
		var p=top-Vector3.UP*(i*.084)
		var ext=Vector3(.202-.014*i,0,.208-.012*i)
		var other=Vector3(-ext.x,0,ext.z)
		tube([p+ext,p+other,p-ext,p-other,p+ext],.009,INK,PAINT)
	for s in [-1,1]:
		for j in 6:
			var d=j/2.5-1.
			rod(base+Vector3(.143*s,0,.159*d),top+Vector3(.202*s,0,.208*d),.005,INK,PAINT,4)
			if absf(d)<.95: rod(base+Vector3(.143*d,0,.159*s),top+Vector3(.202*d,0,.208*s),.005,INK,PAINT,4)
		rod(base+Vector3(-.087,0,.09*s),Vector3(-.619,.347,.048*s),.012,SHADE,ZINC)
	soft(base+Vector3(0,.126,0),Vector3(.271,.226,.306),.06,Color("d4b087"),CLOTH,Basis.IDENTITY,.048)
	for i in 3:
		var fruit=top+Vector3(.082*cos(2.1*i),-.012,.089*sin(2.1*i))
		turn(fruit,[Vector2(.009,-.058),Vector2(.057,-.027),Vector2(.068,.018),
			Vector2(.046,.052),Vector2(0,.059)],Color("ee9332"),PAINT,10)
		box(fruit+Vector3(.022,.061,0),Vector3(.061,.007,.033),Color("65703a"),PAINT,Basis(Vector3.BACK,.288))
	for i in 5:
		var root=top+Vector3(-.081+.021*i,-.049,-.114)
		var tip=root+Vector3(-.067+i*.034,.182-.01*i,-.041)
		rod(root,tip,.016,IVORY,PAINT,6)
		rod(tip,tip+Vector3(i*.049-.11,.171+cos(i)*.082,-.098),.021,Color("667c47"),PAINT,5)

func assemble():
	wheel(-.619)
	wheel(.578)
	var crank=Vector3(.054,.322,0)
	var seat=Vector3(.208,.884,0)
	var fork=Vector3(-.432,.877,0)
	rod(crank,seat,.028,MARINE,PAINT)
	rod(Vector3(-.507,.696,0),fork,.036,MARINE,PAINT)
	for h in [.05,.134]:
		tube([fork+Vector3(-.047,-h,0),Vector3(-.313,.402+h,0),Vector3(.029,.298+h,0),crank],.022,MARINE,PAINT)
	for s in [-1,1]:
		var rear=Vector3(.578,.342,.053*s)
		tube([seat-Vector3.UP*.124,rear,crank],.014,MARINE,PAINT)
		tube([fork,Vector3(-.519,.571,.045*s),Vector3(-.619,.342,.045*s)],.019,MARINE,PAINT)
		rod(rear,Vector3(.742,.768,.078*s),.009,SHADE,ZINC)
		rod(Vector3(.316,.765,.083*s),Vector3(.829,.765,.083*s),.013,MARINE,PAINT)
		var toe=crank+Vector3(.059*s,-.149*s,.122*s)
		rod(crank,toe,.015,INK)
		box(toe+Vector3.BACK*.046*s,Vector3(.086,.032,.119),INK)
	soft(seat,Vector3(.292,.087,.192),.068,HIDE,CLOTH,Basis.IDENTITY,.033)
	soft(Vector3(.584,.77,0),Vector3(.543,.02,.174),.032,MARINE)
	box(Vector3(.87,.726,0),Vector3(.034,.076,.082),SIGNAL,GLAZE)
	rod(crank,crank+Vector3.BACK*.107,.122,MARINE,PAINT,20)
	soft(Vector3(.35,.335,.091),Vector3(.54,.018,.127),.061,MARINE,PAINT,FACE)
	rod(crank,Vector3(.194,.011,.277),.013,INK)
	var stem=fork+Vector3(.037,.21,0)
	rod(fork,stem,.018,SHADE,ZINC)
	for s in [-1,1]:
		var handle=stem+Vector3(.15,.088,.254*s)
		tube([stem,stem+Vector3(0,0,.166*s),handle],.015,LIGHT,ZINC)
		rod(handle,handle+Vector3.RIGHT*.127,.023,HIDE)
	rod(stem+Vector3(-.056,-.195,0),stem+Vector3.UP*.012,.017,SHADE,ZINC)
	rod(stem+Vector3(.086,.081,.18),stem+Vector3(.086,.118,.18),.042,BRASS,COPPER)
	basket()
