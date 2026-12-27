extends "res://dev/cast/stitch.gd"
## Lin points out the time on a patient's card. The ward fob is pinned with
## its winding crown towards her so she can read it without turning it over.
var nickel=metal("bbc9c7")
var piping=cloth("50858a")
var bottle=rubber("276367")
var enamel=glaze("f4f0db")
var ink=glaze("223038")
var coral=glaze("b54f42")

func fob():
	tack(on(-40,1354,9),Basis(UP,-.086)*Basis(FRONT,-.025))
	tile(Vector3(0,31,-4),Vector3(42,20,8),bottle,6.)
	tile(Vector3(0,31,1),Vector3(37,16,4),nickel,5.)
	tile(Vector3(0,31,4),Vector3(30,11,2),piping,4.)
	for i in 3:
		tile(Vector3(i*9-9,31,5),Vector3(6,3,1),enamel,1.)
	tile(Vector3(0,7,0),Vector3(14,44,6),bottle,3.)
	for i in 3:
		tile(Vector3(0,17-i*8,3),Vector3(16,4,3),nickel,1.)
	var p=Vector3(0,-30,0)
	disc(p,24.,13.,bottle,32)
	disc(p+FRONT*7.,21.,3.,nickel,32)
	disc(p+FRONT*9.,19.,2.,enamel,32)
	for i in 12:
		var t=TAU*i/12.
		tile(p+UP.rotated(FRONT,t)*15.8+FRONT*10.4,Vector3(1.6 if i%3==0 else 1.,4.,.8),ink,.24,t)
	for row in [[.86,9.,ink,1.25],[-1.53,14.,ink,1.05],[2.77,16.,coral,.59]]:
		var pos=p+FRONT*11.5
		tube([pos,pos+SIDE.rotated(FRONT,row[0])*row[1]],row[3],row[2],6)
	disc(p+FRONT*12,2.5,1.8,coral,10)
	unpin()

func pens():
	var rows=[]
	for i in 9:
		var y=1244.+i*10.
		var row=[]
		for j in 8:
			var x=30.+10.*j
			row.append(on(x,y,5.4+sin(j*PI/7.)*5.8))
		rows.append(row)
	panel(rows,cloth("d8e6df"))
	var top=[]
	for p in rows[-1]: top.append(p+FRONT*3.)
	tube(top,3.,piping,6)
	for s in [0,7]:
		var edge=[]
		for line in rows: edge.append(line[s])
		tube(edge,1.3,cloth("8eacb0"),5)
	tube(rows[0],1.7,cloth("8eacb0"),5)
	for i in 3:
		tack(on(47+14*i,1324,5),Basis(UP,i*.052))
		var high=[48.,36.,54.][i]
		var color=[coral,ink,bottle][i]
		tube([Vector3.ZERO,Vector3(0,high,2)],4.9,glaze("e5e1d5"),10)
		tube([Vector3(0,high*.64,2),Vector3(0,high,2)],5.9,color,10)
		tube([Vector3(0,high-5,6),Vector3(0,high-10,14),Vector3(0,-13,14)],1.8,nickel,6)
		unpin()

func cut():
	fob()
	pens()
