extends Control
## iPhone-inspired compact status row. Original Smart UI pixels remain the meter fills.
var BAR=atlas("bar",Rect2(4,5,12,4))
var FILL=atlas("battery_fill",Rect2(0,5,32,4))
var phone
var light=true
var caption: Label
func _ready():
 custom_minimum_size=Vector2(112,26); size_flags_vertical=Control.SIZE_SHRINK_CENTER; mouse_filter=Control.MOUSE_FILTER_PASS
 caption=Label.new(); caption.position=Vector2(71,4); caption.size=Vector2(33,17); caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
 caption.add_theme_font_size_override("font_size",11); add_child(caption)
 var digits=SystemFont.new(); digits.font_names=PackedStringArray(["Arial"]); digits.font_weight=600; caption.add_theme_font_override("font",digits)
 caption.size=Vector2(33,17)
 caption.hide() # Draw digits inside the battery bounds, independent of Label minimum height.
func _process(_delta: float):
 if not phone or not is_visible_in_tree(): return
 var level=phone.c.phone_power.shown_percent(); var charging=not str(phone.c.phone_power.state().get("source","")).is_empty()
 caption.text=str(level)
 caption.add_theme_color_override("font_color",Color("10251d") if light or charging or level<=20 else Color.WHITE)
 tooltip_text="蜂窝：%s\nHouse Wi-Fi：%s\n手机电量：%s%% · %s"%["4G" if phone.cellular_online() else "无服务",phone.c.phone_power.wifi_status(),level,"正在充电" if charging else "低电量模式" if phone.c.phone_power.preference("low_power") else "电池供电"]
 queue_redraw()
func _draw():
 if not phone: return
 var ink=Color("f5f7fa") if light else Color("24313a")
 var cellular=phone.cellular_online(); var wifi=phone.wifi_connected()
 for bar in 4:
  var height=5+bar*3
  draw_texture_rect(BAR,Rect2(3+bar*6,19-height,4,height),false,ink if cellular else Color(ink,.25))
 var wifi_ink=ink if wifi else Color(ink,.25)
 for radius in [7.0,11.0]: draw_arc(Vector2(47,18.5),radius,deg_to_rad(226),deg_to_rad(314),24,wifi_ink,2.3,true)
 draw_circle(Vector2(47,16.5),1.65,wifi_ink,true,-1,true)
 if wifi and not phone.wifi_online():
  draw_line(Vector2(61,7),Vector2(61,13),Color("ffd60a"),2,true)
  draw_circle(Vector2(61,17),1,Color("ffd60a"),true,-1,true)
 var level=phone.c.phone_power.level(); var charging=not str(phone.c.phone_power.state().get("source","")).is_empty()
 var color=Color("b3d1e7") if charging else Color("ffd60a") if phone.c.phone_power.preference("low_power") else Color("ff625d") if level<=20 else ink
 var border=StyleBoxFlat.new(); border.bg_color=Color("9ba2aa") if light else Color("55606a"); border.border_color=Color(ink,.55); border.set_border_width_all(1); border.set_corner_radius_all(4); border.anti_aliasing=true
 draw_style_box(border,Rect2(71,4,33,17)); draw_style_box(pill(Color(ink,.55),1),Rect2(105,9,2,7))
 # Rounded clip keeps the asset fill inside the compact battery silhouette.
 var filled=Rect2(73,6,29*level/100,13)
 if filled.size.x>0: draw_style_box(pill(color,2),filled)
 if filled.size.x>4: draw_texture_rect(FILL,Rect2(filled.position+Vector2(2,1),Vector2(filled.size.x-4,11)),false,color)
 if charging: draw_line(Vector2(109,7),Vector2(107,13),Color("b3d1e7"),1.5,true); draw_line(Vector2(107,13),Vector2(111,12),Color("b3d1e7"),1.5,true); draw_line(Vector2(111,12),Vector2(109,18),Color("b3d1e7"),1.5,true)
 var font=caption.get_theme_font("font"); var number=str(phone.c.phone_power.shown_percent()); var extent=font.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,11)
 var baseline=4+(17-font.get_ascent(11)-font.get_descent(11))*.5+font.get_ascent(11)
 draw_string(font,Vector2(71+(33-extent.x)*.5,baseline),number,HORIZONTAL_ALIGNMENT_LEFT,-1,11,caption.get_theme_color("font_color"))
static func pill(color: Color,radius: int) -> StyleBoxFlat:
 var box=StyleBoxFlat.new(); box.bg_color=color; box.set_corner_radius_all(radius); box.anti_aliasing=true; return box
static func atlas(key: String,region: Rect2) -> AtlasTexture:
 var texture=AtlasTexture.new(); texture.atlas=load("res://assets/ui/phone_status/"+key+".png"); texture.region=region; return texture
