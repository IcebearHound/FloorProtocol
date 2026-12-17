extends RefCounted
## Work coat on the palm: a turned collar, open neck, pocket, pleated sleeve
## and cuff. The detachable claim check has the same print as its inventory item.
const Folds=preload("res://scripts/tailor_folds.gd")

static func create() -> Node3D:
	var coat=Node3D.new(); coat.name="Held_dirty_sheet"
	var b=Folds.new()
	var lining=Color("374335"); var shell=Color("62795a")
	var edge=Color("b2b286"); var cuff=Color("475f48")
	b.roll(lining,Vector3(0,-.024,0),Vector3(.219,.0394,.17),-.05,2.)
	b.roll(shell,Vector3(0,.003,0),Vector3(.226,.038,.175),.016,1.,Color("626c4a"))
	b.panel(cuff,[Vector3(-.009,.023,-.072),Vector3(.01,.022,-.072),Vector3(.011,.02,.074),Vector3(-.009,.019,.076)],.002,edge)
	for z in [-.0325,-.002,.028,.058]: b.stud(Vector3(.001,.024,z),.0055)
	# Turn both tips back over the dark facing. There is no flat printed neck.
	b.panel(Color("232820"),[Vector3(-.055,.023,-.076),Vector3(.052,.023,-.076),Vector3(.007,.025,-.041),Vector3(-.01,.025,-.041)],.001,lining)
	b.roll(cuff,Vector3(0,.031,-.073),Vector3(.102,.024,.024),.035,2.7,edge)
	for s in [-1.,1.]:
		b.panel(shell,[Vector3(s*.046,.041,-.076),Vector3(s*.057,.028,-.058),Vector3(s*.044,.026,-.016),Vector3(s*.006,.031,-.04)],.0065,edge)
	b.panel(cuff,[Vector3(.032,.024,-.011),Vector3(.09,.021,-.01),Vector3(.089,.02,.048),Vector3(.035,.023,.05)],.004,edge)
	b.panel(shell,[Vector3(.031,.026,-.014),Vector3(.09,.025,-.015),Vector3(.091,.025,.005),Vector3(.035,.029,.01)],.002,edge)
	b.stud(Vector3(.062,.03,.001),.004)
	var arm=Vector3(-.035,.033,.034)
	var angle=1.16
	b.roll(shell,arm,Vector3(.061,.025,.161),angle,3.1,cuff)
	var end=arm+Basis(Vector3.UP,angle)*Vector3(0,.001,.065)
	b.roll(cuff,end,Vector3(.066,.031,.038),angle,2.,edge)
	b.stud(end+Vector3(.009,.016,-.014),.0052)
	b.finish(coat,"CottonDrill")
	Folds.laundry_mark(coat,Vector3(-.063,.049,.019),-.21,.055,.05)
	return coat
