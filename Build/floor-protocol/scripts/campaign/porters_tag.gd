extends RefCounted
## The knot and paper on the second grip, kept in the third night's ledger.
const Tale=preload("res://scripts/campaign/second_handle.gd")
const NOTE=preload("res://assets/after_hours/porters_note.png")
const STRIPE=preload("res://assets/after_hours/porters_weave.png")
const INK=Color("183d45")
const RUST=Color("932e18")
const RED=Color("7d311b")
const FACE=preload("res://assets/fonts/汇文明朝体.otf")

static func after(scored: bool) -> String:
	return "从护腕的夹层里，抖出一颗牙。" if scored else "装进工具包。谁插销，谁戴上。"

static func read(shown: bool,scored: bool) -> String:
	var side="背面。"+"".join(Tale.BACK) if shown else Tale.TO+"".join(Tale.FRONT)
	return "东门绞盘，护腕上的纸牌。"+side+"。"+after(scored)

static func ink(page,origin: Vector2,text: String,tone: Color,angle: float,s: int):
	page.draw_set_transform(origin,angle)
	page.letter(Vector2(1,-.65),text,s,Color(tone,.16),FACE)
	page.letter(Vector2.ZERO,text,s,tone,FACE)
	page.draw_set_transform(Vector2.ZERO)

static func draw(page,reverse: bool,scored: bool):
	page.letter(Vector2(668,80),"夹  页",20,page.BLUE,page.Type.DISPLAY)
	# Slant one loose end of the tape under the paper; the two black
	# stripes still cross both edges when reading the reverse.
	page.draw_set_transform(Vector2(883,285),-.164)
	var band=Rect2(-221,-75,442,150)
	page.draw_rect(Rect2(band.position+Vector2(4,4),band.size),Color("3c21173c"))
	page.draw_texture_rect(STRIPE,band,false,Color("e6ded0"))
	page.draw_set_transform(Vector2.ZERO)
	var paper=Rect2(716,111,333,444)
	for i in 4:
		page.draw_texture_rect(NOTE,Rect2(paper.position+Vector2(2.+i*.8,3.+i*1.1),paper.size),false,Color("3a2b1b25"))
	page.draw_texture_rect(NOTE,paper,false,Color("ebdac2") if reverse else Color.WHITE)
	for i in [-1,1]:
		var knot=PackedVector2Array([Vector2(882,148),Vector2(877+4*i,115),Vector2(839+i*9,109),Vector2(823+8*i,121),Vector2(824+11*i,144),Vector2(844,164)])
		page.draw_polyline(knot,Color("52280e"),3.7,true)
		page.draw_polyline(knot,Color("bd803f"),1.9,true)
	if reverse:
		ink(page,Vector2(759,231),Tale.BACK[0],INK,.022,22)
		ink(page,Vector2(779,280),Tale.BACK[1],INK,-.036,24)
		ink(page,Vector2(764,434),Tale.BACK[2],RED,-.048,26)
		page.edge(Vector2(822,448),Vector2(916,444),Color(RUST,.75),1.5)
	else:
		ink(page,Vector2(756,221),Tale.TO,INK,-.044,25)
		ink(page,Vector2(767,281),Tale.FRONT[0],INK,.011,22)
		ink(page,Vector2(766,325),Tale.FRONT[1],INK,-.019,22)
		ink(page,Vector2(788,433),Tale.FRONT[2],INK,-.036,26)
		page.edge(Vector2(892,444),Vector2(944,439),Color(INK,.82),1.6)
	page.letter(Vector2(663,594),after(scored),17,RED if scored else page.BLUE)
