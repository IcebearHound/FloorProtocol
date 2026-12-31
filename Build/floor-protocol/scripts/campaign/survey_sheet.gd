extends RefCounted
## Cartography uses the real district geometry. The paper is a substrate only.
const LINEN=preload("res://assets/fieldwork/folded_linen.png")
const CYANOTYPE=preload("res://assets/fieldwork/blue_stock.png")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const PIGMENTS={"road":"fffaf0","paving":"d3c7b8","park":"b9cde0","passage":"b6dbe0"}
const INK=Color("203957")
const PAPER=Color("fff7df")
const ORANGE=Color("bb462a")
static var streets: ArrayMesh
static var tunnels: ArrayMesh

# Keep the survey's inks local: in-world signs use the same silhouettes,
# but must not change colour when the player opens the phone.
static func site_color(kind: String) -> Color:
	match kind:
		"medical": return Color("ab364a")
		"park","camp","motors": return Color("535597")
		"meal","shop","pizza","fuel","laundry","parcel": return Color("98502d")
		"gate","bus","metro","stairs","ladder","lift": return Color("245d99")
		_: return INK

# One indexed print per layer; pan, zoom and heading never triangulate
# the 1,141 surveyed passage triangles a second time.
static func print_layer(rows: Array) -> ArrayMesh:
	var vertices=PackedVector2Array()
	var colors=PackedColorArray()
	var indices=PackedInt32Array()
	for row in rows:
		var order=Geometry2D.triangulate_polygon(row.points)
		if order.is_empty(): continue
		var origin=vertices.size()
		var color=Color(PIGMENTS[row.kind])
		for i in order: indices.append(origin+i)
		for point in row.points:
			vertices.append(point)
			colors.append(color)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

static func draw_ground(view: Control,lower: bool,unit: float,zero: Vector2,buildings: Array):
	var size=view.size
	var frame=Rect2(Vector2.ZERO,size)
	var stock=CYANOTYPE if lower else LINEN
	view.draw_texture_rect(stock,frame,false)
	# Major squares are 20 m. Registration marks stay attached to the world
	# when the player drags the paper or switches levels.
	var step=20.*unit
	var ink=Color("93d4df38") if lower else Color("79584222")
	var x=fposmod(zero.x,step)
	while x<size.x:
		view.draw_line(Vector2(x,0),Vector2(x,size.y),ink)
		x+=step
	var y=fposmod(zero.y,step)
	while y<size.y:
		view.draw_line(Vector2(0,y),Vector2(size.x,y),ink)
		y+=step
	var placement=Transform2D(Vector2(unit,0),Vector2(0,unit),zero)
	view.draw_mesh(tunnels if lower else streets,null,placement)
	if lower: return
	for b in buildings:
		if b.id=="residents": continue
		var rect=Rect2(zero+Vector2(b.bounds_min[0],b.bounds_min[2])*unit,Vector2(b.bounds_size[0],b.bounds_size[2])*unit)
		if not rect.has_area() or not frame.intersects(rect): continue
		var landmark=Signs.SITES.has(b.id)
		var block=site_color(Signs.SITES[b.id]) if landmark else Color("82786b")
		var lift=clampf(unit*.77,1.4,5.) if landmark else clampf(unit*.48,1.,3.)
		view.draw_rect(Rect2(rect.position+Vector2(lift,lift),rect.size),Color(INK,.24 if landmark else .15))
		view.draw_rect(rect,block.lerp(PAPER,.69 if landmark else .77))
		view.draw_rect(rect,Color(block,.66 if landmark else .42),false,1.25 if landmark else 1.)
		if rect.size.x>36 and rect.size.y>34:
			view.draw_rect(rect.grow(-4),Color(PAPER,.52),false,1.)
	# The creases cross printed roofs as well as the unbuilt land.
	view.draw_texture_rect(LINEN,frame,false,Color(1,1,1,.18))

static func scale_m(unit: float) -> int:
	for length in [50,20,10,5,2]:
		if length*unit<=118: return length
	return 1

static func ruler(view: Control,font,unit: float,lower: bool):
	var meters=scale_m(unit)
	var width=meters*unit
	var color=PAPER if lower else INK
	var start=Vector2(19,view.size.y-18).round()
	view.draw_rect(Rect2(start-Vector2(8,25),Vector2(width+16,34)),Color("0d2c40d9") if lower else Color("f6eddbdb"))
	view.draw_string(font,start+Vector2(0,-6),str(meters)+" m",HORIZONTAL_ALIGNMENT_LEFT,-1,15,color)
	view.draw_line(start,start+Vector2(width,0),color,2)
	for dx in [0.,width*.5,width]:
		var p=start+Vector2(dx,0)
		view.draw_line(p+Vector2.UP*4,p+Vector2.DOWN,color,2)

class Homeward extends Button:
	## Tapping the card reframes the two stops. Only a confirmed world pin
	## stamps a stop, including when the confirmation arrives from a peer.
	const Ink=preload("res://scripts/registry_skin.gd")
	var home=false
	var shop=false
	func _init():
		name="MapErrand"
		custom_minimum_size=Vector2(200,116)
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		flat=true
		for variant in ["normal","hover","pressed","focus"]:
			add_theme_stylebox_override(variant,StyleBoxEmpty.new())
		for s in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
			s.connect(queue_redraw)
	func stamp(places: Array):
		if not accessibility_name.is_empty() and home==("home" in places) and shop==("shop" in places): return
		home="home" in places; shop="shop" in places
		accessibility_name="回家的路 · 便利店%s，住所%s。定位两处。"%["已标记" if shop else "未标记","已标记" if home else "未标记"]
		queue_redraw()
	func _draw():
		draw_texture_rect(LINEN,Rect2(Vector2.ZERO,size),false)
		var tint=ORANGE if is_hovered() or has_focus() else INK
		draw_rect(Rect2(Vector2(5,5),size-Vector2(10,10)),Color(tint,.72),false,2. if is_hovered() or has_focus() else 1.)
		draw_string(Ink.BODY,Vector2(17,30),"两处都已标好" if home and shop else "点地图，标出两处",HORIZONTAL_ALIGNMENT_LEFT,-1,17,INK)
		Signs.stamp(self,Vector2(size.x-24,23),"fit",18,tint)
		var y=61.
		draw_dashed_line(Vector2(77,y),Vector2(size.x-75,y),Color(INK,.65),1.6,5.)
		var mid=Vector2(size.x*.5,y)
		draw_polyline([mid+Vector2(-4,-5),mid+Vector2(2,0),mid+Vector2(-4,5)],INK,2.,true)
		for i in 2:
			var arrived=home if i else shop
			var ink=ORANGE if arrived else INK
			var center=Vector2(size.x-52 if i else 52,y)
			draw_circle(center,18,ink,arrived,-1 if arrived else 1.7,true)
			Signs.stamp(self,center,"home" if i else "shop",23,PAPER if arrived else ink)
			if arrived: draw_arc(center,21,.35,5.8,40,ORANGE,1.6,true)
			draw_string(Ink.BODY,center+Vector2(-44,39),"住所" if i else "便利店",HORIZONTAL_ALIGNMENT_CENTER,88,16,ink)
