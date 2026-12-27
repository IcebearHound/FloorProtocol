extends "res://dev/registry_fascia.gd"
## Pressed-steel warnings at the ends of blind runs. Leave the opal
## windows empty; one set of three live lenses serves every call point.
const BODY=Color("3b4641")
const FRAME=Color("785943")
const FILLET=Color("bc994e")

func conduit(at: Vector3,total: float):
	var height=Vector3.UP*total
	rod(at,at+height,.018,FRAME,ZINC,10)
	for tip in [at,at+height]:
		rod(tip-Vector3.UP*.021,tip+Vector3.UP*.021,.025,Color.WHITE,COPPER,12)
	rod(at+height,at+height-Vector3.BACK*.065,.019,FRAME,ZINC,10)

func relay() -> ArrayMesh:
	conduit(Vector3(.305,.254,.043),.337)
	casting(Vector3(0,0,.056),Vector3(1.075,.52,.12),.037,ZINC,BODY)
	casting(Vector3(0,0,.119),Vector3(1.05,.485,.033),.028,ZINC,FRAME)
	casting(Vector3(0,0,.139),Vector3(1.032,.456,.018),.028,ZINC,BODY)
	for i in 3:
		var x=(i-1)*.326
		var at=Vector3(x,.064,.149)
		var seat=[Vector2(.129,0),Vector2(.131,.012),Vector2(.114,.034),Vector2(.106,.034),Vector2(.096,.016),Vector2(0,.016)]
		turn(at,seat,Color.WHITE,COPPER,28,FACE)
		metal_text(Vector3(x,-.133,.15),["关灯","预铃","止步"][i],.205,.085,.006,MILK,Sans)
	for side in [-1.,1.]:
		box(Vector3(.163*side,0,.152),Vector3(.006,.389,.004),FILLET,COPPER)
		for end in [-1.,1.]: stud(Vector3(.476*side,.192*end,.148),.82)
	return bake()

func directory() -> ArrayMesh:
	for d in [-1.,1.]:
		var center=Vector3(d*1.485,0,0)
		var delta=Vector3.RIGHT*d
		rod(center+Vector3.RIGHT*.92+Vector3.BACK*.032,center-Vector3.RIGHT*.92+Vector3.BACK*.032,.027,Color.WHITE,COPPER,12)
		casting(center+Vector3.BACK*.04,Vector3(1.688,.498,.086),.048,ZINC,FILLET)
		casting(center+Vector3.BACK*.083,Vector3(1.661,.473,.017),.04,JADE,SIGN)
		for end in [-1.,1.]:
			box(center+Vector3(0,end*.197,.095),Vector3(1.585,.01,.005),FILLET,COPPER)
			for edge in [-1.,1.]: stud(center+Vector3(edge*.799,end*.149,.095),.98)
		metal_text(center-delta*.158+Vector3.BACK*.096,"密集档案库" if d<0 else "循环泵房",1.094 if d<0 else .995,.196,.009,MILK,Sans)
		var apex=center+delta*.707+Vector3.BACK*.097
		box(apex-delta*.126,Vector3(.219,.03,.006),TEA,LETTERS)
		for side in [-1.,1.]:
			box(apex-delta*.061+Vector3.UP*side*.055,Vector3(.169,.036,.007),TEA,LETTERS,Basis(Vector3.BACK,-d*side*.79))
	return bake()
