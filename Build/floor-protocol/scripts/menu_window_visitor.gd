extends SubViewport
## The light well and the visitor share real depth, perspective and occlusion.
var view: Camera3D
var body: MeshInstance3D
var key_light: SpotLight3D
var rim_light: OmniLight3D
const BODY_MESH=preload("res://assets/menu_registry/WindowWatcher/WatchingVisitor.obj")
const KINDS=["watching","edge","distant"]
const LANDMARKS={"watching":Vector3(0,1.835,.02),"edge":Vector3(0,1.835,.02),"distant":Vector3(0,1.68,.02)}
const GEOMETRY_SOURCE="res://assets/menu_registry/WindowWatcher/source.json"
var skin_materials: Array[ShaderMaterial]=[]
var current_kind="watching"
var current_event=""
var session_seed=0
var current_landmark=Vector3.ZERO
var reveal_value=-1.0
var courtyard: Node3D
var background_pass: SubViewport
var background_view: Camera3D

func build():
    name="WindowVisitorPass"; size=Vector2i(960,600)
    own_world_3d=true; transparent_bg=false
    render_target_update_mode=SubViewport.UPDATE_ONCE
    var world=Node3D.new(); world.name="VisitorWorld"; add_child(world)
    var environment=Environment.new()
    environment.background_mode=Environment.BG_COLOR; environment.background_color=Color("0b1212")
    environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color=Color("84958c"); environment.ambient_light_energy=.15
    environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
    environment.fog_enabled=true; environment.fog_light_color=Color("142221")
    environment.fog_density=.022; environment.fog_light_energy=.16
    view=Camera3D.new(); view.name="VisitorCamera"; view.environment=environment
    view.near=.05; view.far=80; view.current=true; world.add_child(view)
    courtyard=preload("res://scripts/menu_window_courtyard.gd").new(); world.add_child(courtyard); courtyard.build()
    var material=ShaderMaterial.new(); material.shader=preload("res://shaders/menu_window_skin.gdshader")
    skin_materials.append(material)
    body=MeshInstance3D.new(); body.name="StandingGiant"
    body.mesh=BODY_MESH; body.material_override=material
    body.set_meta("geometry_source",GEOMETRY_SOURCE); world.add_child(body)
    key_light=SpotLight3D.new(); key_light.name="VisitorGrazingLight"
    key_light.light_color=Color("b8b8aa"); key_light.spot_range=10
    key_light.light_cull_mask=1
    key_light.light_energy=.65
    key_light.spot_angle=48; key_light.spot_attenuation=.8
    key_light.shadow_enabled=true; world.add_child(key_light)
    rim_light=OmniLight3D.new(); rim_light.name="VisitorEdgeLight"
    rim_light.light_color=Color("718b88"); rim_light.omni_range=4
    rim_light.shadow_enabled=false; rim_light.light_cull_mask=1; rim_light.light_energy=.45; world.add_child(rim_light)
    # An independent empty courtyard permits complete hard cuts of the figure,
    # including ambient light and occlusion, while the architecture stays still.
    background_pass=SubViewport.new(); background_pass.name="CourtyardPass"
    background_pass.size=size; background_pass.world_3d=find_world_3d()
    background_pass.render_target_update_mode=SubViewport.UPDATE_ONCE; add_child(background_pass)
    background_view=Camera3D.new(); background_view.name="CourtyardCamera"
    background_view.environment=environment; background_view.cull_mask=2
    background_view.near=.05; background_view.far=80; background_view.current=true
    background_pass.add_child(background_view)
    select_event("initial"); set_reveal(0)

func configure(seed_value: int):
    session_seed=seed_value; current_event=""

func select_event(event_id: String):
    if event_id.is_empty() or event_id==current_event: return
    current_event=event_id
    var rng=RandomNumberGenerator.new(); rng.seed=session_seed+event_id.hash()
    var pick=rng.randf()
    current_kind="watching" if pick<.57 else "edge" if pick<.86 else "distant"
    current_landmark=LANDMARKS[current_kind]
    var giant_scale=rng.randf_range(4.5,5.0)
    var framed=Vector3(4.65,1.71,-5.16)
    if current_kind=="edge": framed=Vector3(4.4,1.73,-4.19); giant_scale=5.2
    if current_kind=="distant": framed=Vector3(8.2,1.39,-12.65); giant_scale=3.2
    framed+=Vector3(0,rng.randf_range(-.05,.045),rng.randf_range(-.15,.15))
    body.scale=Vector3.ONE*giant_scale
    # The face looks toward the duty room, never toward an arbitrary display camera.
    body.rotation=Vector3(0,-.53+rng.randf_range(-.10,.10),0)
    body.position=framed-body.basis*current_landmark
    var bounds=body.transform*body.mesh.get_aabb()
    var outward=maxf(0.0,3.58-bounds.position.x)
    body.position+=Vector3(outward,(framed.y-2.12)*outward/framed.x,(framed.z-4.65)*outward/framed.x)
    var target=body.to_global(current_landmark)
    key_light.position=target+Vector3(-2.0,.90,-.40); key_light.look_at(target)
    rim_light.position=target+Vector3(.8,.45,-.95)
    render_target_update_mode=SubViewport.UPDATE_ONCE

func set_reveal(value: float):
    if is_equal_approx(reveal_value,value): return
    reveal_value=1.0 if value>=.5 else 0.0
    var show_body=reveal_value>0.0
    if body.visible!=show_body:
        body.visible=show_body
        render_target_update_mode=SubViewport.UPDATE_ONCE

func sync_view(main: Camera3D,source_space: Node3D):
    var next_view=source_space.global_transform.affine_inverse()*main.global_transform
    var dimensions=main.get_viewport().get_visible_rect().size
    var target=Vector2i(960,roundi(960*dimensions.y/maxf(dimensions.x,1)))
    if not view.transform.is_equal_approx(next_view) or not is_equal_approx(view.fov,main.fov) or size!=target or view.keep_aspect!=main.keep_aspect or view.h_offset!=main.h_offset or view.v_offset!=main.v_offset:
        view.transform=next_view; view.fov=main.fov; view.keep_aspect=main.keep_aspect
        view.h_offset=main.h_offset; view.v_offset=main.v_offset; size=target
        background_view.transform=next_view; background_view.fov=main.fov; background_view.keep_aspect=main.keep_aspect
        background_view.h_offset=main.h_offset; background_view.v_offset=main.v_offset; background_pass.size=target
        background_pass.render_target_update_mode=SubViewport.UPDATE_ONCE
        render_target_update_mode=SubViewport.UPDATE_ONCE
