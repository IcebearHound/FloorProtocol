extends "res://scripts/campaign/prop_surface.gd"
## The printed end stays in the palm. Only the exposed end changes on a bite.
const TINT={"energy_bar":"087179","chocolate":"b52739","compressed_biscuit":"4d6449"}
const FACES={
	"energy_bar":"""
<rect x="102" y="25" width="116" height="106" rx="15" fill="#b86228" stroke="#6b3921" stroke-width="6"/>
<rect x="105" y="26" width="102" height="106" rx="12" fill="#e6a34c"/>
<path fill="none" stroke="#ffe2a0" stroke-width="12" stroke-linecap="round" d="M119 46l9-8m48 8 10 4m-42 15-4 8m-20 15 8 6m59-21 7 7m-39 26 8-9m22 13 9-2m-70 14 9-5"/>
<path fill="none" stroke="#753b27" stroke-width="13" stroke-linecap="round" d="M150 39l1 6m-32 19 4 1m39 12 5-7m27 23-3 2m-27 22 2 4m-28-17-3-3"/>
<path fill="#ef8125" d="M88 219l143-73v56L89 272z"/>
<path fill="#ffdf61" stroke="#123b40" stroke-width="6" d="M163 134h41l-35 49h30l-80 77 24-54h-27z"/>""",
	"chocolate":"""
<rect x="96" y="24" width="128" height="106" rx="8" fill="#4c251f" stroke="#301c1c" stroke-width="5"/>
<path fill="#904632" stroke="#6c3023" stroke-width="4" d="M100 27h57v49h-57zM163 27h57v49h-57zM100 82h57v50h-57zM163 82h57v50h-57z"/>
<path fill="#c27b50" d="M101 28h55l-9 9h-37v27l-9 10zM164 28h55l-9 9h-37v27l-9 10zM101 83h55l-9 9h-37v27l-9 10zM164 83h55l-9 9h-37v27l-9 10z"/>
<path fill="#752321" d="M88 214l144-27v70H88z"/>
<path fill="#ffd47c" d="M88 215l144-28v5L88 220zM88 238l144-28v4L88 242z"/>
<circle cx="160" cy="202" r="35" fill="#ffc769" stroke="#8c3225" stroke-width="5"/>
<path fill="#652b25" d="M142 214q-8-31 34-34 8 41-32 41l25-35z"/>""",
	"compressed_biscuit":"""
<rect x="88" y="27" width="144" height="106" rx="12" fill="#be783b" stroke="#714122" stroke-width="5"/>
<rect x="90" y="25" width="132" height="106" rx="12" fill="#f6cf82"/>
<rect x="99" y="34" width="114" height="92" rx="8" fill="none" stroke="#dc9947" stroke-width="5"/>
<path stroke="#92542b" stroke-width="10" stroke-linecap="round" d="M118 54h1m36 0h1m36 0h1M118 82h1m36 0h1m36 0h1M118 110h1m36 0h1m36 0h1"/>
<path fill="#233d38" d="M88 213l45-44 18 19 28-35 53 58v45H88z"/>
<path fill="#ffdfa1" d="M100 216l33-39 16 19 30-39 40 53-40-29-35 42 5-20-16-12zM117 233h86v5h-86z"/>"""
}
const BADGE="""<svg xmlns="http://www.w3.org/2000/svg" width="320" height="320" viewBox="0 0 320 320">
<defs><linearGradient id="fold"><stop stop-color="#fff" stop-opacity=".5"/><stop offset=".13" stop-color="#fff" stop-opacity="0"/><stop offset=".79" stop-color="#000" stop-opacity="0"/><stop offset=".93" stop-color="#000" stop-opacity=".35"/><stop offset="1" stop-color="#fff" stop-opacity=".25"/></linearGradient></defs>
<g transform="rotate(32 160 160)">
<path fill="#10161a" opacity=".55" d="M91 120h144l6 171H88z"/>
<path fill="#%s" stroke="#172327" stroke-width="5" d="M87 117h146l-3 143 7 25H83l7-25z"/>
%s
<path fill="#c9cbd1" stroke="#67717a" stroke-width="3" d="M83 115l58 13 67-14 29 5-5 34-56-11-50 18-37-11z"/>
<path fill="#fffbed" d="M83 115l58 13-21 19zM141 128l67-14-23 17zM188 133l49-14-6 18z"/>
<path fill="url(#fold)" d="M87 125h146l-3 135H90z"/>
<path fill="none" stroke="#fff6cd" stroke-width="4" opacity=".8" d="M90 256h140M88 266h144"/>
<path stroke="#000" opacity=".29" stroke-width="8" stroke-dasharray="3 6" d="M90 276h142"/>
</g></svg>"""

static func icon(key: String) -> Texture2D:
	var image=Image.new()
	if image.load_svg_from_string(BADGE%[TINT[key],FACES[key]])!=OK:
		push_error("Invalid snack artwork: "+key)
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func cook(key: String,after: bool) -> ArrayMesh:
	tool.set_uv(Vector2.ZERO)
	var tint=Color(TINT[key])
	var foil=Color("d8d9d4")
	var gold=Color("ffd880")
	var width=34. if key=="energy_bar" else 38. if key=="chocolate" else 42.
	var edge=width+3.
	var top=-6. if key=="chocolate" else 1.
	strip(Vector2(0,-8),Vector2(0,65),edge*2.,-27.,top,tint)
	strip(Vector2(0,65),Vector2(0,76),edge*2.+8.,-19.,-14.,tint.lightened(.15))
	for x in range(-36,37,6):
		strip(Vector2(x,65),Vector2(x,76),2.5,-14.,-13.,tint)
	strip(Vector2(0,-10),Vector2(0,0),edge*2.+4.,-26.,top+1.,foil)
	strip(Vector2(0,56),Vector2(0,59),edge*2.,top,top+.5,gold)
	var food=Color("d49342") if key=="energy_bar" else Color("572e25") if key=="chocolate" else Color("edbe72")
	var z=-54. if after else -74.
	var outline=PackedVector2Array([Vector2(-width,-7),Vector2(-width,z+4),Vector2(4-width,z)])
	if after:
		outline.append_array([Vector2(-18,z+2),Vector2(-11,z+7),Vector2(-2,z+4),Vector2(5,z+8),Vector2(13,z+6),Vector2(18,z)])
	outline.append_array([Vector2(width-4,z),Vector2(width,z+4),Vector2(width,-7)])
	slab(outline,-25.,top-4.,food)
	match key:
		"energy_bar":
			strip(Vector2(-edge,44),Vector2(edge,16),14,top,top+.6,Color("f58624"))
			slab([Vector2(1,3),Vector2(18,3),Vector2(4,23),Vector2(18,23),Vector2(-18,53),Vector2(-6,32),Vector2(-19,32)],top+.6,top+1.4,gold)
			for row in range(2 if after else 0,4):
				for col in 5:
					var at=Vector2((col-2)*13+sin(col+row)*3,-65+row*14+cos(col*2+row)*3)
					var axis=Vector2.RIGHT.rotated(row+col*3)*4.
					strip(at-axis,at+axis,6.,top-4.,top-2.,Color("773f26") if (row+col)%3==0 else gold)
		"chocolate":
			for row in range(1 if after else 0,2):
				for x in [-18.,18.]:
					var at=Vector2(x,-57+row*30)
					strip(at-Vector2(0,13),at+Vector2(0,13),32.,top-4.,top,Color("7e402c"))
					strip(at-Vector2(0,10),at+Vector2(0,10),26.,top,top+1.,Color("985438"))
			strip(Vector2(-edge,39),Vector2(edge,20),6.,top,top+.6,gold)
			disc(Vector2(0,29),17,top+.6,top+1.2,gold)
			strip(Vector2(-6,36),Vector2(6,22),9.,top+1.2,top+1.8,food)
		"compressed_biscuit":
			for row in range(2 if after else 0,4):
				for x in [-28.,-10.,10.,28.]:
					disc(Vector2(x,-64+row*15),2.4,top-4.,top-3.4,Color("a96a38"),8)
			slab([Vector2(-34,43),Vector2(-15,19),Vector2(-6,28),Vector2(9,9),Vector2(34,43)],top,top+.6,gold)
			slab([Vector2(-19,43),Vector2(9,21),Vector2(24,43)],top+.6,top+1.,tint)
	return finish()
