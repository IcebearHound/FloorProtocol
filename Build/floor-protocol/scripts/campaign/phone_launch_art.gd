extends RefCounted
## A 48-unit optical grid. Launcher art is rasterised once, independently
## of the thin, single-colour symbols used inside native controls.
const MARKS={
	"juxin": ["38dfa8","048565",
		'<path d="M25 19H36Q41 19 41 24V31Q41 36 36 36V41L29 36H25Q20 36 20 31V24Q20 19 25 19" fill="#9bffe1"/>'+
		'<path d="M14 9H29Q36 9 36 16V24Q36 31 29 31H21L12 37V30Q7 29 7 24V16Q7 9 14 9" fill="white"/>'+
		'<path d="M26 15V21Q26 25 21 25H20Q16 25 16 21M21 15H29" stroke="#139f7a" stroke-width="3" fill="none"/>'],
	"camera": ["e9eef2","72859d",
		'<path d="M11 14H16L19 10H29L32 14H37Q41 14 41 18V33Q41 37 37 37H11Q7 37 7 33V18Q7 14 11 14" fill="#212734"/>'+
		'<circle cx="24" cy="25" r="10" fill="#080d1c" stroke="#7684a0" stroke-width="2"/><circle cx="24" cy="25" r="6" fill="#314877"/><circle cx="21" cy="22" r="2.8" fill="#97dfea"/><circle cx="36" cy="18" r="1.7" fill="#ffbf62"/>'],
	"video":["f97686","9d2878",
		'<rect x="7" y="10" width="34" height="28" rx="6" fill="#fff6ef"/><path fill="#c9386a" d="M21 17L32 24L21 31Z"/>'+
		'<path d="M12 15V17M12 23V25M12 31V33M36 15V17M36 23V25M36 31V33" stroke="#d13e77" stroke-width="2.6"/>'],
	"news":["ff8668","cb3444",
		'<rect x="12" y="14" width="28" height="24" rx="3" fill="#faad95"/><rect x="8" y="9" width="27" height="29" rx="3" fill="#fff9ee"/>'+
		'<path d="M13 15H29M13 31H29M24 21H29M24 26H29" stroke="#bd3541" stroke-width="2.4"/><path d="M12 20H20V27H12Z" fill="#ec634c"/>'],
	"map":["a8efe5","509fe7",
		'<path fill="#f6f4db" d="M6 13L17 9L30 13L42 9V35L30 39L17 35L6 39Z"/><path fill="#8ed7a1" d="M6 13L17 9V22L6 28ZM30 31L42 24V35L30 39Z"/>'+
		'<path fill="#fbb853" d="M6 31L17 25L30 29L42 22V18L30 25L17 21L6 27Z"/><path fill="#ed494c" d="M16 15A9 9 0 1 1 34 15Q34 21 25 30Q16 21 16 15"/><circle fill="white" cx="25" cy="15" r="3.8"/>'],
	"tasks":["ffcb63","ea742e",
		'<rect x="10" y="9" width="28" height="32" rx="5" fill="#fff9e8"/><rect x="17" y="6" width="14" height="8" rx="3" fill="#ad5425"/>'+
		'<path d="M16 26L22 31L32 20" stroke="#e47725" stroke-width="4" fill="none"/>'],
	"records":["b697ff","6251bc",
		'<path fill="#dbd0ff" d="M7 14Q7 10 11 10H20L25 15H37Q41 15 41 19V34Q41 38 37 38H11Q7 38 7 34Z"/>'+
		'<rect x="11" y="16" width="26" height="18" rx="2" fill="#9483da"/><rect x="7" y="19" width="34" height="19" rx="4" fill="#fffaff"/><path d="M24 25H35M24 30H31" stroke="#8870cc" stroke-width="2.3"/><circle cx="16" cy="28" r="3.5" fill="#7560c8"/>'],
	"terminal":["ffd774","fc883b",
		'<path fill="#fff7dc" d="M6 23L22 9Q24 7 26 9L42 23H37V37Q37 40 34 40H14Q11 40 11 37V23Z"/><rect x="17" y="22" rx="1" width="14" height="13" fill="#f29a38"/><path d="M24 21V36M16 28H32" stroke="#fff7dc" stroke-width="2"/>'],
	"shop":["ffad54","f0522d",
		'<path d="M17 19V15A7 7 0 0 1 31 15V19" fill="none" stroke="#fff4c7" stroke-width="3"/><path fill="#fff6dd" d="M10 16H38L40 36Q40 40 36 40H12Q8 40 8 36Z"/>'+
		'<path fill="#ed5a27" d="M13 22L22 25L26 22L34 21L28 31L18 34L21 30Z"/>'],
	"inventory":["6eaeaf","255456",
		'<path d="M19 12V8H29V12M9 24V34M39 24V34" fill="none" stroke="#ffdb9b" stroke-width="3"/><rect x="11" y="10" width="26" height="30" rx="7" fill="#ffcd8c"/>'+
		'<rect x="14" y="25" width="20" height="11" rx="3" fill="#b57442"/><path d="M15 28H33" stroke="#613e2a" stroke-width="2"/><rect x="21" y="15" width="6" height="5" fill="#865337"/>'],
	"notifications":["ff86a3","d73262",
		'<path fill="#fff4e1" d="M10 34Q8 34 9 32L13 26V21Q13 12 21 11Q24 4 27 11Q35 12 35 21V26L39 32Q40 34 38 34Z M19 36A5 5 0 0 0 29 36Z"/><circle cx="35" cy="13" r="5" fill="#ffdc6e" stroke="#e1466e" stroke-width="2"/>'],
	"arcline":preload("res://assets/dealership/launcher.webp"),
	"stocks":["244661","101a2b",
		'<path d="M10 38V11M19 38V11M28 38V11M37 38V11" stroke="#46627c" stroke-width="1" opacity=".65"/><path d="M6 33L16 24L23 29L32 19L41 14" stroke-width="3.7" stroke="#54f2c1" fill="none"/><path d="M33 13L42 12L41 21" stroke-width="3" stroke="#54f2c1" fill="none"/>'],
	"drone":["227380","0a2132",
		'<g fill="none" stroke="#cfedf0" stroke-width="2.8"><path d="M8 16V8H16M32 8H40V16M8 32V40H16M32 40H40V32"/><path d="M12 30A13 13 0 1 1 36 30" stroke="#61f2c1" stroke-width="3.8"/></g>'+
		'<path d="M21 25L33 16L26 29Z" fill="#fff"/><circle cx="24" cy="27" r="4" fill="white"/><path d="M19 35H29" stroke="#ffc263" stroke-width="2.8"/>'],
	"network":["779cff","4354c5",
		'<path d="M24 13L11 33H37Z" stroke="#cbd6ff" stroke-width="3" fill="none"/><circle cx="24" cy="13" r="7" fill="white"/><circle cx="11" cy="33" r="6" fill="#8ff7df"/><circle cx="37" cy="33" r="6" fill="#fff2ba"/>'],
	"achievements":["e76a4e","892635",
		'<path fill="#ffd180" d="M16 25L10 40L18 37L22 42L25 28L30 42L34 37L40 40L32 24Z"/>'+
		'<circle cx="24" cy="19" r="13" fill="#ffdd92" stroke="#fff4d1" stroke-width="2"/><circle cx="24" cy="19" r="10" fill="#bb4237"/>'+
		'<path fill="#fff2be" d="M24 11L26.4 16.2L32 17L28 21L29 27L24 24L19 27L20 21L16 17L21.6 16.2Z"/>'],
	"settings":["c5cdd7","596478",
		'<g stroke="#37465b" stroke-width="3.5"><path d="M10 13H38M10 24H38M10 35H38"/></g><g fill="white"><circle cx="19" cy="13" r="5"/><circle cx="31" cy="24" r="5"/><circle cx="16" cy="35" r="5"/></g>'],
	"debug":["577385","273443",'<path d="M12 14L22 23L12 32M26 33H36" fill="none" stroke="#8bffda" stroke-width="3.5"/>']
}

static func raster(key: String) -> Texture2D:
	var parts=MARKS[key]
	if parts is Texture2D: return parts
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="144" height="144" viewBox="0 0 48 48" stroke-linecap="round" stroke-linejoin="round">'
	svg+='<defs><linearGradient id="tile" x1=".3" y1="0" x2=".55" y2="1"><stop offset="0" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient></defs>'%[parts[0],parts[1]]
	svg+='<rect x="1" y="1" width="46" height="46" rx="12" fill="url(#tile)" stroke="#ffffff" stroke-opacity=".27" stroke-width=".8"/>'
	var image=Image.new()
	image.load_svg_from_string(svg+parts[2]+"</svg>")
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
