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

static var face: ImageTexture
static var player: ImageTexture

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
	var film=ShaderMaterial.new()
	film.shader=SCREEN
	film.set_shader_parameter("puppet",player)
	film.set_shader_parameter("preview",preview)
	quad(parent,size,at,film,"SilkScreen",layer)
	return film
