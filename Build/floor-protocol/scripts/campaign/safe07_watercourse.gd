extends RefCounted
## VERTEX is the wetted bed of check_flight (stairwell.py:flight).
## UV2 unfolds that bed to the free surface of a deep, continuous stream.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const W=preload("res://scripts/campaign/safe07_walk.gd")
const GOING=L.RUN/L.TREADS
const RISE=L.HALF/L.TREADS
const LIP=.018
const MARGIN=.074
const HALF_WIDTH=1.072
const COLUMNS=29
var points=PackedVector3Array()
var normals=PackedVector3Array()
var uv=PackedVector2Array()
var unfold=PackedVector2Array()
var section=PackedColorArray()
var indices=PackedInt32Array()
var previous=Vector3.ZERO
var length_m=.0
var foot_m=.0
var end_index=0

# UV.y measures the longer, folded route downhill. The last samples on
# each bank stay on the concrete, closing the sides under the guardrails.
func row(center: Vector3,out: Vector3,side: Vector3,crest:=.0,width:=HALF_WIDTH):
	var first=points.size()
	var sample=center+out*.018
	if first: length_m+=previous.distance_to(sample)
	previous=sample
	for j in COLUMNS:
		var u=2.*j/(COLUMNS-1)-1.
		var offset=width*u*(1.15-.15*u*u)
		var lift=1.-smoothstep(.875,1.,absf(u))
		points.append(center+side*offset)
		normals.append(out)
		uv.append(Vector2(offset,length_m))
		unfold.append(Vector2.ZERO)
		section.append(Color(crest,.5+.5*side.x,.5+.5*side.z,lift))
		if first and j>0:
			var a=first+j-COLUMNS-1
			var b=a+COLUMNS
			indices.append(a); indices.append(b); indices.append(a+1)
			indices.append(a+1); indices.append(b); indices.append(b+1)

func flight(top: Vector3,down: Vector3):
	var first=points.size()
	var start_m=length_m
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
		# Rim normals only round the shallow leading edge and last runoff.
		for k in 4:
			var a=PI*k/6.
			row(edge,Vector3.UP*cos(a)+down*sin(a),side,.92)
		if i>0 and i<L.TREADS: row(edge-Vector3.UP*.086,down,side,.12)
		row(base+Vector3.UP*.037,down,side,.32)
		row(base+(Vector3.UP+down)*.014,(Vector3.UP+down).normalized(),side,.65)
		row(base+down*.042,Vector3.UP,side,.34)

	# Spread even the coincident lip vertices over the run in arc-length
	# order. This lets a crest span several steps without inflating the
	# risers into each other. Both flights run along X; the aprons stay flat.
	var entry=top-down*MARGIN
	var exit_point=top+down*(L.RUN+MARGIN)-Vector3.UP*L.HALF
	foot_m=length_m+previous.distance_to(exit_point+Vector3.UP*.018)
	for i in range(first,points.size(),COLUMNS):
		var t=(uv[i].y-start_m)/(foot_m-start_m)
		var delta=entry.lerp(exit_point,t)-points[i]
		for j in COLUMNS: unfold[i+j]=Vector2(delta.x,delta.y)

func bend(center: Vector3,down: Vector3,radius: float):
	# A flattened U leaves the full divider and the end wall dry. At the
	# far tangent the lateral axis is reversed, just like the next run.
	var side=down.cross(Vector3.UP)
	for j in range(1,49):
		var angle=j*PI/48.
		var point=center+down*(.84*sin(angle))+side*(radius*cos(angle))
		# Concentric ellipses: let the entire width through at both ends
		# without inverting the inner bank where the turn is tightest.
		var bank=down*(.735*sin(angle))+side*(HALF_WIDTH*cos(angle))
		row(point,Vector3.UP,bank.normalized(),.0,bank.length())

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

# Only the two public thresholds run out onto dry stone. Never taper at
# an internal landing or at the joint with another repeating span.
func mesh(last: bool,first:=false) -> ArrayMesh:
	var triangles=indices.slice(0,end_index) if last else indices
	var profile=section
	if first or last:
		profile=section.duplicate()
		var limit=uv[triangles[-1]].y
		for i in profile.size():
			var scale=smoothstep(.0,.73,uv[i].y) if first else 1.
			if last: scale*=smoothstep(.0,.73,limit-uv[i].y)
			var c=profile[i]
			c.a*=scale
			profile[i]=c
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_TEX_UV2]=unfold
	data[Mesh.ARRAY_COLOR]=profile
	data[Mesh.ARRAY_INDEX]=triangles
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result
