extends "res://scripts/campaign/prop_surface.gd"
## One print plate for the hand, cold shelf, shop and inventory thumbnail.
## The can uses the same oval grip section as the spring water bottle.
const Spring=preload("res://scripts/campaign/spring_bottle.gd")
const SILVER=Color("c7cfd0")
const RIM=Color("f4f1e3")
const GROOVE=Color("767f88")
const TINT={"energy_drink":"202334","electrolyte":"0579ac","red_bean_milk":"fff0c9"}
const HEIGHT={"energy_drink":72.,"electrolyte":80.,"red_bean_milk":62.}
# Fronts are centred at x=60 on a 120 x 240 plate. No font dependencies.
const FACES={
	"energy_drink":"""
<path fill="#f05822" d="M0 0h120v10H0zM0 188l120-70v122H0z"/>
<path fill="#ff9535" d="M0 197l120-70v16L0 213zM0 169l120-70v6L0 175z"/>
<path fill="#262633" d="M0 219l120-69v17L0 236z"/>
<path fill="#ffde63" stroke="#191b27" stroke-width="6" d="M65 29h40L71 91h33L21 198l28-84H16z"/>
<path fill="#fff8c0" d="M67 33h11L33 104H23z"/>
<path fill="#fff5da" d="M18 19h9l-5 11h-9zM31 19h9l-5 11h-9zM44 19h9l-5 11h-9zM66 215h37v5H66zM80 224h23v3H80z"/>""",
	"electrolyte":"""
<path fill="#114083" d="M0 0h120v25H0zM0 180q28-23 61-9t59-15v84H0z"/>
<path fill="#69e4da" d="M0 29h120v4H0zM0 156q20-15 57 1t63-17v12q-29 28-64 13T0 166zM0 216h120v12H0z"/>
<path fill="#edfffc" d="M60 45C56 61 20 92 20 114a40 40 0 0 0 80 0C100 92 65 61 60 45z"/>
<path fill="#05aaca" d="M53 85h14v19h18v14H67v19H53v-19H35v-14h18z"/>
<path fill="#fff" d="M33 189h54v5H33zM42 200h36v3H42zM0 13h120v3H0z"/>
<circle cx="17" cy="71" r="5" fill="#a8fff3"/><circle cx="102" cy="54" r="8" fill="#a8fff3"/>""",
	"red_bean_milk":"""
<path fill="#9f3744" d="M0 0h120v13H0zM0 143q30 22 65 11t55-1v87H0z"/>
<path fill="#ed9b7d" d="M0 17h120v3H0zM0 134q28 20 63 11t57 0v5q-31-12-57 1t-63-9zM0 223h120v6H0z"/>
<path fill="#637349" d="M59 72Q22 71 22 40q36-2 37 32M62 68q1-39 39-37-6 33-39 37"/>
<path fill="#8e2e42" d="M28 70c-31 12-15 67 16 61 18-4 20-24 5-32-5-4 12-40-21-29M94 72c-23-11-33 7-25 20 9 14-19 25-2 40 28 23 62-44 27-60"/>
<path fill="none" stroke="#f6b79d" stroke-width="5" stroke-linecap="round" d="M39 84q-4 16 6 24M78 86q8 16-5 30"/>
<path fill="#ffedbd" d="M24 180h72v7H24zM36 195h48v4H36z"/>"""
}
const BADGE="""<svg xmlns="http://www.w3.org/2000/svg" width="320" height="320" viewBox="0 0 320 320">
<defs>
<linearGradient id="metal"><stop stop-color="#75808b"/><stop offset=".25" stop-color="#fbf8e9"/><stop offset=".6" stop-color="#bec9cb"/><stop offset=".88" stop-color="#647384"/><stop offset="1" stop-color="#d1ddde"/></linearGradient>
<linearGradient id="shine"><stop stop-color="#000813" stop-opacity=".49"/><stop offset=".23" stop-color="#ffffff" stop-opacity=".24"/><stop offset=".38" stop-color="#fff" stop-opacity="0"/><stop offset=".7" stop-color="#070616" stop-opacity="0"/><stop offset=".94" stop-color="#090a21" stop-opacity=".43"/><stop offset="1" stop-color="#ffffff" stop-opacity=".28"/></linearGradient>
</defs>
<g transform="rotate(14 160 160) translate(100 40)">
<path fill="url(#metal)" stroke="#262333" stroke-width="3" d="M8-7V-14H112v7l8 12v231l-10 15q-50 10-100 0L0 236V5z"/>
<path fill="#%s" d="M0 0h120v240H0z"/>%s
<path fill="url(#shine)" d="M0 0h120v240H0z"/>
<path stroke="#f6fdff" stroke-opacity=".75" stroke-width="2.5" d="M12 8v149M12 170v47"/>
<ellipse cx="60" cy="-13" rx="53" ry="10" fill="#b8c7cc" stroke="#485060" stroke-width="3"/>
<ellipse cx="60" cy="-13" rx="49" ry="8" fill="url(#metal)" stroke="#fffbe5" stroke-width="3"/>
<ellipse cx="56" cy="-13" rx="14" ry="4" fill="#506173" stroke="#fff" stroke-width="2"/>
</g></svg>"""
static var closed={}
static var opened={}

static func raster(svg: String) -> Texture2D:
	var image=Image.new()
	if image.load_svg_from_string(svg)!=OK:
		push_error("Invalid drink can artwork")
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func icon(key: String) -> Texture2D:
	return raster(BADGE%[TINT[key],FACES[key]])

static func label_texture(key: String) -> Texture2D:
	# Keep the back seam away from the mark. A short batch panel wraps
	# across the reverse, where the player can find it under the lens.
	return raster("""<svg xmlns="http://www.w3.org/2000/svg" width="768" height="480" viewBox="0 0 384 240">
<path fill="#%s" d="M0 0h384v240H0z"/>
<g transform="translate(132 0)">%s</g>
<g fill="#faf1df"><path d="M24 44h70v4H24zM24 55h51v2H24zM24 62h62v2H24zM24 69h44v2H24zM24 104h66v72H24zM284 173h72v4h-72zM284 183h53v3h-53z"/></g>
<path stroke="#252630" stroke-width="3" d="M30 111v58m5-58v58m9-58v58m4-58v58m5-58v58m12-58v58m7-58v58m8-58v58m4-58v58"/>
</svg>"""%[TINT[key],FACES[key]])

static func body(key: String,open: bool=false) -> ArrayMesh:
	if not closed.has(key):
		var h=HEIGHT[key]
		var metal=Spring.resin(Color.WHITE,.28)
		metal.metallic=.6
		var paint=Spring.resin(Color.WHITE,.37)
		paint.metallic=.22
		paint.albedo_texture=label_texture(key)
		paint.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var shell=ArrayMesh.new()
		Spring.section(shell,[[0,-h+4,GROOVE],[18,-h+3,SILVER],[23,-h,RIM],[25,-h,SILVER],[30,-h+6,SILVER]],48,Spring.PLAIN,metal)
		Spring.section(shell,[[30,-h+6],[30,h-9]],48,Spring.BAND,paint)
		Spring.section(shell,[[30,h-9,SILVER],[26,h-4,SILVER],[26,h-2,GROOVE],[27,h-1,RIM],[27,h,RIM],
			[25,h,SILVER],[24,h-3,GROOVE],[22,h-3,SILVER],[0,h-3,SILVER]],48,Spring.PLAIN,metal)
		closed[key]=new().lid(shell.duplicate(),h-3.,false)
		opened[key]=new().lid(shell,h-3.,true)
	return opened[key] if open else closed[key]

func lid(shell: ArrayMesh,y: float,open: bool) -> ArrayMesh:
	var spout=Vector2(0,-12)
	disc(spout,8.7,y,y+.18,GROOVE,24)
	disc(spout,7.9,y+.18,y+.3,Color("151720") if open else SILVER,24)
	# Pull ring, hinge plate and rivet stay attached after opening.
	var lift=1.1 if open else .35
	slab([Vector2(-6,-6),Vector2(6,-6),Vector2(7,7),Vector2(-7,7)],y+.32,y+lift+.6,RIM)
	for i in 16:
		var a=Vector2(0,10)+Vector2.RIGHT.rotated(i*TAU/16.)*6.
		var b=Vector2(0,10)+Vector2.RIGHT.rotated((i+1)*TAU/16.)*6.
		strip(a,b,3.,y+lift,y+lift+1.2,SILVER)
	disc(Vector2.ZERO,2.2,y+lift+.6,y+lift+1.2,GROOVE)
	var tab=finish()
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tab.surface_get_arrays(0))
	shell.surface_set_material(shell.get_surface_count()-1,tab.surface_get_material(0))
	return shell

static func make(key: String,open: bool=false) -> Node3D:
	var holder=Node3D.new(); holder.name="Held_"+key
	var can=MeshInstance3D.new(); can.name="Can"; can.mesh=body(key,open)
	holder.add_child(can)
	return holder
