extends SceneTree
## Fired clay facing for the passage behind A04. Seamless 10 × 36 courses;
## dimensions in mm. Generates the relief *and* the chipped outline from
## the same height field. Run headless in the QA staging project.
const N=2048
const WIDTH=250.
const ROW=71.
const COLS=10
const ROWS=36
const SCALE=COLS*WIDTH/N
const COLORS=[Color("a5593b"),Color("925240"),Color("af7354"),Color("9a5b42"),Color("9b684e"),Color("875041"),Color("826354"),Color("846253"),Color("c0815b"),Color("68504a"),Color("927567")]
var random=RandomNumberGenerator.new()
var output=""

func save(name: String,picture: Image) -> bool:
	picture.generate_mipmaps()
	if picture.compress(Image.COMPRESS_S3TC)!=OK: return false
	var texture=ImageTexture.create_from_image(picture)
	print("KILN ",name," ",picture.get_size()," ",picture.get_format())
	return ResourceSaver.save(texture,output.path_join(name+".res"),ResourceSaver.FLAG_COMPRESS)==OK

func grit(inverse_size: float,seed_value: int,levels: int) -> PackedByteArray:
	var noise=FastNoiseLite.new()
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency=inverse_size
	noise.fractal_octaves=levels
	noise.fractal_gain=.59
	noise.seed=seed_value
	return noise.get_seamless_image(N,N,false,false,.12,false).get_data()

func lay() -> bool:
	var joints=PackedFloat32Array()
	var colors=PackedColorArray()
	var crown=PackedFloat32Array()
	var incline=PackedFloat32Array()
	random.seed=743008
	for j in ROWS:
		var offset=random.randf_range(-9.,9.)
		for i in COLS:
			joints.append(random.randf_range(-5.,5.)+offset)
			colors.append(COLORS[random.randi_range(0,COLORS.size()-1)]*random.randf_range(.91,1.11))
			crown.append(random.randf_range(-1.5,1.83))
			incline.append(random.randf_range(-1.9,1.9))
	# Rich, uneven iron oxide; fine crushed coal; air pockets on the
	# arrises. Wrap each octave separately before the courses are laid.
	var silt=grit(.013,1247,5)
	var sand=grit(.107,4638,4)
	var pits=grit(.27,6193,2)
	var kiln=grit(.0044,7932,6)
	var height=PackedFloat32Array(); height.resize(N*N)
	var skin=Image.create_empty(N,N,false,Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var index=y*N+x
			var soot=(kiln[index]-127.)/128.
			var grain=(sand[index]-127.)/128.
			var lumps=(silt[index]-127.)/128.
			var ash=(pits[index]-127.)/128.
			var gy=float(y)*ROWS/N+(soot*3.+lumps*2.2+grain*.9)/ROW
			var row=posmod(floori(gy),ROWS)
			var gx=float(x)*COLS/N+.5*(row%2)+(grain+2.7*lumps)/WIDTH
			var ix=floori(gx)
			var id=row*COLS+posmod(ix,COLS)
			var left=(gx-ix)*WIDTH
			var head=(gy-floorf(gy))*ROW
			var u=minf(left-joints[id],WIDTH-left+joints[row*COLS+posmod(ix+1,COLS)])
			var v=minf(head,ROW-head)+incline[id]*(left/WIDTH-.5)
			var damage=maxf(.0,-grain*1.7-ash*.45-lumps-.21)
			var bite=(minf(u,v)-3.9)-maxf(0.,8.2-u-v*.44)*.48-damage*4.1+ash*.77
			var mask=smoothstep(-1.23,1.27,bite)
			var joint=smoothstep(-.5,6.5,bite)
			var bed=.78*grain+.31*ash+.7*lumps
			var scar=smoothstep(.38,.86,ash-grain*.33)
			height[index]=bed+joint*(5.4+crown[id]+.88*soot+.65*lumps-1.24*scar)+mask*.53
			var fired: Color=colors[id]*(1.+.145*soot+.22*lumps+.21*grain+.126*ash-.11*scar)
			var lime=smoothstep(.29,.76,soot*.71+lumps*.7+.54*grain+.27*ash)
			var glaze=Color(.759,.682,.553)
			fired=fired.lerp(glaze,.59*lime)
			var mortar=Color(.60,.545,.465)*(.895+.19*soot+.177*lumps+.16*grain+.192*ash)
			var occlusion=1.-.18*(1.-smoothstep(-.2,5.,absf(bite)))-.08*(1.-joint)
			skin.set_pixel(x,y,mortar.lerp(fired,mask)*occlusion)
	if not save("clay",skin): return false
	var mortar=Image.create_empty(N,N,false,Image.FORMAT_RGB8)
	for y in N:
		var above=(y+N-1)%N*N
		var below=(y+1)%N*N
		for x in N:
			var y0=y*N
			var slope=Vector3(height[y0+(x+N-1)%N]-height[y0+(x+1)%N],height[above+x]-height[below+x],SCALE*2.62).normalized()
			mortar.set_pixel(x,y,Color(.5+.5*slope.x,.5+.5*slope.y,clampf(.59+height[y0+x]*.062,.21,1.)))
	return save("mortar",mortar)

func _initialize():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty():
		quit(1); return
	quit(0 if lay() else 1)
