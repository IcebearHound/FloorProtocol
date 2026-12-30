extends Control
## A single physical gate for all the paintings. Coordinates are on the negative,
## not the HUD: the handles and the ink have to follow the camera, even on 4:3.
const Frame=preload("res://scripts/field_frame.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const TYPE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const PEN=preload("res://scripts/horror_typography.gd").FONT
const DARK=Color("030611")
const INK=Color("152443")
const MILK=Color("fff5e5")
const HONEY=Color("ffd390")
const BLUE=Color("a6c8ff")
const RED=Color("a11e13")
const PLATE=Rect2(0,0,1672,941)
const MID=Vector2(836,470.5)

var art={}
var gate: Rect2
var ratio=1.
var pan=Vector2.ZERO
var lens=1.
var glow: GradientTexture2D
var shade: GradientTexture2D

func negatives(names: Array):
	# Only open the two to five plates used by this ending; no campaign preload.
	for key in names:
		art[key]=load("res://assets/last_shift/"+key+".webp")
	glow=GradientTexture2D.new()
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(.5,1.)
	glow.width=128; glow.height=128
	glow.gradient=Gradient.new()
	glow.gradient.offsets=PackedFloat32Array([0.,.26,1.])
	glow.gradient.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,.38),Color(1.,1.,1.,0.)])
	shade=GradientTexture2D.new()
	shade.fill_to=Vector2.DOWN
	shade.gradient=Gradient.new()
	shade.gradient.colors=PackedColorArray([Color(DARK,0.),DARK])

func expose():
	var screen=Frame.screen(self)
	draw_rect(screen,DARK)
	ratio=minf(screen.size.x/PLATE.size.x,screen.size.y/PLATE.size.y)
	gate=Rect2(screen.get_center()-MID*ratio,PLATE.size*ratio)
	frame()

func matte():
	draw_set_transform(Vector2.ZERO)
	var s=Frame.screen(self)
	if gate.position.y>s.position.y:
		draw_rect(Rect2(s.position,Vector2(s.size.x,gate.position.y-s.position.y)),DARK)
		draw_rect(Rect2(s.position.x,gate.end.y,s.size.x,s.end.y-gate.end.y),DARK)
	if gate.position.x>s.position.x:
		draw_rect(Rect2(s.position,Vector2(gate.position.x-s.position.x,s.size.y)),DARK)
		draw_rect(Rect2(gate.end.x,s.position.y,s.end.x-gate.end.x,s.size.y),DARK)

func frame(zoom=1.,at=MID,shift=Vector2.ZERO):
	lens=zoom; pan=at*(1.-lens)+shift
	place()

func place(at=Vector2.ZERO,roll=0.,stretch=Vector2.ONE):
	draw_set_transform(gate.position+(pan+at*lens)*ratio,roll,stretch*(ratio*lens))

func shot(key: String,tint=Color.WHITE):
	draw_texture_rect(art[key],PLATE,false,tint)

func veil(amount: float,c=DARK):
	if amount>0.: draw_rect(PLATE,Color(c,clampf(amount,0.,1.)))

func halo(at: Vector2,r: Vector2,c: Color):
	draw_texture_rect(glow,Rect2(at-r,r*2.),false,c)

func motes(t: float,field: Rect2):
	for i in 54:
		var a=fposmod(t*(.038+.004*(i%9))+i*.612,1.)
		var p=field.position+field.size*Vector2(fposmod(.381*i+.04*sin(i+a*5.),1.),1.-a)
		draw_circle(p,1.+.69*sin(i),Color(MILK,.51*sin(PI*a)),true,-1.,true)

func rain(t: float,field: Rect2):
	for i in 43:
		var a=fposmod(t*(.19+.088*(i%6))+i*.451,1.)
		var p=field.position+field.size*Vector2(fposmod(.378*i,1.),a*a)
		var col=Color(MILK,sin(PI*a)*.54)
		draw_line(p,p+Vector2(.8,8.+(i%4)*4.),Color(col,col.a*.5),1.3,true)
		draw_circle(p+Vector2(.8,8.+(i%4)*4.),1.34,col,true,-1.,true)

func letter(at: Vector2,words: String,px: int,color: Color,font: Font=TYPE,center=false):
	var left=at
	if center: left.x-=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string(font,left,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func voice(text: String,alpha: float,who=""):
	if alpha<=0.: return
	draw_texture_rect(shade,Rect2(0,596,1672,345),false,Color(1.,1.,1.,alpha*.86))
	if not who.is_empty():
		letter(Vector2(836,759),who,25,Color(HONEY,alpha),TYPE,true)
	letter(Vector2(836,827),text,43,Color(MILK,alpha),PEN,true)

func name_on_paper(at: Vector2,person: String,width: float,alpha=1.,angle=-.046):
	var raw=PEN.get_string_size(person,HORIZONTAL_ALIGNMENT_LEFT,-1,59).x
	place(at,angle,Vector2.ONE*minf(1.,width/maxf(1.,raw)))
	letter(Vector2.ZERO,person,59,Color(INK,alpha),PEN)
	place()

func impression(at: Vector2,words: String,age: float):
	if age<0.: return
	place(at,-.19,Vector2.ONE*lerpf(1.12,1.,smoothstep(0.,.095,age)))
	var c=Color(RED,.89)
	for radius in [90.,79.]:
		draw_arc(Vector2.ZERO,radius,0.,TAU,96,c,5. if radius>80. else 1.9,true)
	for i in [-1.,1.]:
		draw_line(Vector2(-45,i*37.),Vector2(45,i*37.),c,2.4,true)
	letter(Vector2(0,17),words,52,c,PEN,true)
	# A dry spot in the pad. Never draw a second, perfectly offset seal.
	for i in 49:
		var a=i*2.39
		draw_circle(Vector2(cos(a),sin(a))*89.,1.+sin(i*.77),Color("eac693ae"),true,-1.,true)
	place()

func handset(who: String,answer: float,ring: float,age: float):
	var at=Vector2(1136,626)
	var wake=smoothstep(1.75,2.26,age)
	letter(Vector2(1136,283),who,52,Color(MILK,wake),TYPE,true)
	if answer<0.:
		# Only the resident's side of the conversation is lost. The bits of
		# amber ink go first, then the typing trails. No message bubbles.
		letter(Vector2(990,394),"网通了没？",31,Color(BLUE,wake),TYPE)
		var reply="能了，谢谢您。"
		for i in reply.length():
			var fade=smoothstep(3.28,3.91,age-i*.107)
			letter(Vector2(1083+i*29,479.-11.*fade),reply[i],29,Color(HONEY,wake*(1.-fade)),TYPE)
		if age<4.51: return
	halo(at,Vector2(195,195),Color("315acb4e"))
	if answer<0.:
		for i in 2:
			var p=fposmod(ring*.75+i*.5,1.)
			draw_arc(at,57.+p*85.,0.,TAU,66,Color(BLUE,(1.-p)*.71),2.9,true)
	else:
		letter(Vector2(1136,352),"00:0"+str(floori(answer)),28,BLUE,TYPE,true)
		for i in 29:
			var h=2.+absf(sin(i*44.-answer*9.))*(16.+13.*cos(i*.44))*smoothstep(.6,1.8,answer)
			draw_line(Vector2(1038+i*7,472-h),Vector2(1038+i*7,472+h),BLUE,2.6,true)
	place(at,-.68 if answer<0. else 0.)
	var stroke=BLUE if answer<0. else Color("ff7351")
	draw_arc(Vector2(0,31),42.,3.86,5.57,24,stroke,8.,true)
	for side in [-1.,1.]: draw_circle(Vector2(side*30.,2.),9.,stroke,true,-1.,true)
	place()

# The projection of a real rectangular leaf rotating into the office. Sample
# it from the closed painting; keep the hinge fixed and carry the brass latch
# along the same arc as the lock. Subdivision keeps the grain in perspective.
func door(angle: float,jolt: float):
	var face: Texture2D=art.door
	var tint=Color("88a7eb")
	var right=Vector2.ZERO
	var bottom=Vector2.ZERO
	var uv_right=Vector2.ZERO
	var uv_bottom=Vector2.ZERO
	var strips=14 if angle>.01 else 1
	for i in strips+1:
		var u=float(i)/strips
		var k=1./(1.+.39*u*sin(angle))
		var x=836.+(594.-836.+u*484.*cos(angle))*k+u*jolt
		var a=Vector2(x,470.-429.*k)
		var b=Vector2(x,470.+399.*k)
		var top_uv=Vector2((594.+u*484.)/1672.,41./941.)
		var base_uv=Vector2(top_uv.x,869./941.)
		if i>0:
			draw_polygon(PackedVector2Array([right,a,b,bottom]),PackedColorArray([tint]),
				PackedVector2Array([uv_right,top_uv,base_uv,uv_bottom]),face)
		right=a; bottom=b; uv_right=top_uv; uv_bottom=base_uv
	draw_line(right,bottom,Color("071332"),3.+11.*sin(angle),true)

# Handwritten 离岗. Preserve the pauses at changes of stroke, rather than
# revealing the outlines of a typeface from left to right.
const LEAVE=[
	[[44,3],[48,10]],[[10,19],[86,15]],[[29,24],[58,42]],[[60,22],[28,42]],
	[[19,25],[18,48],[75,45],[77,22]],[[10,58],[11,95]],[[10,57],[85,54],[84,88],[75,94],[66,88]],
	[[49,46],[36,65],[26,77],[63,73]],[[55,63],[68,80]],
	[[146,4],[145,27]],[[117,12],[117,30],[181,26],[181,10]],
	[[112,43],[112,93]],[[112,41],[187,38],[187,86],[181,93],[173,88]],
	[[126,51],[147,63],[173,81]],[[170,47],[151,69],[126,84]]
]

func sign_out(at: Vector2,t: float):
	place(at,-.07,Vector2.ONE*.84)
	for i in LEAVE.size():
		var span=clampf(t*LEAVE.size()-i,0.,1.)
		if span<=0.: break
		var row=LEAVE[i]
		for j in row.size()-1:
			var a=Vector2(row[j][0],row[j][1])
			var b=Vector2(row[j+1][0],row[j+1][1])
			var u=clampf(span*(row.size()-1)-j,0.,1.)
			if u<=0.: break
			var end=a.lerp(b,u)
			var w=4.6+.9*sin(i+j)
			draw_line(a,end,INK,w,true)
			draw_circle(a,w*.48,INK,true,-1.,true)
			draw_circle(end,w*.45,INK,true,-1.,true)
	place()
