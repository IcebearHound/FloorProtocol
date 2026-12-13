extends "res://scripts/campaign/night_tailor.gd"
## The face is the sense that survived the transfer. +Z is the corridor.
func hood(cloth: Color):
	# Pleats are deep at the neck. The front is a rolled hollow opening.
	cut([[-.14,.118,.107],[-.10,.162,.142],[-.06,.147,.139],[-.047,.154,.148],[-.026,.12,.122],[.046,.104,.088]],cloth,.045,32)
	pose=Transform3D(FRONT,Vector3(0,.117,.003))
	cut([[-.164,.052,.064],[-.135,.119,.148],[-.052,.153,.186],[.044,.158,.191],[.115,.149,.179],[.149,.143,.169],[.173,.137,.166],[.187,.125,.16],[.182,.106,.139,0,0,.72],[.143,.102,.132,0,0,.39],[.082,.067,.09,0,0,.15],[.078,.002,.002]],cloth,.025,36)
	pose=Transform3D.IDENTITY
	for signum in [-1,1]:
		var cord=Vector3(.087*signum,-.028,.144)
		tube([cord,cord+Vector3(.012*signum,-.071,.014),cord+Vector3(.009*signum,-.135,.037)],.003,TAR)

func optic():
	# The shutter itself moves in the socket. Oxidised double rim, aperture,
	# split highlights and a warm filament that can be seen without a torch.
	pose=Transform3D(FRONT,Vector3.ZERO)
	turn(Vector3.ZERO,[Vector2(.084,-.062),Vector2(.094,-.008),Vector2(.086,.016),Vector2(.076,.021),Vector2(.073,.006),Vector2(0,.006)],TAR,METAL,36)
	turn(Vector3.ZERO,[Vector2(.093,-.009),Vector2(.092,.003),Vector2(.089,.008)],IRON,METAL,36)
	turn(Vector3.ZERO,[Vector2(.071,.009),Vector2(.069,.014),Vector2(.064,.014)],Color("cd9768"),WAX,32)
	turn(Vector3.ZERO,[Vector2(.059,.011),Vector2(.043,.026),Vector2(.027,.031),Vector2(.0001,.036)],Color("172024"),GLAZE,32)
	turn(Vector3.ZERO,[Vector2(.027,.033),Vector2(.022,.034),Vector2(.017,.034)],TICKET,GLINT,32)
	turn(Vector3(-.028,.028,-.029),[Vector2(.007,0),Vector2(.005,.002),Vector2(0,.003)],TICKET,GLINT,12)
	for i in 8:
		var angle=TAU*i/8.
		box(Vector3(.081*cos(angle),.022,.081*sin(angle)),Vector3(.003,.002,.008 if i%2==0 else .004),TICKET,WAX,Basis(Vector3.UP,PI*.5-angle))
	return bake()

func receiver(side: int):
	# One heavy black Bakelite bell rather than matching animal ears.
	pose=Transform3D(Basis(Vector3.BACK,-side*1.29)*Basis(Vector3.RIGHT,.46),Vector3(.099*side,.104,.036))
	turn(Vector3.ZERO,[Vector2(.042,-.013),Vector2(.059,.012),Vector2(.046,.056),Vector2(.038,.064),Vector2(.056,.106),Vector2(.107,.152),Vector2(.121,.168),Vector2(.119,.183),Vector2(.105,.187),Vector2(.095,.168),Vector2(.039,.113),Vector2(.023,.102),Vector2(0,.102)],Color("292729"),GLAZE,32)
	turn(Vector3.ZERO,[Vector2(.121,.17),Vector2(.123,.176),Vector2(.12,.18)],IRON,METAL,36)
	turn(Vector3.ZERO,[Vector2(.048,.028),Vector2(.056,.038),Vector2(.046,.054)],Color("967248"),METAL,24)
	pose=Transform3D.IDENTITY
	tube([Vector3(.162*side,.076,.055),Vector3(.185*side,-.113,.14),Vector3(.16*side,-.243,.185),Vector3(.11*side,-.25,.205),Vector3(.067*side,-.151,.153)],.006,TAR)

func blind(kind: String):
	# A blank textile cast, with a recessed vertical seam where a face was.
	cut([[-.074,.044,.042,.076],[-.03,.082,.081,.068],[.061,.114,.112,.052],[.147,.121,.133,.042],[.22,.114,.114,.034],[.272,.072,.079,.012],[.28,.025,.04]],Color("aba18b") if kind=="brute" else Color("484644"),.022,28)
	var seam=[Vector3(.004,-.032,.154),Vector3(.014,.064,.172),Vector3(.001,.141,.181),Vector3(.01,.213,.157)]
	tube(seam,.005,TAR)
	for i in 8:
		var a=seam[0].lerp(seam[1],i*.25) if i<=4 else seam[1].lerp(seam[2],(i-4)*.25)
		rod(a+Vector3(-.012,.007,0),a+Vector3(.012,0,0),.0019,IRON)
	if kind=="brute":
		band(.154,.132,.14,.071,STAIN,.048,-.14)
		band(.119,.131,.141,.008,Color("daaf80"),.048,-.14)
		band(.053,.117,.128,.043,Color("9c8a6d"),.048,.18)
		receipt(Vector3(-.055,.196,.206),Basis(Vector3.BACK,.24)*Basis(Vector3.RIGHT,-.084),.176,.06)
	elif kind=="listener":
		receiver(-1)
		for i in 3: band(.09+i*.022,.123,.141,.014,Color("b3a485"),.042,.06)
	else:
		# Registry clerk: the carbon copies have grown over the face.
		for i in range(-3,4):
			var a=float(i)*.289
			var turn_out=Basis(Vector3.UP,a)
			receipt(Vector3(0,.192,.036)+turn_out.z*.184,turn_out*Basis(Vector3.RIGHT,-.12-.06*cos(i))*Basis(Vector3.BACK,.047*i),.26+.045*cos(3.4*i),.054)
		band(.198,.146,.174,.044,Color("63574b"),.03,-.018)

func make(kind: String,dye: Color):
	hood(dye)
	if kind!="watcher": blind(kind)
	return bake()
