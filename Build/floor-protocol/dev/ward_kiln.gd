extends "res://dev/kiln.gd"
## Night ward, stoneware catalogue 07. Wrapped octagons with bottle-green
## square cabochons. The original floor's plan survives beneath the wear.
const CELLS=14
const TILE=212.
const MM=TILE*CELLS/N
const SIZES=[Color("bbb4a3"),Color("c2b9a4"),Color("b2b1a8"),Color("b4ada0"),Color("c0baad")]
const INSERTS=[Color("2b4443"),Color("3a5753"),Color("3c4a45"),Color("465757")]

func lay() -> bool:
	var tones=PackedColorArray()
	var slope_x=PackedFloat32Array()
	var slope_y=PackedFloat32Array()
	var curve=PackedFloat32Array()
	random.seed=559127
	for i in CELLS*CELLS*2:
		var card=INSERTS if (i%2)==1 else SIZES
		tones.append(card[random.randi()%card.size()]*random.randf_range(.88,1.075))
		slope_x.append(random.randf_range(-.59,.63))
		slope_y.append(random.randf_range(-.55,.61))
		curve.append(random.randf_range(.35,1.23))
	var oil=grit(.00296,8071,6)
	var chalk=grit(.015,8124,4)
	var meal=grit(.109,2127,3)
	var sand=grit(.28,1824,2)
	var fibre=grit(.052,2292,3)
	var height=PackedFloat32Array(); height.resize(N*N)
	var scale=PackedFloat32Array(); scale.resize(N*N)
	var ware=Image.create_empty(N,N,false,Image.FORMAT_RGB8)
	var damp=Image.create_empty(N,N,false,Image.FORMAT_RGB8)
	for y in N:
		var v=float(y)*CELLS/N
		for x in N:
			var index=y*N+x
			var u=float(x)*CELLS/N
			var stain=(oil[index]-127.)/128.
			var glaze=(chalk[index]-127.)/128.
			var grit0=(meal[index]-127.)/128.
			var grain=(sand[index]-127.)/128.
			# Stains in plaster have cascades along a shared column, not
			# a dark stripe repeated at every grout seam.
			var ix=posmod(x+roundi(1.5*glaze+.42*grit0+stain*4.),N)
			var rill=fibre[((N+y)>>4)*N+ix]*(1.-float(y)/N)+fibre[(y>>4)*N+ix]*float(y)/N
			var track=clampf((rill-113.)*.0125,0.,1.)
			damp.set_pixel(x,y,Color(.50+.41*stain+.16*glaze,.50+.33*grit0+.22*grain+.25*glaze,track))
			var ix0=floori(u)
			var iy0=floori(v)
			var s=u-ix0-.5
			var t=v-iy0-.5
			var cut=(.701-absf(s)-absf(t))*.707107
			var inset=cut<0.
			var perimeter=minf(.5-maxf(absf(s),absf(t)),cut) if not inset else -cut
			if inset:
				ix0=posmod(roundi(u),CELLS)
				iy0=posmod(roundi(v),CELLS)
				s=u-roundf(u); t=v-roundf(v)
			var id=(iy0*CELLS+ix0)*2+int(inset)
			var edge=perimeter*TILE
			var erosion=smoothstep(.17,.86,grit0*.73+glaze+.38*grain+.16*stain)
			var cut_edge=edge-2.08+grain*.61-.44*glaze-erosion*6.42
			var bed=smoothstep(-.76,1.06,cut_edge)
			var lip=smoothstep(-.58,4.05,cut_edge)
			var glass=smoothstep(1.26,5.88,cut_edge)
			var chips=smoothstep(.27,.72,grit0*.87+grain*.49-.23*stain)
			var salts=smoothstep(.163,.86,grain*.4+glaze*.33+.21*stain-(rill-127.)*.008)
			var ridge=2.61+s*slope_x[id]+t*slope_y[id]+curve[id]*(.47-s*s-t*t)
			height[index]=lip*ridge+.66*bed+.16*glaze+lerpf(.59,.087,glass)*(grain+grit0)-.57*chips
			scale[index]=lerpf(.866,.346,glass)+.117*glaze+.073*grain+.16*salts+.11*stain+.15*chips
			var clay=tones[id]*(1.+.136*stain+.121*glaze+.109*grain-.12*grit0)
			var oxide=clampf(.63*chips+.19*salts+.11*erosion,.0,.93)
			clay=clay.lerp(Color(.21,.185,.151),oxide).lerp(Color(.86,.783,.688),maxf(.0,grain-.23)*.72)
			var pointing=Color(.357,.338,.284)*(.86+.31*grain+.23*grit0+.13*glaze)
			ware.set_pixel(x,y,pointing.lerp(clay,bed)*(.71+.29*lip))
	if not save("cabochon",ware) or not save("wick",damp): return false
	var bevel=Image.create_empty(N,N,false,Image.FORMAT_RGB8)
	for y in N:
		var before=posmod(y-1,N)*N
		var after=posmod(y+1,N)*N
		var j=y*N
		for x in N:
			var slope=Vector3(height[j+posmod(x-1,N)]-height[j+posmod(x+1,N)],height[before+x]-height[after+x],MM*2.41).normalized()
			bevel.set_pixel(x,y,Color(.5+.5*slope.x,.5+.5*slope.y,clampf(scale[j+x],.177,.947)))
	return save("grout",bevel)
