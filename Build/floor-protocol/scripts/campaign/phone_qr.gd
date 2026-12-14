extends RefCounted
## ISO QR byte mode, version 3-L (one RS block), mask 0. Includes quiet zone.
const SIZE=29
static var textures={}
static func texture(payload: String) -> Texture2D:
	if textures.has(payload): return textures[payload]
	var bytes=payload.to_utf8_buffer()
	if bytes.size()>53: return null
	var bits=[]; append_bits(bits,4,4); append_bits(bits,bytes.size(),8)
	for byte in bytes: append_bits(bits,byte,8)
	append_bits(bits,0,mini(4,440-bits.size()))
	while bits.size()%8: bits.append(0)
	var data=[]
	for i in range(0,bits.size(),8):
		var value=0
		for j in 8: value=(value<<1)|int(bits[i+j])
		data.append(value)
	var pad=0
	while data.size()<55: data.append(0xec if pad%2==0 else 0x11); pad+=1
	var generator=[1]
	for i in 15:
		var next=[]; next.resize(generator.size()+1); next.fill(0)
		for j in generator.size(): next[j]^=generator[j]; next[j+1]^=multiply(generator[j],power(i))
		generator=next
	var remainder=[]; remainder.resize(15); remainder.fill(0)
	for byte in data:
		var factor=byte^remainder[0]; remainder.pop_front(); remainder.append(0)
		for j in 15: remainder[j]^=multiply(generator[j+1],factor)
	data.append_array(remainder); bits=[]
	for byte in data: append_bits(bits,byte,8)
	var cells=[]; var reserved=[]
	for y in SIZE:
		var row=[]; row.resize(SIZE); row.fill(false); cells.append(row)
		var flags=[]; flags.resize(SIZE); flags.fill(false); reserved.append(flags)
	for center in [Vector2i(3,3),Vector2i(SIZE-4,3),Vector2i(3,SIZE-4)]:
		for dy in range(-4,5):
			for dx in range(-4,5):
				var x=center.x+dx; var y=center.y+dy; var d=maxi(absi(dx),absi(dy))
				if x>=0 and x<SIZE and y>=0 and y<SIZE: put(cells,reserved,x,y,d!=2 and d!=4)
	for i in range(8,SIZE-8): put(cells,reserved,6,i,i%2==0); put(cells,reserved,i,6,i%2==0)
	for dy in range(-2,3):
		for dx in range(-2,3): put(cells,reserved,22+dx,22+dy,maxi(absi(dx),absi(dy))!=1)
	format_bits(cells,reserved)
	var index=0; var right=SIZE-1
	while right>=1:
		if right==6: right=5
		for vertical in SIZE:
			var y=SIZE-1-vertical if ((right+1)&2)==0 else vertical
			for offset in 2:
				var x=right-offset
				if reserved[y][x]: continue
				var value=bool(bits[index]) if index<bits.size() else false
				cells[y][x]=value!=((x+y)%2==0); index+=1
		right-=2
	format_bits(cells,reserved)
	var img=Image.create_empty(296,296,false,Image.FORMAT_RGB8); img.fill(Color.WHITE)
	for y in SIZE:
		for x in SIZE:
			if cells[y][x]: img.fill_rect(Rect2i((x+4)*8,(y+4)*8,8,8),Color.BLACK)
	var result=ImageTexture.create_from_image(img)
	if textures.size()>32: textures.clear()
	textures[payload]=result; return result
static func append_bits(bits: Array,value: int,count: int):
	for i in range(count-1,-1,-1): bits.append((value>>i)&1)
static func multiply(x: int,y: int) -> int:
	var result=0
	for i in 8:
		if y&1: result^=x
		y>>=1; x<<=1
		if x&256: x^=0x11d
	return result
static func power(n: int) -> int:
	var x=1
	for i in n: x=multiply(x,2)
	return x
static func put(cells: Array,reserved: Array,x: int,y: int,value: bool): cells[y][x]=value; reserved[y][x]=true
static func format_bits(cells: Array,reserved: Array):
	var value=0x77c4 # error correction L, mask 0, BCH xor mask
	for i in 6: put(cells,reserved,8,i,((value>>i)&1)!=0)
	put(cells,reserved,8,7,((value>>6)&1)!=0); put(cells,reserved,8,8,((value>>7)&1)!=0); put(cells,reserved,7,8,((value>>8)&1)!=0)
	for i in range(9,15): put(cells,reserved,14-i,8,((value>>i)&1)!=0)
	for i in 8: put(cells,reserved,SIZE-1-i,8,((value>>i)&1)!=0)
	for i in range(8,15): put(cells,reserved,8,SIZE-15+i,((value>>i)&1)!=0)
	put(cells,reserved,8,SIZE-8,true)
