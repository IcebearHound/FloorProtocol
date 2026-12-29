extends RefCounted
## Original flat patterns. Cut the same figure for the stair window and
## the silk screen. Only the lamps and joints move, never a pursuing actor.
const SCREEN=preload("res://shaders/seventh_screen.gdshader")
const FACE="""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 274" width="360" height="411">
<path d="M0 0H240V274H0Z" fill="#efe2c5"/>
<path d="M0 0H240V152L220 184 208 90Q157 74 120 34Q80 73 29 89L23 183 0 157Z" fill="#181318"/>
<path d="M21 85Q81 68 120 27Q158 68 219 85 M25 77Q80 63 120 21Q161 64 217 78" fill="none" stroke="#6c4e41" stroke-width="2"/>
<path d="M120 54Q106 74 120 81Q135 74 120 54" fill="#942015"/>
<g id="cheek"><ellipse cx="54" cy="177" rx="30" ry="25" fill="#ba2920" opacity=".73"/>
<path d="M29 115Q44 91 93 111Q56 104 29 115 M30 121Q45 130 61 130Q89 129 100 145L88 140Q61 150 45 133Z" fill="#19161a"/>
<path d="M39 127Q68 122 90 140Q64 154 48 136Z" fill="#fffee7"/>
<path d="M42 128Q67 123 98 143L87 139Q81 153 64 144L60 132Z" fill="#151416"/>
<path d="M45 142L60 151 78 151" stroke="#84291e" fill="none" stroke-width="1.8"/>
<path d="M70 134L73 137 76 134" fill="#ffe4ac"/></g>
<use href="#cheek" xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="#cheek" transform="translate(240 0) scale(-1 1)"/>
<path d="M111 174Q98 169 103 181L119 182 133 182Q143 169 128 174 M113 169L120 131 119 173Z" fill="#ae6b50"/>
<path d="M70 189Q92 206 112 202L120 206 128 202Q149 206 170 189Q150 207 139 209Q121 236 101 209Q89 207 70 189Z" fill="#8d1410"/>
<path d="M103 210Q119 215 137 209Q121 222 103 210Z" fill="#201116"/>
<path d="M19 96L36 186 16 213M205 94L221 219 196 173M116 226L126 264" fill="none" stroke="#ceb58d" stroke-width="1.2"/>
</svg>"""

# Side-facing, articulated wedding puppet. Cream slits transmit the lamp;
# the unpainted margin leaves space for the crown to turn on its shoulder.
const PLAYER="""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 600" width="600" height="900">
<g fill="#190e17" stroke="#170c0a" stroke-width="5" stroke-linejoin="round">
<path d="M186 178Q128 192 118 263L87 321 54 398 150 384 189 290 242 277Q309 345 355 332L338 231 309 238Q283 183 256 184L213 192Z"/>
<path d="M179 270L165 316Q144 423 87 532L120 542 148 546 192 543 228 551 273 547 312 532Q263 460 261 334L246 263Z"/>
<path d="M147 545L142 573 193 573 212 568 194 554 183 542M231 543L239 568 307 568Q305 554 282 557L267 540Z"/>
<path d="M125 107Q103 73 140 56Q185 41 199 90Q227 62 254 108L260 131 275 144 263 150 267 156 260 162 263 172Q258 179 237 173L230 193 183 197 185 163Q148 169 139 136Q108 227 108 310Q69 233 104 172Q62 201 73 226Q39 182 105 136Z"/>
<path d="M148 94L109 62 157 73Q136 35 172 31L193 61 214 23 235 66 281 52 256 100Z"/>
<path d="M310 235L308 206 296 199 297 187 316 195 329 169 335 174 327 201 338 206 332 237Z"/>
</g>
<g fill="#b03618" stroke="#1e1010" stroke-width="4">
<path d="M179 197Q206 206 239 190L260 201 246 250 250 269 169 268 165 218Z"/>
<path d="M179 306L252 306Q254 427 300 523L260 531 242 392 246 533 213 537 206 391 197 534 161 531 179 402 142 531 102 524Q158 424 179 306Z"/>
<path d="M150 210Q122 237 127 271L68 382 141 372 181 263Z M261 210L301 257 333 239 343 320Q267 296 252 262Z"/>
<path d="M242 100Q214 106 218 130L198 130 198 152 222 163 225 178 236 167 256 171 254 156 263 153 253 148 268 143 254 133Z" fill="#ffda9a"/>
<path d="M235 137Q238 124 254 122L249 131Z" fill="#140d15"/>
</g>
<g stroke="#ffda88" fill="none" stroke-linecap="round">
<path d="M146 126Q144 62 181 91T219 82L249 94 M152 69L201 84 213 45 228 79 245 75 M163 94Q138 128 163 133T191 113T169 109T162 121 M177 148L173 170M166 146L157 186M155 144L140 198" stroke-width="4"/>
<path d="M111 166Q85 213 99 263 M178 202L240 248 M236 199L199 241 M176 278H247M174 298H251 M93 350L150 340M76 371L144 360 M289 255L318 307 336 310 M330 296L322 252 M122 499Q177 514 293 503 M170 327L207 343 248 324" stroke-width="5"/>
<path d="M111 382L93 392M129 379L120 390M148 376L145 387 M182 365L173 418M196 358L189 462 M214 358L220 463 M234 359L242 413 M261 456L277 495" stroke-width="3"/>
<path d="M197 234Q194 252 210 251Q230 251 223 240 M129 311Q117 326 133 328T155 309T142 298T130 311 M279 263Q275 280 291 281" stroke-width="4"/>
<g fill="#ffe2a2" stroke-width="3">
<circle cx="216" cy="26" r="7"/><circle cx="171" cy="39" r="6"/><circle cx="135" cy="86" r="8"/>
<circle cx="217" cy="94" r="7"/><circle cx="191" cy="137" r="8"/>
<circle cx="151" cy="252" r="7"/><circle cx="274" cy="239" r="6"/>
<circle cx="212" cy="288" r="6"/><circle cx="184" cy="287" r="3"/><circle cx="238" cy="287" r="3"/>
</g></g></svg>"""

# The shadow master is cut from the darker hide. The nail at (60,354)
# and the centre joint at (201,482) are the two thread anchors on screen.
const HAND="""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 520" width="500" height="650">
<g stroke="#200e14" stroke-width="8" fill="#29131a" stroke-linejoin="round">
<path d="M89 -15L357 -15 331 113 301 143 297 187 347 275 370 353 337 418
 332 368 310 320 279 296 291 365 267 442 243 478 245 431 239 359 213 312
 229 398 211 478 190 509 187 458 176 400 150 313 151 389 121 447 95 474
 102 422 111 369 91 279 67 352 27 384 43 313 43 233 104 187 145 167 146 107Z"/>
<path fill="#9e2c17" d="M60 -13H392L354 116 327 107 304 134 276 123 245 146 205 139
 170 148 140 125 108 131 84 111 52 118Z"/>
<path fill="#55131b" d="M37 68Q200 114 370 40L361 83Q205 151 38 102Z"/>
</g>
<g stroke="#edb660" stroke-width="4" fill="none" stroke-linejoin="round">
<path d="M110 -7L124 73 150 63 166 74 184 59 204 73 220 51 248 68 263 45 289 53 302 32 326 34 342 -12M63 77Q206 115 345 55M61 98Q184 136 354 77"/>
<path d="M165 157L120 260 153 299M178 153L146 237M292 154L311 255 274 283M279 159L289 225
 M97 213L59 249 60 295M134 302L134 369 117 407M198 317L213 399 205 446M267 318L277 363 259 411M334 282L356 351 345 380"/>
<path d="M126 6Q172 14 156 41T133 28Q150 22 151 32M306 8Q290 39 277 19T263 8M184 12L211 40 235 8"/>
<circle cx="221" cy="224" r="56"/><circle cx="221" cy="224" r="44"/>
<path d="M220 178Q255 232 220 224Q168 214 220 178 M180 230Q222 183 221 225Q220 260 180 230 M225 266Q180 230 221 225Q259 219 225 266 M263 221Q218 266 221 225Q225 193 263 221"/>
</g>
<g stroke="#e7a450" stroke-width="4" fill="#a42113">
<circle cx="62" cy="265" r="11"/><circle cx="131" cy="366" r="14"/><circle cx="202" cy="397" r="14"/>
<circle cx="266" cy="360" r="13"/><circle cx="349" cy="336" r="11"/><circle cx="222" cy="226" r="12"/>
<path d="M32 375L58 310 68 322 61 352Z M103 459L125 401 135 415 124 438Z M194 497L194 435 210 446 208 473Z M250 464L253 408 266 415 264 441Z M339 401L343 351 358 355Z"/>
</g></svg>"""

static var face: ImageTexture
static var player: ImageTexture
static var hand: ImageTexture

static func stock(svg: String) -> ImageTexture:
	var sheet=Image.new()
	if sheet.load_svg_from_string(svg)!=OK: return null
	sheet.generate_mipmaps()
	return ImageTexture.create_from_image(sheet)

static func portrait(parent: Node3D):
	if face==null: face=stock(FACE)
	var m=StandardMaterial3D.new()
	m.albedo_texture=face
	m.roughness=.92
	quad(parent,Vector2(.343,.392),Vector3(0,.005,.139),m,"Rouge")

static func quad(parent: Node3D,size: Vector2,at: Vector3,m: Material,key: String,layer=1) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	var mesh=QuadMesh.new()
	mesh.size=size
	node.name=key; node.mesh=mesh; node.material_override=m; node.position=at
	node.layers=layer; node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("optical_only",true)
	parent.add_child(node)
	return node

static func theatre(parent: Node3D,size: Vector2,at: Vector3,layer=1,preview=false) -> ShaderMaterial:
	if player==null: player=stock(PLAYER)
	if hand==null: hand=stock(HAND)
	var film=ShaderMaterial.new()
	film.shader=SCREEN
	film.set_shader_parameter("puppet",player)
	film.set_shader_parameter("hand",hand)
	film.set_shader_parameter("preview",preview)
	var silk=quad(parent,size,at,film,"SilkScreen",layer)
	if not preview:
		silk.mesh.subdivide_width=56
		silk.mesh.subdivide_depth=28
		silk.extra_cull_margin=.26
	return film
