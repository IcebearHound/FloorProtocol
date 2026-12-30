extends RefCounted
## One connected skin follows the cut of check_flight, not the smooth
## collision ramp. See Tools/game/last_service/stairwell.py:flight.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const W=preload("res://scripts/campaign/safe07_walk.gd")
const GOING=L.RUN/L.TREADS
const RISE=L.HALF/L.TREADS
const LIP=.018
const MARGIN=.074
const HALF_WIDTH=.83
const COLUMNS=19
var points=PackedVector3Array()
var normals=PackedVector3Array()
var uv=PackedVector2Array()
var across=PackedVector2Array()
var crests=PackedColorArray()
var indices=PackedInt32Array()
var previous=Vector3.ZERO
var length_m=.0
var end_index=0

# UV.y increases DOWNHILL, measured along the folded skin. The shader
# samples ahead of the current point to carry the water back uphill.
func row(center: Vector3,out: Vector3,side: Vector3,crest:=.0):
	var first=points.size()
	var sample=center+out*.018
	if first: length_m+=previous.distance_to(sample)
	previous=sample
	for j in COLUMNS:
		var offset=HALF_WIDTH*(2.*j/(COLUMNS-1)-1.)
		points.append(center+side*offset)
		normals.append(out)
		uv.append(Vector2(offset,length_m))
		across.append(Vector2(side.x,side.z))
		crests.append(Color(crest,.0,.0,1.))
		if first and j>0:
			var a=first+j-COLUMNS-1
			var b=a+COLUMNS
			indices.append(a); indices.append(b); indices.append(a+1)
			indices.append(a+1); indices.append(b); indices.append(b+1)

func flight(top: Vector3,down: Vector3):
	var side=down.cross(Vector3.UP)
	# The factory model puts half a riser at both thresholds. On every
	# full tread the nose projects 18 mm beyond the concrete riser.
	for i in L.TREADS+1:
		var start=top+down*(i*GOING+(.0 if i==0 else LIP))
		var edge=start-Vector3.UP*(maxf(.0,i-.5)*RISE)
		var base=start-Vector3.UP*(minf(i+.5,L.TREADS)*RISE)
		if i>0:
			for k in 3:
				row(edge-down*(.18-.062*k),Vector3.UP,side,.08+.12*k)
		# Separate rim normals open into a rounded sheet in the vertex
		# shader. The concave foot rejoins the next horizontal surface.
		for k in 4:
			var a=PI*k/6.
			row(edge,Vector3.UP*cos(a)+down*sin(a),side,.92)
		if i>0 and i<L.TREADS: row(edge-Vector3.UP*.086,down,side,.12)
		row(base+Vector3.UP*.037,down,side,.32)
		row(base+(Vector3.UP+down)*.014,(Vector3.UP+down).normalized(),side,.65)
		row(base+down*.042,Vector3.UP,side,.34)

func bend(center: Vector3,down: Vector3,radius: float):
	# A flattened U leaves the full divider and the end wall dry. At the
	# far tangent the lateral axis is reversed, just like the next run.
	var side=down.cross(Vector3.UP)
	for j in range(1,33):
		var angle=j*PI/32.
		var point=center+down*(.84*sin(angle))+side*(radius*cos(angle))
		row(point,Vector3.UP,down*sin(angle)+side*cos(angle))

func build(id: int):
	var east=Vector3.RIGHT
	if id==W.MAIN:
		var r=L.RETURNS[0]
		var radius=r.span*.5
		var top=L.corner(r,.0,.0,radius)
		row(top-east*MARGIN,Vector3.UP,Vector3.BACK)
		flight(top,east)
		var turn=L.corner(r,L.RUN+MARGIN,-L.HALF,.0)
		row(turn+Vector3.BACK*radius,Vector3.UP,Vector3.BACK)
		bend(turn,east,radius)
		flight(L.corner(r,L.RUN,-L.HALF,-radius),-east)
		var lower=L.corner(r,-MARGIN,-L.RISE,.0)
		row(lower+Vector3.FORWARD*radius,Vector3.UP,Vector3.FORWARD)
		end_index=indices.size()
		bend(lower,-east,radius)
	else:
		var r=L.STRAIGHTS[0]
		var top=L.corner(r,r.first,.0,.0)
		row(top-east*MARGIN,Vector3.UP,Vector3.BACK)
		flight(top,east)
		var foot=top+Vector3(L.RUN,-L.HALF,.0)
		for j in 17:
			row(foot+east*lerpf(MARGIN,r.mid-MARGIN,j/16.),Vector3.UP,Vector3.BACK)
			if j==5: end_index=indices.size()

# The surveyed exit has no further turn. Reuse the exact same vertices
# up to its threshold and omit the rest of the landing there.
func mesh(last: bool) -> ArrayMesh:
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_TEX_UV2]=across
	data[Mesh.ARRAY_COLOR]=crests
	data[Mesh.ARRAY_INDEX]=indices.slice(0,end_index) if last else indices
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result
