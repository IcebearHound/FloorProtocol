extends Control
## Presentation-only activity capsule; battery truth remains host-owned.
var phone
var expanded_for=0.0
var capsule=Vector2(132,36)
var source=""
var initialized=false
var pulse=0.0
var face_box=StyleBoxFlat.new()
var face_progress=0.0
var recognizing=false
var success=false
func _ready():
 name="DynamicIsland"; size=Vector2(196,84); mouse_filter=Control.MOUSE_FILTER_STOP; mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 tooltip_text="点击查看手机电量与连接状态"
func _gui_input(event: InputEvent):
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  expanded_for=0.0 if expanded_for>0 else 4.0; accept_event()
func _process(delta: float):
 if not phone or not is_visible_in_tree(): return
 var next=str(phone.c.phone_power.state().get("source",""))
 if next!=source and initialized: expanded_for=3.4
 source=next; initialized=true; pulse+=delta; expanded_for=maxf(0,expanded_for-delta)
 var lock=phone.lock
 recognizing=phone.c.panel.visible and ((phone.c.handbook.page=="lock" and lock.has_face() and not lock.use_pin and not lock.unlocked) or (lock.recording and lock.scan_visible()))
 success=Time.get_ticks_msec()<lock.effect_until
 face_progress=lock.scan_progress() if lock.recording else clampf((Time.get_ticks_msec()-lock.unlock_start)/850.0,0,1) if recognizing else 1.0 if success else 0.0
 capsule=capsule.lerp(Vector2(196,68) if recognizing or success else Vector2(196,76) if expanded_for>0 else Vector2(132,36),1-exp(-delta*15))
 queue_redraw()
func _draw():
 if not phone: return
 var rect=Rect2(Vector2((196-capsule.x)*.5,0),capsule)
 face_box.bg_color=Color("020304"); face_box.set_corner_radius_all(ceili(minf(22,capsule.y*.5))); face_box.anti_aliasing=true
 draw_style_box(face_box,rect)
 var level=roundi(phone.c.phone_power.level()); var charging=not source.is_empty(); var font=get_theme_default_font(); var green=Color("#aecbe0")
 if recognizing or success:
  var center=Vector2(rect.position.x+36,rect.size.y*.5); var color=green if success else Color("4e8df8")
  var breath=1.0 if success else .70+.30*sin(pulse*5)
  color.a=breath
  if success:
   draw_circle(center,17,Color(.26,.33,.41,.35),true,-1,true)
   draw_polyline(PackedVector2Array([center+Vector2(-9,0),center+Vector2(-2,7),center+Vector2(10,-8)]),color,3,true)
  else:
   for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
    var at=center+corner*Vector2(13,14)
    draw_polyline(PackedVector2Array([at-Vector2(corner.x*7,0),at,at-Vector2(0,corner.y*7)]),color,2.2,true)
   draw_line(center+Vector2(-5,-4),center+Vector2(-5,-1),color,2,true); draw_line(center+Vector2(5,-4),center+Vector2(5,-1),color,2,true)
   draw_polyline(PackedVector2Array([center+Vector2(0,0),center+Vector2(0,4),center+Vector2(-2,4)]),color,1.5,true)
   draw_arc(center+Vector2(0,3),7,.30,PI-.30,16,color,1.7,true)
   draw_arc(center,21,-PI*.5,-PI*.5+TAU*face_progress,56,color,1.4,true)
  draw_string(font,Vector2(center.x+31,center.y-3),"人脸已录入" if success and phone.lock.enrollment_complete else "已解锁" if success else "录制人脸" if phone.lock.recording else "正在识别",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
  draw_string(font,Vector2(center.x+31,center.y+16),"Face ID · 完成" if success else "Face ID · %s%%"%roundi(face_progress*100),HORIZONTAL_ALIGNMENT_LEFT,-1,11,color)
  return
 if phone.c.handbook.page in ["setup","lock"]:
  var center=Vector2(rect.position.x+24,18); var color=Color("d6d9e0")
  draw_rect(Rect2(center+Vector2(-5,-1),Vector2(10,9)),color,true)
  draw_arc(center+Vector2(0,-2),4,PI,TAU,12,color,1.8,true)
  draw_string(font,Vector2(center.x+16,23),"输入密码" if phone.lock.configured else "设置手机",HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)
  return
 if capsule.y>53:
  var alpha=clampf((capsule.y-53)/23,0,1)
  draw_string(font,Vector2(rect.position.x+17,27),"正在充电" if charging else "电量耗尽" if level==0 else "手机电量",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(green if charging else Color.WHITE,alpha))
  draw_string(font,Vector2(rect.end.x-61,27),str(level)+"%",HORIZONTAL_ALIGNMENT_RIGHT,44,16,Color(Color.WHITE,alpha))
  var detail="有线充电" if source=="bank" else "无线充电" if charging else "连接充电器以开机" if level==0 else phone.settings.network_text()
  draw_string(font,Vector2(rect.position.x+17,55),detail,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color(.65,.68,.72,alpha))
 else:
  var lens=Vector2(rect.end.x-18,18)
  draw_circle(lens,5,Color("080e18"),true,-1,true); draw_circle(lens,2.7,Color("132640"),true,-1,true); draw_circle(lens+Vector2(-.7,-.8),.8,Color("395577"),true,-1,true)
  if charging:
   var x=rect.position.x+18
   draw_polyline(PackedVector2Array([Vector2(x+3,10),Vector2(x-2,19),Vector2(x+4,18),Vector2(x,26)]),green,2.1,true)
   draw_string(font,Vector2(x+15,24),str(level)+"%",HORIZONTAL_ALIGNMENT_LEFT,-1,16,green)
  elif level<=20:
   draw_circle(Vector2(rect.position.x+20,18),3,Color("ff625d"),true,-1,true)
   draw_string(font,Vector2(rect.position.x+32,23),str(level)+"%",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f7a59b"))
