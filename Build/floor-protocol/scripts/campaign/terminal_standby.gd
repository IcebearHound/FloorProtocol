extends RefCounted
## The four engraved channel cards on the standby LCD. No subject, tracking
## dots or timecode: only the opened terminal represents live camera data.
const ART="""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="356" viewBox="0 0 512 356">
<defs>
<linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#172c2c"/><stop offset="1" stop-color="#78958c"/></linearGradient>
<linearGradient id="v"><stop stop-color="#273f3e"/><stop offset=".5" stop-color="#607972"/><stop offset="1" stop-color="#293b39"/></linearGradient>
</defs>
<rect width="512" height="356" fill="#0b1417"/>
<g transform="translate(2 2)">
<path fill="url(#h)" d="M0 0H252V174H0Z"/>
<path fill="url(#v)" d="M0 0L104 54H156L252 0V174L157 97H104L0 174Z"/>
<path fill="#142325" d="M110 63H128V96H110ZM132 63H150V96H132ZM10 14L51 33V134L10 164ZM70 43L88 50V106L70 122ZM175 45L198 33V130L175 112Z"/>
<path stroke="#92b3a4" stroke-width="3" d="M21 89L37 87M74 81L82 80M180 80L190 81"/>
<path stroke="#283c39" fill="none" stroke-width="2" d="M155 97L220 174M105 97L54 174M130 97V174M30 152H225M62 128H193M89 109H172"/>
<path fill="#d5f7db" d="M71 9H192L174 21H92ZM103 33H157L148 40H112ZM119 46H142L139 50H122Z"/>
</g>
<g transform="translate(258 2)">
<path fill="url(#v)" d="M0 0H252V174H0Z"/>
<path fill="#122426" d="M24 22H140V134H24Z"/>
<path fill="url(#v)" d="M30 29H134V126H30Z"/>
<path stroke="#192a2d" stroke-width="3" d="M82 28V129M147 58V80M153 58V80M148 65H153"/>
<path fill="#b8e7cb" d="M68 12H96V18H68ZM146 62H154V69H146Z"/>
<path fill="url(#h)" d="M0 130H252V174H0Z"/>
<path fill="#243633" d="M181 14H243V135H181Z"/>
<path fill="#a4caba" d="M190 26H233V86H190ZM191 99H229V107H191Z"/>
<path stroke="#47645a" stroke-width="4" d="M196 38H224M196 49H218M196 60H224M196 71H214"/>
</g>
<g transform="translate(2 180)">
<path fill="url(#h)" d="M0 0H252V174H0Z"/>
<path fill="#122627" d="M0 57L252 6V0H0ZM0 174V126L252 74V174Z"/>
<path stroke="#9ab0a1" stroke-width="4" d="M28 25L107 9M141 45L230 27"/>
<path fill="#26403b" d="M32 121V57L123 40V103ZM133 101V39L236 18V79Z"/>
<path stroke="#8aa59a" stroke-width="4" fill="none" d="M37 66L118 50M37 82L118 66M37 98L118 82M138 49L229 30M138 65L229 46M138 81L229 62"/>
<path stroke="#142327" stroke-width="5" d="M49 54V116M84 45V111M155 34V92M201 26V85"/>
<path fill="#647f75" d="M51 147L126 129L175 145L103 165Z"/>
</g>
<g transform="translate(258 180)">
<path fill="url(#v)" d="M0 0H252V174H0Z"/>
<path fill="#192e2c" d="M0 99L85 20H196L113 101V174H0Z"/>
<path stroke="#859f92" stroke-width="5" d="M78 29H181M66 39H171M56 49H159M44 59H147M32 69H136M20 79H125M9 89H115"/>
<path fill="url(#h)" d="M0 99H114L252 174H0Z"/>
<path fill="none" stroke="#15282b" stroke-width="6" d="M114 75V174M145 43V174M174 14V174M204 81V174M241 61V174M107 81L190 1M107 81L176 105L252 54"/>
<path fill="#d4f9d5" d="M204 21H239V36H204Z"/>
</g></svg>"""

static func panel() -> QuadMesh:
	var image=Image.new()
	image.load_svg_from_string(ART)
	for y in range(1,image.get_height(),3):
		for x in image.get_width():
			image.set_pixel(x,y,image.get_pixel(x,y).darkened(.24))
	image.generate_mipmaps()
	var lcd=StandardMaterial3D.new()
	lcd.albedo_texture=ImageTexture.create_from_image(image)
	lcd.emission_enabled=true; lcd.emission_texture=lcd.albedo_texture
	lcd.emission=Color.WHITE; lcd.emission_energy_multiplier=.26
	lcd.roughness=.35
	var screen=QuadMesh.new(); screen.size=Vector2(.147,.102); screen.material=lcd
	return screen
