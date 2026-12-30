extends RefCounted
## Work coat on the palm: a turned collar, open neck, pocket, pleated sleeve
## and cuff. The detachable claim check has the same print as its inventory item.
const Folds=preload("res://scripts/tailor_folds.gd")

# A loose return only shows the machine number. The instant somebody
# holds it, the tag reads the bearer's name, even after a handoff.
static func wear(coat: Node3D,bearer):
	if bearer!=null: stitch(coat.get_node("Owner"),bearer.name_tag)

static func stitch(ink: Label3D,resident: String):
	var text=resident.strip_edges().left(16).replace("\n"," ").replace("\r"," ")
	if text.is_empty(): text="04"
	if ink.text==text: return
	ink.text=text
	var width=ink.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,ink.font_size).x
	ink.pixel_size=minf(.021/ink.font_size,.119/maxf(1.,width))

static func create(washed=false,resident: String="") -> Node3D:
	var coat=Node3D.new(); coat.name="Held_returned_coat" if washed else "Held_dirty_sheet"
	var b=Folds.new()
	var lining=Color("374335"); var shell=Color("62795a")
	var edge=Color("b2b286"); var cuff=Color("223e39") if washed else Color("475f48")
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
	if washed:
		# Sewn through the collar. This is the local reader's name, not a
		# world-space HUD marker visible through the glass or across the room.
		b.panel(Color("f0ddae"),[Vector3(-.064,.047,-.082),Vector3(.064,.047,-.082),Vector3(.064,.047,-.049),Vector3(-.064,.047,-.049)],.002,edge)
		var ink=Label3D.new()
		ink.name="Owner"
		ink.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
		ink.modulate=Color("621b1c"); ink.font_size=56; ink.outline_size=0
		stitch(ink,resident)
		ink.double_sided=false; ink.rotation.x=-PI*.5; ink.position=Vector3(0,.051,-.066)
		coat.add_child(ink)
	b.finish(coat,"CottonDrill")
	Folds.laundry_mark(coat,Vector3(-.063,.049,.019),-.21,.055,.05)
	return coat
