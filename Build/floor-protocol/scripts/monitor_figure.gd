extends RefCounted
## One anonymous, cached exposure per pose. All positions are in feed units
## relative to the soles. No world lookup, per-player styling or scene clock.
const CROUCH := 1
const BADGE := 2
const ODD := 4
static var _atlas: Texture2D
static var _frames: Dictionary[int, ArrayMesh] = {}

static func draw(c: Control, foot: Vector2, s: float, red: bool, crouch: bool, badge: bool, walk: bool, index: int, elapsed: float) -> void:
	var mode := ODD if red else ((CROUCH if crouch else 0) | (BADGE if badge else 0))
	var phase := 0
	if walk:
		phase = 1 + posmod(floori(elapsed * 8.0) + index * 2, 8)
	elif red:
		phase = 11 + roundi(2.0 * sin(floor(elapsed * 3.0) * .29 + index))
	if not _atlas:
		var plate := _plate()
		if plate.is_empty(): return
		_atlas = ImageTexture.create_from_image(plate)
	var key := mode * 16 + phase
	if not _frames.has(key):
		_frames[key] = _pose(mode, phase)
	c.draw_mesh(_frames[key], _atlas, Transform2D(0, Vector2(s, s), 0, foot))

# Gradients are baked with the cutouts at twice the native feed resolution.
# The flat exposure also lets the existing scan lines run across the subject.
const FILM := """
<svg xmlns="http://www.w3.org/2000/svg" width="336" height="228" viewBox="0 0 168 114">
<defs>
<linearGradient id="twill" x2=".9" y2=".32">
<stop stop-color="#6e8177"/><stop offset=".16" stop-color="#c4d0bf"/><stop offset=".42" stop-color="#91a79b"/><stop offset=".74" stop-color="#556c62"/><stop offset="1" stop-color="#1b2928"/></linearGradient>
<linearGradient id="shade" x2=".85" y2=".53">
<stop stop-color="#98afa2"/><stop offset=".36" stop-color="#5d766b"/><stop offset=".87" stop-color="#202c2b"/><stop offset="1" stop-color="#47554e"/></linearGradient>
<linearGradient id="canvas" x2=".97" y2=".12">
<stop stop-color="#73877b"/><stop offset=".16" stop-color="#4b6057"/><stop offset=".7" stop-color="#182320"/><stop offset="1" stop-color="#0d1616"/></linearGradient>
<linearGradient id="back" x2=".9" y2=".13">
<stop stop-color="#182320"/><stop offset=".67" stop-color="#374941"/><stop offset="1" stop-color="#131c1b"/></linearGradient>
<linearGradient id="skin" x2=".83" y2=".46">
<stop stop-color="#c8c8ae"/><stop offset=".29" stop-color="#a0a68e"/><stop offset=".63" stop-color="#535a4b"/><stop offset="1" stop-color="#222822"/></linearGradient>
<linearGradient id="wool" x2=".33" y2=".94">
<stop stop-color="#a7afa0"/><stop offset=".2" stop-color="#3b4941"/><stop offset=".57" stop-color="#121b18"/><stop offset="1" stop-color="#050a0a"/></linearGradient>
<linearGradient id="linen" x2=".97" y2=".22">
<stop stop-color="#687265"/><stop offset=".18" stop-color="#c2c6ad"/><stop offset=".46" stop-color="#878e79"/><stop offset=".79" stop-color="#424b40"/><stop offset="1" stop-color="#1c251f"/></linearGradient>
<linearGradient id="seam" x2=".11" y2=".95">
<stop stop-color="#dbe0cd"/><stop offset=".18" stop-color="#9fae9b"/><stop offset=".73" stop-color="#3e4b40"/><stop offset="1" stop-color="#1a221d"/></linearGradient>
<linearGradient id="paper" x2=".57" y2=".85">
<stop stop-color="#ffffed"/><stop offset=".72" stop-color="#e6e9cb"/><stop offset="1" stop-color="#b5bda5"/></linearGradient>
<radialGradient id="umbra">
<stop stop-color="#040907" stop-opacity=".94"/><stop offset=".53" stop-color="#07110e" stop-opacity=".64"/><stop offset="1" stop-color="#030705" stop-opacity="0"/></radialGradient>
</defs>
"""
const SHADOW := """
<ellipse cx="17" cy="4" rx="34" ry="6.8" transform="rotate(9 17 4)" fill="url(#umbra)" opacity=".52"/>
<ellipse cx="9" cy="2" rx="22" ry="4" transform="rotate(8 9 2)" fill="url(#umbra)" opacity=".48"/>
<ellipse cx="1" cy=".3" rx="21" ry="3.3" fill="url(#umbra)" opacity=".79"/>
"""

# The leg pivots at the hip. Boot and contact patch have separate transforms:
# a lifted sole does not lift the shadow off the floor.
const TROUSER := """
<path fill="url(#%s)" d="M-5 0L5 1Q3 7 3.7 14L3 18 4 21 3 25Q4 31 3 38L-3.3 38 -4.5 35 -3.4 33Q-5 28 -4.8 25L-4 22Q-5.5 20 -4 18Q-6 8 -5 0"/>
<path fill="#0a1615" opacity=".6" d="M-5 6Q-2 8 3 9L-3 9 -4 16ZM-4 20L3 18 -3 21Q1 21 2 23L-4 22ZM-4 31Q-2 34 3 35L-3 34 2 36 -3 37Z"/>
<path fill="#b4c3b5" opacity=".32" d="M-4 10L-2 10 -4 17ZM-4 18L2 17Q-2 19 -3 19ZM-4 23Q-2 22 2 24L-2 25 -3 30ZM-3 32L2 34 -3 33Z"/>
<path fill="none" stroke="#afc2b1" stroke-width=".38" opacity=".4" d="M-4 6L-3.5 17 -4 21 -3 33M-4 10L-3 11 1 11 1 15 -3 16"/>
"""
const KNEEL := """
<path fill="url(#canvas)" d="M8 -21L3 -24 -4 -24Q-9 -27 -14 -26Q-20 -25 -18 -19L-15 -16 -11 -8 -11 -4 -4 -3 -3 -7 -6 -13 -7 -16 4 -13Z"/>
<path fill="#0d1816" d="M-15 -19Q-7 -23 0 -20L6 -13 -8 -15 -4 -11 -12 -15 -8 -14 -15 -17ZM-12 -9L-4 -10 -9 -8 -5 -5 -11 -6Z"/>
<path fill="#a3b2a4" opacity=".55" d="M-18 -21Q-19 -27 -10 -25Q-15 -24 -16 -20L-13 -17 -16 -18ZM-13 -15L-9 -10 -12 -12ZM-15 -20L-11 -22 -8 -21Z"/>
"""
const FOLDED := """
<path fill="url(#back)" d="M-2 -21Q2 -25 8 -21L12 -12 12 -10 16 -8 16 -2 6 -1Q1 -1 1 -6Z"/>
<path fill="#0a1412" d="M2 -11L9 -14 4 -11 11 -10 9 -6 16 -7 15 -2 4 -2Q1 -4 2 -11Z"/>
<path fill="#96a598" opacity=".46" d="M1 -17L7 -15 3 -14ZM2 -10L8 -10 4 -8 3 -5Z"/>
"""
const BOOT := """
<path fill="#08100f" d="M-3 -6L3 -5 3.3 -1 2 0 -6 0Q-8 -.4 -7 -2L-4 -4Z"/>
<path fill="url(#wool)" d="M-3 -5L2 -4 2 -2 -5 -1 -7 -2 -4 -4Z"/>
<path fill="#7d8a7d" opacity=".52" d="M-7 -2L-5 -3 -3 -2Z"/>
"""

# A foreshortened work jacket: set-in yoke, folded collar, inset pockets
# and a broken band of reflected light, never a name or a unit insignia.
const JACKET := """
<path fill="#111b19" d="M-11 4L-4 -1 5 0 12 3 10 14 9 24 10 34Q4 36 -10 35L-9 20Z"/>
<path fill="url(#twill)" d="M-5 0L-12 3 -10 11Q-7 18 -10 24L-9 27Q-13 32 -2 33L9 32 10 29 9 26Q11 24 8 19L11 4 4 1Z"/>
<path fill="#151d18" opacity=".56" d="M-9 6L-1 12 6 7 9 8 3 11 4 16 8 13Q5 19 10 23L5 22 8 26Q3 30 -8 26Q0 31 8 29L10 32 -9 33 -9 30 -4 31 -9 28Q-6 28 0 25L-5 24 1 20Z"/>
<path fill="#d5dfcf" opacity=".65" d="M-11 3L-4 .5 -6 3 -9 4 -8 9 -10 8ZM2 2L7 2 10 4 4 4ZM-8 20L-3 19 -7 22 -1 22 -8 23ZM2 26L8 24 5 26Z"/>
<path fill="url(#shade)" d="M-9 11L-3 11 -3 17 -5 18 -8 17ZM1 11L7 10 6 16 2 17Z"/>
<path fill="url(#twill)" d="M-9 10L-3 10 -4 13 -9 12ZM1 10L7 9 7 11 1 12Z"/>
<path fill="#deead8" opacity=".53" d="M-10 8H-3V9H-9ZM1 8L8 7 8 8 1 9Z"/>
<path stroke="#d8e2d4" opacity=".5" stroke-width=".32" fill="none" d="M-8 12V17H-3V12M1 12V17L6 16V12M-8 26L-4 21M7 25L3 20M-7 31L7 31"/>
<path fill="#162620" d="M-2 8H-1L-.2 33H-1.5Z"/>
<path fill="#d9ddcf" opacity=".54" d="M-2 9L-1.3 9 -1 24ZM-8 26L-4 23 -6 26Z"/>
<path fill="#17211e" d="M-6 1L-4 -2 4 -3 6 2 -2 10Z"/>
<path fill="#697e70" d="M-5 -.5L-6 5 -4 4 -2 9ZM5 -1L6 4 2 4 -1 9Z"/>
<path fill="#cad3be" d="M-6 0L-4 -2 -3 3ZM5 -.4L4 2 0 6Z"/>
"""
const WORKER := """
<path fill="#29332c" d="M-3 10L-4 16 -1 20 4 15 3 8Z"/>
<path fill="url(#skin)" d="M-5 5Q-5 1 1 2L5 6 4 10 1 14 -2 15 -4 13 -4.5 10 -5.6 10 -4.8 8Z"/>
<path fill="#353a31" d="M-5 7L0 7 -3 8 -2 9 -4 9ZM-4 12L-1 12 -2 13Z"/>
<path fill="#e1dfc1" opacity=".56" d="M-5 7L-4 7 -4 10 -5.5 10ZM-3.6 10L-1 9 -3 11Z"/>
<path fill="url(#wool)" d="M-5 7Q-6 4 -5 3L-6 3 -4 2Q-2 -.4 0 .7L1 0 2 .7Q6 .5 6 6L5 10 3 12 2 8 1 7 .6 9 -.6 6 -2 5 -4.5 6Z"/>
<path fill="#97a494" opacity=".3" d="M-4 4L-3 2 1 1 -2 2ZM2 8Q5 5 4 9L2 10Z"/>
"""
const SLEEVE := """
<path fill="url(#%s)" d="M-8 4Q-13 0 -14 8L-15 15Q-18 19 -16 21Q-17 23 -16 27L-16 32 -11 33 -10 29 -11 26Q-9 21 -11 17L-9 12Z"/>
<path fill="#1e3029" opacity=".66" d="M-10 5L-12 11 -10 12ZM-16 17L-11 15 -14 19Q-10 17 -12 21L-16 22 -14 24Q-16 25 -11 29L-10 21 -12 20Z"/>
<path fill="#cbdbce" opacity=".7" d="M-14 9L-12 4 -10 4 -13 7ZM-14 11L-10 12 -11 13 -14 12ZM-16 19L-13 17 -15 20ZM-16 23L-12 26 -16 25Z"/>
<path fill="#1a2523" d="M-16 30L-11 31 -11 33 -16 33Z"/>
<path fill="url(#skin)" d="M-15 32L-12 33 -10.8 36Q-11 37 -12.6 35L-12 38 -13 39 -14 37 -14 39Q-17 38 -15 32"/>
"""
const PROOF := """
<path fill="url(#shade)" d="M9 3Q15 2 16 12L17 15 20 11 24 14 22 19Q17 26 13 21L10 15Z"/>
<path fill="#aec3b4" d="M10 4Q13 3 14 8L12 6ZM11 11L15 9 16 10 11 12ZM15 15L17 15 19 12 18 16 15 19Z"/>
<path fill="#0c1917" d="M12 14L14 19 16 17 15 21 20 18 17 22 14 21ZM19 11L23 14 22 16 18 13Z"/>
<path fill="url(#skin)" d="M19 12L21 9 26 8 25 15 22 16Z"/>
<g transform="rotate(6 26 11)">
<path fill="#19211d" d="M20 3H33V21H20Z"/>
<path fill="url(#paper)" d="M21 3H33V19H21Z"/>
<path fill="#768073" d="M25 4H29V5H25ZM21 16H33V17H21Z"/>
<path fill="#ffffff" opacity=".56" d="M21 4H22V15H21ZM22 5L33 4 22 11Z"/>
<path fill="url(#skin)" d="M19 12L22 10 24 11 23 12 21 13 21 15 19 14ZM20 15L22 15 21 16 20 16Z"/>
</g>
"""

# The other outline still wears the building's clothes. Its weight hangs
# from one shoulder; the head sits well to one side of the load-bearing leg.
const OLD_COAT := """
<path fill="url(#linen)" d="M-12 -83L-5 -88 3 -86 12 -80Q6 -66 8 -53L7 -46 9 -30 7 -32 6 -29 3 -31 0 -29 -2 -33 -4 -28 -8 -30 -10 -29 -10 -33 -14 -30Q-11 -52 -11 -62Z"/>
<path fill="#17201c" opacity=".64" d="M-11 -82Q-8 -77 -10 -69L-7 -57 -6 -66Q-3 -57 -7 -37L-8 -47 -10 -31 -9 -50 -12 -41ZM-5 -85L-1 -74 6 -84Q4 -81 2 -65L7 -75Q4 -70 4 -58L7 -63Q5 -55 8 -32L3 -43 3 -32 0 -38 2 -55 -1 -51 -2 -32 -5 -41Q0 -55 -1 -62Z"/>
<path fill="#c0c2aa" opacity=".42" d="M-11 -82L-6 -86 -6 -80 -9 -81 -7 -73ZM-6 -65L-2 -72 -5 -56ZM2 -84L9 -80 5 -80 0 -74ZM0 -70L2 -74 0 -59 -1 -58ZM-11 -51L-7 -58 -10 -48 -9 -43 -10 -34ZM-5 -48L-3 -52 -6 -31Z"/>
<path fill="#1c2820" d="M-11 -74L-5 -72 -7 -71 -11 -72ZM0 -72L7 -71 4 -69 1 -70ZM-8 -51L-2 -54 -4 -52 -7 -49Z"/>
<path fill="none" stroke="url(#seam)" stroke-width=".61" opacity=".75" d="M-10 -73L-10 -65 -6 -64 -6 -71M-4 -83L-2 -73 -3 -64 -3 -54 -4 -45 -6 -31M-9 -53L-12 -48 -12 -32M2 -61L0 -51 1 -39 -1 -30M5 -58L4 -46 6 -44"/>
<path fill="#404b40" d="M-10 -81L-8 -86 -3 -89 1 -87 5 -84 3 -78 -3 -74Z"/>
<path fill="#151b17" d="M-8 -85L-3 -88 3 -85 -1 -78Z"/>
<path fill="url(#skin)" d="M-13 -111L-8 -113Q-9 -103 -2 -91L1 -86 -2 -81 -6 -85 -8 -94 -10 -102Z"/>
<path fill="#171e19" d="M-13 -110Q-9 -106 -7 -100L-5 -94 -7 -97 -4 -84 -8 -94Z"/>
<path fill="#a6ad94" d="M-10 -102L-8 -102Q-7 -95 -5 -89L-9 -98ZM-4 -93L1 -85 -1 -86Z"/>
"""
const RAG_LEFT := """
<path fill="url(#linen)" d="M-8 -84Q-13 -85 -15 -79L-18 -66 -20 -62 -19 -60Q-25 -50 -22 -48L-24 -46Q-24 -33 -29 -21L-27 -19 -24 -20Q-20 -31 -17 -47L-16 -54Q-12 -62 -11 -72Z"/>
<path fill="#2b352e" d="M-11 -80L-15 -67 -15 -73 -19 -62 -16 -66 -18 -60 -20 -60 -19 -57 -21 -50 -17 -55 -14 -67ZM-22 -49L-20 -45 -24 -31 -24 -26 -28 -20 -25 -22 -24 -20 -22 -28 -19 -38 -17 -51 -19 -49Z"/>
<path fill="#abb19d" d="M-15 -76L-12 -81 -10 -82 -13 -81ZM-21 -56L-20 -59 -18 -59ZM-23 -46L-19 -49 -22 -45 -23 -39ZM-27 -22L-25 -30 -25 -25Z"/>
<path fill="url(#skin)" d="M-28 -21L-25 -20 -27 -14 -27 -10 -28 -8 -29 -12 -29 -8 -28 -5 -29 -5 -31 -9 -30 -13Z"/>
<path fill="#c3c3a8" opacity=".6" d="M-28 -20L-27 -19 -29 -13 -30 -9 -30 -13Z"/>
"""
const RAG_RIGHT := """
<path fill="url(#linen)" d="M7 -82Q14 -81 15 -76L15 -70Q22 -55 20 -52L25 -43 25 -39Q28 -34 25 -30L24 -17Q19 -14 19 -19L20 -34 18 -41 13 -57 11 -65 8 -68Z"/>
<path fill="#253128" d="M10 -79L14 -75 13 -70 18 -61 17 -60 21 -54 20 -50 23 -46 24 -39 22 -40 26 -35 24 -31 23 -20 21 -17 22 -34 20 -39 17 -52 13 -62Z"/>
<path fill="#a6ae99" d="M13 -68L15 -67 17 -57ZM17 -52L20 -53 21 -48ZM19 -43L23 -40 19 -41ZM20 -34L24 -36 21 -32 20 -24Z"/>
<path fill="url(#skin)" d="M20 -17L23 -16 23 -12 24 -9 23 -4 22 -3 22 -7 21 -4 20 -5 20 -9 18 -7 18 -10 20 -13Z"/>
"""
const BOW := """
<path fill="url(#skin)" d="M-17 -117Q-15 -123 -10 -121L-6 -115 -8 -109 -12 -105 -15 -106 -16 -109 -18 -109 -17 -111Z"/>
<path fill="#2c342a" d="M-16 -114L-8 -115 -12 -111 -16 -112 -14 -110 -10 -111 -15 -109ZM-15 -107L-12 -108 -13 -106Z"/>
<path fill="url(#wool)" d="M-19 -107Q-19 -114 -18 -117Q-18 -121 -12 -123L-13 -122Q-8 -123 -6 -119Q-5 -117 -5 -111L-4 -108 -6 -109 -6 -104 -7 -106 -8 -101 -9 -114 -11 -109 -10 -113 -13 -111 -12 -114 -15 -112 -14 -114 -17 -112 -17 -106 -18 -111Z"/>
<path fill="#8c9280" opacity=".61" d="M-18 -116Q-16 -122 -13 -122L-16 -119ZM-8 -119L-6 -118 -6 -111Z"/>
"""

const CONTACT := '<ellipse cx="0" cy="0" rx="8" ry="1.6" fill="url(#umbra)"/>'

# One small plate for every monitor, instead of decoding an SVG per frame on
# the first walk cycle. Each cell maps atlas coordinates to a joint-local box.
const SIZE := Vector2(168, 114)
enum Part { COAT, LEFT, RIGHT, JACKET, NEAR_LEG, FAR_LEG, BOW, HEAD, NEAR_ARM, FAR_ARM, CARD, BOOT, SHADE, CONTACT, KNEE, FOLDED }
const CELLS := [
	[Vector2(0, 0), Rect2(-16, -115, 30, 90), OLD_COAT],
	[Vector2(30, 0), Rect2(-32, -86, 26, 84), RAG_LEFT],
	[Vector2(56, 0), Rect2(4, -84, 26, 84), RAG_RIGHT],
	[Vector2(82, 0), Rect2(-14, -5, 28, 42), JACKET],
	[Vector2(110, 0), Rect2(-7, -2, 14, 42), TROUSER % "canvas"],
	[Vector2(124, 0), Rect2(-7, -2, 14, 42), TROUSER % "back"],
	[Vector2(138, 0), Rect2(-21, -125, 20, 26), BOW],
	[Vector2(138, 26), Rect2(-8, -2, 16, 24), WORKER],
	[Vector2(82, 42), Rect2(-19, 0, 13, 42), SLEEVE % "twill"],
	[Vector2(95, 42), Rect2(-19, 0, 13, 42), SLEEVE % "shade"],
	[Vector2(108, 42), Rect2(7, 0, 30, 26), PROOF],
	[Vector2(140, 52), Rect2(-9, -8, 14, 10), BOOT],
	[Vector2(0, 92), Rect2(-23, -5, 76, 20), SHADOW],
	[Vector2(140, 62), Rect2(-9, -3, 18, 6), CONTACT],
	[Vector2(108, 68), Rect2(-21, -28, 32, 28), KNEEL],
	[Vector2(140, 69), Rect2(-4, -26, 24, 30), FOLDED],
]

static func _plate() -> Image:
	var film := FILM
	for cell in CELLS:
		var offset: Vector2 = cell[0] - cell[1].position
		film += '<g transform="translate(%d %d)">%s</g>' % [offset.x, offset.y, cell[2]]
	var image := Image.new()
	if image.load_svg_from_string(film + '</svg>') != OK: return Image.new()
	return image

class Pose:
	var vertex := PackedVector2Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	var color := PackedColorArray()

	func add(part: Part, xf := Transform2D.IDENTITY, weight := 1.0) -> void:
		var first := vertex.size()
		var cell: Array = CELLS[part]
		var box: Rect2 = cell[1]
		for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			var offset: Vector2 = corner * box.size
			vertex.append(xf * (box.position + offset))
			uv.append((cell[0] + offset) / SIZE)
			color.append(Color(1, 1, 1, weight))
		for i in [0, 1, 2, 0, 2, 3]: index.append(first + i)

	func finish() -> ArrayMesh:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = vertex
		data[Mesh.ARRAY_INDEX] = index
		data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_COLOR] = color
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		return mesh

static func _pivot(at: Vector2, degrees: float) -> Transform2D:
	var angle := deg_to_rad(degrees)
	return Transform2D(angle, at - at.rotated(angle))

static func _leg(p: Pose, side: int, low: bool, odd: bool, stride: float, lift: float) -> void:
	var toe := side * ((9.0 if odd else 7.0) + stride * 4.0)
	var step := Vector2(side * stride * 2.8, -lift)
	if low: toe = (-7.0 if side < 0 else 15.0) + step.x
	p.add(Part.CONTACT, Transform2D(0, Vector2(toe + side, 0)), 1.0 - lift * .13)
	if low:
		p.add(Part.KNEE if side < 0 else Part.FOLDED, Transform2D(0, step))
	else:
		var hip := Vector2(side * 4.5, -44.0 if odd else -42.0)
		var axis := (Vector2(toe, -4.0 - lift) - hip) / 38.0
		p.add(Part.NEAR_LEG if side < 0 else Part.FAR_LEG, Transform2D(Vector2(-side, 0), axis, hip))
	p.add(Part.BOOT, Transform2D(deg_to_rad(side * lift * 3.0), Vector2(-side, 1), 0, Vector2(toe, -lift)))

static func _worker(p: Pose, low: bool, badge: bool, swing: float, dip: float) -> void:
	var top := Transform2D(0, Vector2(swing * .8, (-38.0 if low else -74.0) + dip))
	var reach := .60 if low else 1.0
	var left := Vector2(.105 * swing - (.1 if low else .01), reach - swing * .09)
	var right := Vector2(.02 - .17 * swing, reach + swing * .05)
	p.add(Part.NEAR_ARM, Transform2D(Vector2.RIGHT, left, top.origin))
	if not badge: p.add(Part.FAR_ARM, Transform2D(Vector2.LEFT, right, top.origin))
	var lean := Transform2D(Vector2.RIGHT, Vector2(.29, .61), Vector2(-3, 0))
	p.add(Part.JACKET, top * lean if low else top)
	if badge: p.add(Part.CARD, top)
	var head := top * Transform2D(0, Vector2(-4 if low else 0, -16))
	p.add(Part.HEAD, head * _pivot(Vector2(0, 10), -22) if low else head)

static func _pose(mode: int, phase: int) -> ArrayMesh:
	var odd := mode == ODD
	var low := bool(mode & CROUCH)
	var walking := phase > 0 and phase <= 8
	var angle := (phase - 1) * TAU / 8.0
	var stride := cos(angle) if walking else 0.0
	var rise := sin(angle) if walking else 0.0
	var p := Pose.new()
	p.add(Part.SHADE)
	for side in [-1, 1]:
		var lift := maxf(0.0, side * (rise + stride * .78)) * (1.9 if low else 4.0)
		_leg(p, side, low, odd, stride, lift)
	if odd:
		var tilt := rise if walking else (phase - 11) * .5
		p.add(Part.LEFT, _pivot(Vector2(-12, -80), 2.0 * stride))
		p.add(Part.RIGHT, _pivot(Vector2(11, -78), -2.8 * stride))
		p.add(Part.COAT)
		p.add(Part.BOW, _pivot(Vector2(-9, -109), -8.0 + tilt * 6.0))
	else:
		_worker(p, low, bool(mode & BADGE), stride, absf(rise))
	return p.finish()
