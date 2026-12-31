extends SubViewportContainer
const Shaping=preload("res://ui/shape_handles.gd")
const LimbHandles=preload("res://ui/limb_handles.gd")
const Parts=preload("res://simulation/parts.gd")
const Beast=preload("res://actors/beast.gd")
const Coat=preload("res://actors/coat_canvas.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Design=preload("res://simulation/designs.gd")
const DIAL=preload("res://shaders/plinth.gdshader")
const LIGHTS=preload("res://shaders/exhibit.gdshader")
const KIT=preload("res://ui/kit.gd")
signal controlled(key:String,value:float)
signal start_edit(kind:String,index:int)
signal ended()
signal moved_detail(location:Dictionary)
signal failure(reason:String)
signal pose_changed()
signal organ_picked(area:Dictionary)
signal organ_removed(id:String)
signal part_removed()
signal part_resized(area:Dictionary,amount:float)
signal open_region(area:Dictionary)
const CAMERAS={
    "Whole":[-1.163,.154],"Side":[-PI/2,.049],"Head":[-.796,.086],"Throat":[-1.257,-.12],
    "Front":[0,.126],"Back":[PI,.113],"Top":[-PI/2,1.467],
    "Paws":[-1.27,.109],"Tail":[-1.988,.192]}
var viewport3:SubViewport
var actor:Beast
var camera:Camera3D
var scene:Node3D
# Environment, key, rim, bounce, skin moisture, shadow and cyclorama.
const LAMPS=[
    ["Studio","cadde3",.414,"ffe4c1",1.397,"c8e7ff",1.126,"ffca96",.291,0.,0.,[.051,.094,.112],[.311,.388,.377],[.062,.094,.103]],
    ["Overcast","c2d0db",.661,"fff9eb",1.147,"c3dbff",.935,"c4c7bc",.312,.173,.063,[.112,.153,.181],[.531,.552,.559],[.161,.161,.171]],
    ["Downpour","9aaabb",.43,"d6e7fa",1.401,"dae9ff",1.647,"b3c9dd",.374,.99,.361,[.034,.046,.069],[.261,.347,.395],[.051,.069,.079]],
    ["Moonlight","899dca",.218,"a4c9ff",.687,"ded2b1",1.317,"b7c8e6",.23,.373,.874,[.01,.018,.041],[.113,.153,.213],[.013,.031,.047]],
    ["Sunset","d5d4df",.391,"ffcf96",1.439,"ffbc71",1.796,"89a4c6",.498,.02,.176,[.092,.084,.086],[.466,.339,.263],[.107,.074,.038]]
]
var lamp=0
var key_light:DirectionalLight3D
var bounce:DirectionalLight3D
var rim:DirectionalLight3D
var world:WorldEnvironment
var floor_material:ShaderMaterial
var bg:ColorRect
var yaw=-1.163
var pitch=.154
var center=Vector3.ZERO
var pan=Vector3.ZERO
var growth_ratio=1.
var lineage_lens=false
var gait_phase=-1.
var focus="Whole"
var focus_side=0
var part_span=1.85
var distance=6.
var zoom=1.
var action="Idle"
var sounding={}
var stopped=false
var spin=false
var t=.705
var clock=0.
var dragging=""
var button=MOUSE_BUTTON_LEFT
var grip:Dictionary={}
var drag_start=Vector2.ZERO
var last=Vector2.ZERO
var held=false
var edit_page="Anatomy"
var handles=false
var tweak=false
var limb_page=""
var sculpting=false
var shape_point=2
var shape_center=Vector3.ZERO
var fitted_joint=1
var joint_frame=[]
var gizmos=[]
var morph=preload("res://ui/morph.gd").new()
var section="Frame"
var inspect_bite=false
var inspect_voice=false
var spinal=false
var joint_mode=false
var active_pair=0
var active_joint=0
var selected=-1
var node=2
var pins:Array=[]
var drop_data={}
var hit_cache:Dictionary={}
var row_tool=null
var brush={"brush":"solid","ink":"#c59359","size":.082,"strength":.93,"mirrored":true}
var painting=false
var modeling=false
var pulling=false
var direct=preload("res://ui/direct.gd").new()
var clay=preload("res://ui/skin_brush.gd").new()
var cursor=Vector2(-1,-1)
var active_layer=-1
var remaining=0
var initial=true
var grid_ready=false
var editing=false
var pending=false
var sizes=preload("res://ui/body_job.gd").new()
var samples=preload("res://ui/sculpt_cache.gd").new()
var queued_size=false
var size_since=0
var cancelled_size=false
var model:Dictionary
var overlay:Control
var animator_overlay:Control
var time_to_full=0.
var drag_type=""
var fitting:Beast
var preview_mirror=false
const Body=preload("res://ui/body_parts.gd")
var target_organ={}
var holding=false
var carry_held=false
var fit_pending=false
var drop_index=0
var held_parts:Array=[]
var dirty=true
var flight_surfaces=false
var last_span=Vector3.ZERO
var last_center=Vector3.ZERO

func setup(first_model:Dictionary):
    model=first_model
    stretch=true
    mouse_target=true
    clip_contents=true
    mouse_filter=Control.MOUSE_FILTER_STOP
    mouse_default_cursor_shape=Control.CURSOR_DRAG
    bg=ColorRect.new()
    bg.material=ShaderMaterial.new()
    bg.material.shader=LIGHTS
    bg.material.set_shader_parameter("grain",Wild.noise_map())
    bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
    get_parent().add_child(bg)
    get_parent().move_child(bg,get_index())
    resized.connect(lay_out)
    viewport3=SubViewport.new()
    viewport3.own_world_3d=true
    viewport3.transparent_bg=true
    viewport3.handle_input_locally=false
    viewport3.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    viewport3.msaa_3d=Viewport.MSAA_2X if Wild.settings.quality!="Performance" else Viewport.MSAA_DISABLED
    add_child(viewport3)
    scene=Node3D.new()
    viewport3.add_child(scene)
    camera=Camera3D.new()
    camera.fov=30
    camera.near=.031
    camera.far=65
    scene.add_child(camera)
    world=WorldEnvironment.new()
    var env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("172324")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("cadde3")
    env.ambient_light_energy=.414
    env.tonemap_mode=Environment.TONE_MAPPER_ACES
    env.tonemap_exposure=.913
    env.ssao_enabled=Wild.settings.quality=="High"
    env.ssao_radius=.181
    env.ssao_intensity=1.917
    env.ssao_power=1.157
    env.ssao_light_affect=.371
    world.environment=env
    scene.add_child(world)
    key_light=light(.0,Color("ffe4c1"),1.397,true)
    rim=light(.0,Color("c8e7ff"),1.126,false)
    bounce=light(.0,Color("ffca96"),.291,false)
    actor=Beast.new()
    scene.add_child(actor)
    var base=MeshInstance3D.new()
    base.mesh=PlaneMesh.new()
    base.mesh.size=Vector2(10.5,10.5)
    base.position.y=-.005
    floor_material=ShaderMaterial.new()
    floor_material.shader=DIAL
    floor_material.set_shader_parameter("grain",Wild.noise_map())
    base.material_override=floor_material
    base.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    scene.add_child(base)
    overlay=KIT.group(get_parent())
    overlay.clip_contents=true
    overlay.draw.connect(draw_handles)
    lay_out()
    stopped=Wild.settings.reduce_motion
    mouse_exited.connect(pointer_left)
    rebuild(first_model,false,true)
    _process(0)

func pointer_left():
    if not dragging:cursor=Vector2(-1,-1)
    overlay.queue_redraw()

func light(_angle:float,c:Color,energy:float,shadow:bool):
    var l=DirectionalLight3D.new()
    l.light_energy=energy
    l.light_color=c
    l.shadow_enabled=shadow
    l.directional_shadow_max_distance=15
    l.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
    l.shadow_blur=1.796
    l.shadow_bias=.031
    l.shadow_normal_bias=.865
    scene.add_child(l)
    return l

func change_light():
    lamp=posmod(lamp+1,LAMPS.size())
    var src=LAMPS[lamp]
    world.environment.ambient_light_color=Color(src[1])
    world.environment.ambient_light_energy=src[2]
    var lamps=[key_light,rim,bounce]
    for i in 3:
        lamps[i].light_color=Color(src[3+i*2])
        lamps[i].light_energy=src[4+i*2]
        var c=src[11+i]
        bg.material.set_shader_parameter(["upper_color","halo_color","floor_color"][i],Vector3(c[0],c[1],c[2]))
    dirty=true

func lay_out():
    if not bg or not overlay:return
    for obj in [bg,overlay]:KIT.rect(obj,position.x,position.y,size.x,size.y)
    initial=true
    dirty=true

func rebuild(m:Dictionary,coarse:bool=false,immediate:bool=false):
    if direct.waiting:direct.abort(self)
    if not pulling:direct.picked_kind=""
    model=m
    pending=true
    queued_size=coarse
    editing=coarse
    time_to_full=.108 if coarse else .0
    dirty=true
    if immediate:generate()

func refine():
    editing=false
    time_to_full=.0
    queued_size=true
    pending=true
    dirty=true

func adjusting()->bool:
    return sizes.busy() or queued_size

func poll_sizes(force=false):
    if pending and queued_size:
        pending=false
        queued_size=false
        if not sizes.busy():size_since=Time.get_ticks_msec()
        var hit_data={} if editing else samples.recall(model)
        if hit_data:
            if sizes.busy():
                # An older drag may be finishing when the user returns
                # exactly to their starting value. Drop it after joining.
                cancelled_size=true
                sizes.waiting={}
            install(hit_data)
            return
        cancelled_size=false
        sizes.latest(model,Sculpt.MED if editing else Sculpt.HIGH)
    if not sizes.busy():return
    var candidate=sizes.take(force,not force and editing)
    if candidate and not cancelled_size:
        install(candidate)
        actor.animate(t)
    if not sizes.busy():cancelled_size=false
    if is_instance_valid(overlay):overlay.queue_redraw()

func generate():
    if direct.waiting:
        direct.flush(self)
        if not pending:return
    if sizes.busy() or queued_size:
        if pending and not queued_size:
            sizes.reset()
            cancelled_size=false
        else:
            poll_sizes(true)
            if actor.sculpt and actor.sculpt.lod==Sculpt.HIGH and not pending:return
    var cached={} if editing else samples.recall(model)
    if not cached:cached=Sculpt.new().run(model.duplicate(true),1 if editing else 0)
    install(cached)

func resolve_surface():
    if direct.waiting:direct.flush(self)
    if editing or queued_size:refine()
    if pending or sizes.busy() or actor.sculpt.lod!=Sculpt.HIGH:
        generate()
        actor.animate(t)
        dirty=true

func install(complete:Dictionary):
    samples.remember(complete)
    actor.install(complete)
    morph.samples.clear()
    pending=false
    if dragging=="detail" and hit_cache.has("stack"):
        hit_cache={"stack":hit_cache.stack}
    elif dragging=="part_row" and hit_cache.has("layout"):
        # Placement changes the ornaments alone. Keep the skin under
        # the cursor fixed until the player releases the handle.
        hit_cache={"layout":hit_cache.layout}
    else:
        hit_cache={}
    var box=actor.body.mesh.get_aabb()
    flight_surfaces=model.form.back=="wings" or "membrane" in Parts.types(model)
    last_span=box.size
    last_center=box.get_center()
    last_center.x=0.
    last_center.y-=.048
    dirty=true

func show_angle(id:String):
    focus=id
    spin=false
    pan=Vector3.ZERO
    zoom=1
    yaw=CAMERAS[id][0]
    pitch=CAMERAS[id][1]
    dirty=true

# Track the selected foot or raised hand in its current animation pose.
# Keep one side fixed while orbiting so the subject does not jump across.
func frame_foot(pair:int):
    var role=Parts.Joints.kind(model,pair)
    if role=="off":
        show_angle("Side")
        return
    focus="Foot"
    active_pair=pair
    focus_side=0
    spin=false
    pan=Vector3.ZERO
    zoom=1.
    yaw=-.891
    pitch=.164 if role=="hand" else .564
    dirty=true

# Frame a particular limb or ornament from its outer side. Its mount
# follows the posed skeleton while the animal walks or calls.
func frame_part(index:int,reframe=false,side=-1):
    if index<0 or index>=model.decorations.size():return
    if focus=="Attachment" and selected==index and not reframe:
        show_angle("Whole")
        return
    resolve_surface()
    if index>=actor.r.mounts.size() or actor.r.mounts[index].is_empty():return
    var m=actor.r.mounts[index]
    var i=0
    if m.size()>1 and camera.position.distance_to(m[1].origin)<camera.position.distance_to(m[0].origin):i=1
    if side>=0 and side<m.size():i=side
    var item=model.decorations[index]
    joint_frame=[]
    focus="Attachment"
    spin=false
    selected=index
    focus_side=i
    var v=(m[i].basis.y*.64+camera.basis.z*.36).normalized()
    if absf(v.y)>.941:v=(v+camera.basis.z*.478).normalized()
    var carrier=actor.r.carriers[index][i]
    if carrier.has("chain"):v=LimbHandles.angle(self,carrier.chain)
    if sculpting and carrier.has("shape"):v=Shaping.angle(carrier.transform,camera)
    yaw=atan2(v.x,v.z)
    pitch=clampf(asin(clampf(v.y,-1.,1.))*.844,-.108,1.234) if sculpting else clampf(asin(clampf(v.y,-1.,1.))*.772,-.108,.851)
    part_span=clampf(item.size*maxf(item.stretch,maxf(item.depth,item.width))*(2.96 if item.type in ["pincer","strider","membrane"] else 1.96),1.62,5.14)
    if sculpting and carrier.has("shape"):
        var fit=Shaping.frame(carrier)
        part_span=fit[0]
        shape_center=fit[1]
    pan=Vector3.ZERO
    zoom=1.
    dirty=true

func preview(id:String):
    action=id
    sounding={}
    stopped=false
    clock=0
    dirty=true

func _process(dt:float):
    if not actor:return
    if direct.waiting:
        direct.tick(self)
        if direct.waiting:overlay.queue_redraw()
    if not visible:
        if sizes.busy() and not pending:poll_sizes()
        return
    var time=minf(dt,.079)
    if editing and not pending and dragging.is_empty():
        time_to_full-=time
        if time_to_full<0:refine()
    if pending and not queued_size:generate()
    elif queued_size or sizes.busy():poll_sizes()
    if spin:yaw=wrapf(yaw+time*.317,-PI,PI)
    if not stopped:
        t+=time
        clock+=minf(dt,.31) if sounding else time
    elif not dirty and not spin:
        viewport3.render_target_update_mode=SubViewport.UPDATE_DISABLED
        return
    viewport3.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    dirty=false
    if not stopped and dragging!="part_row":hit_cache={}
    actor.relax()
    actor.wetness=LAMPS[lamp][9]
    actor.darkness=LAMPS[lamp][10]
    actor.walking=1. if action in ["Walk","Run"] else 0.
    actor.run=1. if action=="Run" else 0.
    actor.phase=clock*(12.047 if actor.run else 6.29) if actor.walking else 0.
    if gait_phase>=.0:actor.phase=gait_phase
    if not actor.walking:
        actor.glance=-.119+.087*sin(.941*t)
        actor.nod=.021*sin(t*.714)
    if action=="Feed":
        var passage=fposmod(clock+.23,6.634)
        actor.forage=smoothstep(.09,1.271,passage)*(1.-smoothstep(4.463,5.787,passage))
    if action=="Bite":actor.bite=pow(sin(clampf(fposmod(clock,1.763)*1.632,0,1)*PI),2)
    if action=="Call":
        if sounding:
            actor.call_amt=Design.Calls.jaw(sounding,clock)
            actor.nod-=.134*actor.call_amt
        else:actor.call_amt=pow(maxf(0,sin(clampf(fposmod(clock,3.163)*.51,0,1)*PI)),.8)
    if action=="Swim":
        actor.swimming=true
        actor.wetness=1.
        actor.walking=1.
        actor.phase=clock*7.416
        actor.glance=.089*sin(.759*t)
        actor.nod=.0
    if action=="Glide":
        actor.glide=true
        actor.air=1.
    if inspect_bite:actor.bite=.87
    if inspect_voice:actor.call_amt=.941
    actor.position.y=.459+.082*sin(t*2.63) if actor.glide else 0.
    if actor.swimming:actor.position.y=.471+.063*sin(t*2.156)
    actor.animate(t)
    if fit_pending:show_fitting()
    var paws=PackedVector3Array()
    var rig=actor.r
    for i in 6:
        if i>=rig.legs.size() or rig.legs[i].hand or rig.legs[i].off:paws.append(Vector3(0,8,0));continue
        paws.append(actor.transform*(actor.pose[18+i]*rig.legs[i].foot))
    floor_material.set_shader_parameter("paws",paws)
    LimbHandles.shadows(self,rig)
    frame(time)
    if painting:actor.apply_paint()
    overlay.queue_redraw()

func frame(time:float):
    var rig=actor.r
    var span=last_span
    var ratio=maxf(.3,size.x/maxf(1.,size.y))
    var vertical=maxf(span.y*1.575,maxf(span.z*1.039,span.x)*1.21/ratio)
    var goal=last_center
    if focus in ["Whole","Side"]:
        if model.form.back=="wings":
            # The mesh is stored open. Frame its folded width when the
            # feathers rest against the flanks instead of leaving empty space.
            var folded=maxf(2.*rig.width+.337*span.x,span.x*.491)
            var across=lerpf(folded,span.x,actor.spread)
            vertical=maxf(span.y*1.575,maxf(span.z*1.039,across)*1.284/ratio)
            vertical=maxf(vertical,across*(.58+.367*absf(sin(yaw))))
        goal.z+=absf(cos(yaw))*span.z*.114
        goal.x-=sin(2*yaw)*.053
    elif focus=="Attachment":
        if selected>=0 and selected<rig.mounts.size() and not rig.mounts[selected].is_empty():
            var j=mini(focus_side,rig.mounts[selected].size()-1)
            var seat=rig.mounts[selected][j]
            var carrier=rig.carriers[selected][j]
            if sculpting and carrier.has("shape"):
                goal=actor.bound(shape_center,Shaping.bind(carrier))
                vertical=part_span*maxf(1.,1./ratio)
            elif carrier.has("chain"):
                # Keep the camera still after a drag. Reframing the
                # entire limb would pull the handle away from the cursor.
                if limb_page!="Joints":joint_frame=[]
                var fit=joint_frame
                if not fit:
                    fit=LimbHandles.focus(self,carrier.chain,ratio)
                    if limb_page=="Joints":joint_frame=fit
                goal=fit[0]
                vertical=fit[1]
            else:
                goal=actor.bound(seat.origin+seat.basis.y*part_span*.107,rig.anchors[selected][j])
                vertical=part_span*maxf(1.,1./ratio)
        else:show_angle("Whole")
    elif focus=="Throat":
        var throat=rig.hyoid
        var base=actor.pose[31]*throat.pivot
        var top=actor.pose[1]*rig.head
        goal=base.lerp(top,.354)
        goal.y-=.062*rig.size
        vertical=maxf(1.756*rig.size,3.83*throat.span+.649*throat.length)
        vertical=maxf(vertical,1.476*(.8*throat.length+rig.head_span*rig.size+.136)/ratio)
        vertical+=.459*throat.depth+.324*throat.capacity
    elif focus=="Head":
        goal=actor.pose[1]*rig.head
        goal.z+=(.151+.44*(rig.head_span-.817))*rig.size
        vertical=(1.846+.97*maxf(0.,rig.head_span-.848)+(.286 if model.form.mouth=="sip" else 0.))*rig.size*maxf(1,1/ratio)
        goal.y+=minf(.227,maxf(0,span.y-rig.head.y-.413)*.32)
    elif focus=="Paws":
        goal=Vector3(0,.441,.194)
        vertical=maxf(1.796,rig.half*2.657/ratio)
    elif focus=="Foot":
        var i=active_pair*2+focus_side
        if i<rig.legs.size() and not rig.legs[i].off:
            var l=rig.legs[i]
            var space=actor.pose[18+i]*rig.paw_transform(i)
            var fan=maxf(.0,model.toeSpread-1.)
            var nail=maxf(.0,l.nail_size-1.) if l.sole!="hoof" and l.nails!="bare" else .0
            var extent=.054 if l.sole=="hoof" else .183 if l.hand else .142
            var height=.106 if l.sole=="hoof" else .067
            goal=space*Vector3(.0,height,extent+.041*nail)
            vertical=l.paw*(.989+.247*fan+.17*nail)*maxf(1.,1./ratio)
        else:show_angle("Side")
    elif focus=="Tail":
        var a=actor.pose[24]*rig.tail[0]
        var b=actor.pose[28]*rig.tail[3]
        goal=actor.pose[25]*rig.tail[2] if rig.caudal.kind!="curl" else a.lerp(b,.58)
        var sweep=rig.caudal.length if not rig.caudal.stub else .0
        vertical=maxf(maxf(2.152,absf(b.y-a.y)*1.397+.711),maxf(2.931,sweep*1.369+.411)/ratio)
        if sweep>2.49:goal=goal.lerp(a.lerp(b,.58),.832)
    elif focus=="Top":vertical=maxf(span.z*1.21/ratio,span.x*1.516)
    elif focus in ["Front","Back"]:vertical=maxf(span.y*1.73,span.x*1.44/ratio)
    if flight_surfaces and focus in ["Whole","Side"] and pitch>.43:
        goal.z-=span.z*.081*absf(cos(yaw))*smoothstep(.43,.987,pitch)
        vertical=maxf(vertical,span.z*(.91+.322*absf(sin(pitch))))
    if lineage_lens:
        # Leave the feet and chin clear of the two transport bars.
        vertical*=1.121 if focus in ["Whole","Side","Front","Back"] else 1.065
        goal.y-=.042*vertical
    if actor.juvenile>.0:
        if focus=="Head":vertical*=1.+.167*actor.juvenile
        if focus=="Tail":goal.z*=1.-.057*actor.juvenile
    if growth_ratio<1.:goal*=growth_ratio
    if (actor.glide or actor.swimming) and focus!="Foot":
        goal.y+=.39
        vertical*=1.047
    goal+=pan
    var new_distance=maxf(1.12,vertical*1.866/zoom)
    var k=1. if stopped or initial or Wild.settings.reduce_motion or dragging!="" else (1-exp(-18*time))
    if (dragging!="" and dragging not in ["pan","orbit"]) or drag_type or direct.waiting:k=0.
    center=center.lerp(goal,k)
    distance=lerpf(distance,new_distance,k)
    if k>0 and (center.distance_to(goal)>.002 or absf(distance-new_distance)>.002):dirty=true
    initial=false
    var dir=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
    camera.position=center+dir*distance
    camera.position.y=maxf(.062,camera.position.y)
    camera.look_at(center)
    key_light.look_at(Vector3(-sin(yaw-.776),(-.443 if lamp==4 else -.721 if lamp==3 else -1.196),-cos(yaw-.776)))
    rim.look_at(Vector3(sin(yaw-.473),-.579,cos(yaw-.473)))
    bounce.look_at(Vector3(-sin(yaw+1.123),-.133,-cos(yaw+1.123)))

func mapped(p:Vector3)->Vector2:
    return camera.unproject_position(actor.transform*p)*size/Vector2(viewport3.size)

func rig_point(p:Vector3,bind:Vector3)->Vector2:
    return mapped(actor.bound(p,bind))

func zoom_by(delta:float):
    zoom=clampf(zoom*exp(delta),.398,4.61)
    dirty=true


func update_handles(page:String,show:bool,spine:bool,pick:int,bone:int,paint:bool):
    if selected!=pick or limb_page!="Joints":joint_frame=[]
    edit_page=page
    handles=show
    spinal=spine
    selected=pick
    node=bone
    painting=paint
    overlay.queue_redraw()
    dirty=true

func draw_handles():
    pins.clear()
    gizmos.clear()
    if not actor or not actor.r:return
    var rig=actor.r
    if row_tool:
        row_tool.draw(self)
        return
    if edit_page=="Anatomy" and handles:
        if joint_mode:
            joint_pins(rig)
        elif spinal:
            spine_pins(rig)
        else:
            morph.landmarks(self,section)
    if edit_page=="Details" and handles and model.decorations.size() and not drag_type:
        if sculpting:Shaping.pins(self,rig)
        var i=0
        for pair in rig.mounts:
            if sculpting:break
            if i>=model.decorations.size():break
            var mark=model.decorations[i]
            for j in pair.size():
                if limb_page in ["Joints","Tip"]:
                    if i!=selected or limb_page=="Tip":continue
                    if focus=="Attachment" and j!=mini(focus_side,pair.size()-1):continue
                var t:Transform3D=pair[j]
                var bind=rig.anchors[i][j]
                var p=rig_point(t.origin+t.basis.y*(float(mark.get("offset",0))+.021),bind)
                var view=(camera.position-t.origin).normalized()
                if t.basis.y.dot(view)<-.42 and i!=selected:continue
                if i!=selected and (dragging!="" or p.distance_to(cursor)>93.):continue
                pins.append({"point":p,"type":"detail","index":i,"flip":j>0,"label":"","on":i==selected})
            i+=1
        if limb_page=="Joints":LimbHandles.pins(self,rig)
    var hot=nearest_pin(cursor)
    for pin in pins:
        var p:Vector2=pin.point
        var active:bool=pin.on or pin==hot
        var radius=8. if pin.type=="detail" else (10.8 if pin.type=="rib" else 14.)
        if pin.type=="spine" and model.spine.size()>6:radius=11.75
        var color=KIT.GOLD if active else KIT.IVORY
        overlay.draw_circle(p,radius+3,Color("0a111abd"),true,-1,true)
        overlay.draw_circle(p,radius,color if active else Color("0d1c21b3"),true,-1,true)
        overlay.draw_circle(p,radius,color,false,1.6,true)
        if pin.label!="":
            if pin.type in ["spine","joint","fit_joint"] or (pin.type=="shape" and pin.mode=="bend"):
                overlay.draw_string(KIT.BOLD,p+Vector2(-12,5),pin.label,HORIZONTAL_ALIGNMENT_CENTER,24,14,KIT.INK if active else KIT.IVORY)
            else:
                var tint=KIT.INK if active else KIT.IVORY
                var directions=[pin.axis]
                if pin.get("other",""):directions.append(Vector2.UP)
                for d in directions:
                    overlay.draw_line(p-d*7,p+d*7,tint,1.51,true)
                    for end in [-1,1]:
                        for k in [-1,1]:
                            overlay.draw_line(p+d*7*end,p+d*3*end+k*d.orthogonal()*3.38,tint,1.61,true)
    if dragging not in ["","pull"] and cursor.x>=0. and grip.get("tip",""):
        annotation(cursor+Vector2(0,10),grip.tip)
    elif not dragging and hot.get("tip",""):
        annotation(hot.point,hot.tip)
    if edit_page=="Details" and tweak and not drag_type and selected>=0 and selected<model.decorations.size():
        draw_tools()
    if drag_type and not drop_data.is_empty():
        for m in ([1,-1] if preview_mirror else [1]):
            var at=drop_data
            var zone=Parts.paired_zone(at.zone,m<0)
            var a=rig.point_on(zone,at.u,at.angle*m)
            var pos=rig_point(a,rig.binding(zone,at.u,at.angle*m))
            if at.get("site") and is_instance_valid(fitting) and fitting.r:
                var q=fitting.r
                var i=drop_index
                var j=int(m<0)
                if i>=0 and i<q.mounts.size() and q.mounts[i].size()>j:
                    pos=mapped(fitting.bound(q.mounts[i][j].origin,q.anchors[i][j]))
            if m==1 or pos.distance_to(cursor)>22.:
                overlay.draw_circle(pos,10.,Color("10191cbe"),false,4,true)
                overlay.draw_circle(pos,10.,KIT.GOLD if m==1 else KIT.GREEN,false,2,true)
                overlay.draw_circle(pos,2.7,KIT.IVORY,true,-1,true)
    if target_organ.has("pose"):
        var spot=mapped(target_organ.pose)
        overlay.draw_circle(cursor,12.,KIT.GREEN,false,2.4,true)
        overlay.draw_circle(cursor,3.,KIT.IVORY,true,-1,true)
        overlay.draw_circle(spot,2.,KIT.GREEN,true,-1,true)
    if pulling or direct.waiting or grip.has("organ"):direct.draw(self)
    if sizes.busy() and not cancelled_size and not editing and Time.get_ticks_msec()-size_since>224:
        var p=Vector2(size.x*.5,44)
        overlay.draw_rect(Rect2(p-Vector2(89,17),Vector2(178,34)),Color("0c161ceb"))
        overlay.draw_string(KIT.BOLD,p+Vector2(-87,5),"Fitting anatomy",HORIZONTAL_ALIGNMENT_CENTER,174,14,KIT.GOLD)
    if modeling:clay.draw(self)
    if painting and cursor.x>=0:
        var radius=maxf(3,brush.size*size.y/maxf(.12,distance*.536))
        overlay.draw_circle(cursor,radius,Color(0,0,0,.47),false,3,true)
        overlay.draw_circle(cursor,radius,KIT.IVORY if brush.brush=="erase" else Color(brush.ink),false,1.51,true)
        overlay.draw_circle(cursor,1.7,KIT.IVORY)

# Build a picking surface from the posed vertices. It stays fixed as a brush
# is dragged. Details use their actual triangles instead of the nearest pin.
func build_collision(kind:String):
    resolve_surface()
    var a=actor.sculpt.data
    var idx:PackedInt32Array=a.indices
    var p:PackedVector3Array=a.verts
    var joints:PackedInt32Array=a.bones
    var amounts:PackedFloat32Array=a.weights
    var verts=PackedVector3Array()
    var ranges=[]
    var source=actor.sculpt.surfaces.duplicate()
    if kind in ["details","stack","inspect"]:
        var omit=Design.Grafts.subtree(model.decorations,grip.index) if kind=="stack" and dragging=="detail" else {}
        for handle in actor.sculpt.handles:
            if omit.has(handle.index):continue
            source.append({"first":handle.begin,"triangles":handle.end-handle.begin,"handle":handle})
    for s in source:
        if kind=="ink" and s.part>6:continue
        if kind=="layout" and s.part>12:continue
        var begin=int(s.first)
        var end=begin+int(s.triangles)
        var start=verts.size()
        var map={}
        for k in range(begin,end):
            var id=idx[k]
            if not map.has(id):
                var pt=p[id]
                var i0=joints[id*4]
                var i1=joints[id*4+1]
                map[id]=(actor.pose[i0]*pt).lerp(actor.pose[i1]*pt,amounts[id*4+1])
            verts.append(map[id])
        ranges.append({"start":start,"end":verts.size(),"relative":begin-start,
            "handle":s.get("handle",{}),"part":s.get("part",-1),"organ":s.get("organ",{})})
    var surface=TriangleMesh.new()
    surface.create_from_faces(verts)
    hit_cache[kind]={"mesh":surface,"faces":verts,"ranges":ranges,"data":a,"carriers":actor.r.carriers}

func hit(p:Vector2,kind:String="mount")->Dictionary:
    if p.x<0 or p.y<0 or p.x>=size.x or p.y>=size.y:return {}
    if not hit_cache.has(kind):build_collision(kind)
    var h=hit_cache[kind]
    var pt=p*Vector2(viewport3.size)/size
    var result=h.mesh.intersect_ray(camera.project_ray_origin(pt)-actor.position,camera.project_ray_normal(pt))
    if result.is_empty():return {}
    var tri=int(result.face_index)*3
    var group:Dictionary
    for section in h.ranges:
        if tri<section.end:group=section;break
    if group.is_empty():return {}
    if kind in ["details","inspect"] and not group.handle.is_empty():return {"detail":group.handle}
    var data=h.data
    var points:PackedVector3Array=h.faces
    var w=Geometry3D.get_triangle_barycentric_coords(result.position,points[tri],points[tri+1],points[tri+2])
    if group.organ and kind=="stack":
        return Design.Grafts.native_hit(group.organ,group.organ.leg,tri+group.relative,data,w,actor.r)
    if not group.handle.is_empty():
        var mark=group.handle
        var carrier=h.carriers[mark.index][int(mark.flip)]
        # Carriers belong to the initial posed mesh. The decoration list can
        # be reordered once during this drag to accept a later parent.
        var current=grip.get("remap",{}).get(mark.index,mark.index)
        var sample=Design.Grafts.hit(carrier,mark,tri+group.relative,data,w,model.decorations[current])
        sample.site.parent=current
        return sample
    var tex=Vector3.ZERO
    for j in 3:
        var offset=4*data.indices[tri+j+group.relative]
        var atlas:PackedFloat32Array=data.atlas
        tex+=w[j]*Vector3(atlas[offset],atlas[offset+1],atlas[offset+2])
    var a=atan2(tex.y,tex.z)
    if kind=="ink":return {"uv":Vector2(tex.x,a/TAU+.5),"surface":group.part}
    if kind in ["pull","inspect"]:
        var rest=Vector3.ZERO
        for j in 3:rest+=w[j]*data.verts[data.indices[tri+j+group.relative]]
        var part_id=int(group.part)
        var organ=group.organ.get("surface","")
        var landmark={"pose":result.position,"rest":rest,"fitting":organ,"angle":a,"zone":"head","u":.45}
        if part_id>=7 and part_id<=12:
            landmark.zone="foot"+str(part_id-7)
            landmark.u=.99
        elif part_id>0 and part_id<7:
            landmark.zone="leg"+str(part_id-1)
            landmark.u=clampf(tex.x,.02,.94)
        elif part_id==0:
            var pull_z="tail" if tex.x<.299 else "head" if tex.x>.795 else "neck" if tex.x>.705 else "body"
            var limits={"tail":[.02,.279],"body":[.299,.406],"neck":[.705,.09],"head":[.795,.205]}[pull_z]
            landmark.zone=pull_z
            landmark.u=clampf((tex.x-limits[0])/limits[1],.012,.983)
        return landmark
    if group.part>=13:return {}
    if group.part>6:
        var leg=int(group.part)-7
        var bone=int(18+leg)
        var t=actor.r.paw_transform(leg)
        var local=t.affine_inverse()*(actor.pose[bone].affine_inverse()*result.position)
        var side=1. if t.basis.determinant()>0 else -1.
        return {"zone":"foot"+str(leg),"u":clampf((local.z+.148)/.51,.001,.999),"angle":atan2(local.x*side,local.y-.121)}
    if group.part>0:
        return {"zone":"leg"+str(group.part-1),"u":clampf(tex.x,.02,.945),"angle":a}
    var zone="tail" if tex.x<.299 else "head" if tex.x>.795 else "neck" if tex.x>.705 else "body"
    var u=(tex.x-.299)/.406
    if zone=="tail":u=1.-(1.-tex.x/.299)/.931
    elif zone=="head":u=(tex.x-.795)/.205
    elif zone=="neck":u=(tex.x-.705)/.09
    return {"zone":zone,"u":clampf(u,.02,.98),"angle":a}

func start_stroke(p:Vector2)->bool:
    var part=hit(p,"ink")
    if part.is_empty():return false
    remaining=Design.LIMIT_COORDS
    for m in model.marks:remaining-=m.points.size()
    if model.marks.size()>=Design.LIMIT_MARKS or remaining<2:
        failure.emit("The coat is full. Undo a stroke or clear the markings.")
        return false
    start_edit.emit("paint",-1)
    var item=brush.duplicate()
    active_layer=part.surface
    item.surface=active_layer
    item.points=[]
    model.marks.append(item)
    if not actor.canvas:actor.canvas=Coat.new()
    actor.canvas.begin(item,part.uv)
    remaining-=2
    dirty=true
    return true

func prepare(p:Vector2):
    held=stopped
    stopped=true
    spin=false
    drag_start=p
    last=p
    dirty=true

func begin(p:Vector2,btn:MouseButton,pan_action:bool,force_orbit:bool):
    prepare(p)
    button=btn
    if pan_action:dragging="pan";return
    if not force_orbit:
        if adjusting() or pending:resolve_surface()
        if row_tool and row_tool.begin(self,p):return
        if pulling and direct.begin(self,p):return
        if modeling and clay.begin(self,p):return
        if painting and start_stroke(p):dragging="ink";return
        var target=nearest_pin(p)
        for icon in gizmos:
            if p.distance_to(icon.point)<17:target=icon;break
        if target.is_empty() and not sculpting and edit_page=="Details" and limb_page not in ["Tip","Joints"] and not model.decorations.is_empty():
            var object=hit(p,"details")
            if object.has("detail"):target={"type":"detail","index":object.detail.index,"flip":object.detail.flip}
        if not target.is_empty():
            grip=target.duplicate()
            dragging=target.type
            if dragging=="tune":
                grip.data=model.decorations[grip.index].duplicate()
            elif dragging=="shape":Shaping.begin(self)
            elif dragging=="fit_joint":
                LimbHandles.begin(self)
            elif dragging=="joint":
                grip.data=Parts.Joints.limb(model,grip.index>>2).duplicate()
                grip.depth=-camera.to_local(actor.transform*grip.posed).z
                grip.per_pixel=2.*grip.depth*tan(deg_to_rad(camera.fov*.5))/size.y
            elif dragging in ["spine","rib"]:
                grip.rib=model.spine[grip.index].duplicate()
                var depth=-camera.to_local(actor.transform*grip.posed).z
                grip.per_pixel=2.*depth*tan(deg_to_rad(camera.fov*.5))/size.y
            elif dragging=="morph":
                grip.initial={}
                inspect_bite=grip.key in ["jawOpen","fangLength"]
                for k in [grip.key,grip.other]:
                    if k:grip.initial[k]=model.form[k] if model.form.has(k) else model[k]
            else:build_collision("stack")
            start_edit.emit(dragging,grip.index)
            return
        if target.is_empty() and edit_page=="Details" and not sculpting and limb_page not in ["Tip","Joints"]:
            # Eyes and ears slide over the skull, or come off altogether.
            var id=Body.locate(direct.locate(self,p))
            if id in ["eyes","ears"]:
                direct.mode="move"
                if direct.begin(self,p):
                    grip.organ=id
                    grip.tip=""
                    grip.area=direct.locate(self,p)
                    return
    dragging="orbit"

func move(p:Vector2):
    cursor=p
    overlay.queue_redraw()
    if dragging=="":
        mouse_default_cursor_shape=Control.CURSOR_DRAG if nearest_pin(p).is_empty() else Control.CURSOR_POINTING_HAND
        for icon in gizmos:
            if p.distance_to(icon.point)<17:mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;break
        return
    var delta=p-last
    var dx=p.x-drag_start.x
    var dy=p.y-drag_start.y
    last=p
    dirty=true
    match dragging:
        "part_row":row_tool.move(self,p)
        "clay":clay.stroke(self,p)
        "pull":
            direct.move(self,p)
            if grip.has("organ"):
                grip.off=leaving(p)
                grip.tip="Release to remove the "+grip.organ if grip.off else ""
        "orbit":
            yaw=wrapf(yaw-delta.x*5.1/maxf(434.,size.x),-PI,PI)
            pitch=clampf(pitch+delta.y*3.317/maxf(441.,size.x),-.136,1.551)
        "pan":
            pan+=(camera.basis.y*delta.y-camera.basis.x*delta.x)*distance*.536/size.y
            pan=pan.limit_length(5.1)
        "ink":
            var part=hit(p,"ink")
            if part.is_empty() or part.surface!=active_layer or remaining<2:return
            actor.canvas.add(part.uv)
            remaining-=2
        "detail":
            if Vector2(dx,dy).length()<4:return
            var at=hit(p,"stack")
            grip.off=at.is_empty() and leaving(p)
            grip.tip="Release to remove" if grip.off else ""
            if at.is_empty():return
            grip.last=p
            if grip.get("flip",false):
                at.angle*=-1
                at.zone=Parts.paired_zone(at.zone,true)
                Design.Grafts.mirror(at)
            moved_detail.emit(at)
        "tune":
            var change=Vector2(dx,dy)
            var key=grip.key
            var value=grip.data[key]
            if key=="size":
                value*=exp(clampf(change.dot(grip.vector)*.011,-3.,3.))
            elif key=="twist":
                var start=(drag_start-grip.base)
                var now=(p-grip.base)
                var d=start.angle_to(now)
                value=wrapf(value+d*grip.sign,-PI,PI)
            else:
                value+=change.dot(grip.vector)*.018*grip.sign
            controlled.emit("d_"+key,value)
        "shape":Shaping.move(self,dx,dy)
        "fit_joint":
            LimbHandles.move(self,dx,dy)
        "joint":
            var pair=grip.index>>2
            var j=grip.index%4
            var at=actor.r.legs[grip.leg]
            var planar=(camera.basis.x*dx-camera.basis.y*dy)*grip.per_pixel
            var along=planar.z
            var lateral=planar.x*at.side
            var up=planar.y
            var saved=grip.data
            var height=maxf(.116,at.hip.y-at.foot.y)
            if j==0:
                controlled.emit("j_mount",saved.mount+along/(2.*actor.r.half))
                controlled.emit("j_seat",saved.seat+up/maxf(.12,at.h*1.526))
                controlled.emit("j_rootSpan",saved.rootSpan+lateral/maxf(.12,actor.r.width*.719))
            elif j==1:
                controlled.emit("j_bend",saved.bend+along)
                controlled.emit("j_lift",saved.lift+up/height)
                controlled.emit("j_bow",saved.bow+lateral)
            elif j==2:
                controlled.emit("j_heel",saved.heel+along)
                controlled.emit("j_ankle",saved.ankle+up/height)
                controlled.emit("j_heelSpan",saved.heelSpan+lateral)
            else:
                controlled.emit("j_reach",saved.reach+along)
                controlled.emit("j_base",saved.base+lateral)
                if at.hand:controlled.emit("j_palm",saved.palm-up/maxf(.16,at.hip.y))
        "rib":
            var delta_r=Vector2(dx,dy).dot(grip.axis)/grip.extent
            controlled.emit(grip.key,grip.rib[grip.key]*(1.+delta_r))
        "spine":
            var planar=(camera.basis.x*dx-camera.basis.y*dy)*grip.per_pixel
            controlled.emit("lift",grip.rib.lift+planar.y)
            if grip.index>0 and grip.index<model.spine.size()-1:
                controlled.emit("station",grip.rib.station+planar.z/(2.*actor.r.half))
        "morph":
            var caption=""
            for k in grip.initial:
                var limits=Wild.book.limits[k]
                var direction=grip.axis if k==grip.key else Vector2.UP
                var amount=Vector2(dx,dy).dot(direction)/grip.scale
                var value=clampf(grip.initial[k]+amount*(limits[2]-limits[1]),limits[1],limits[2])
                controlled.emit(k,value)
                if caption:caption+="    "
                var label="Wingspan" if k=="backSize" and model.form.back=="wings" else limits[0]
                caption+=label+"  "+("%d°"%roundi(rad_to_deg(value)) if k in ["earTilt","eyeCant","wingSweep"] else "%.2f"%value)
            grip.tip=caption

# Past the silhouette by a clear margin, so a small slip never deletes.
func leaving(p:Vector2)->bool:
    if p.distance_to(drag_start)<48.:return false
    for q in [Vector2.ZERO,Vector2(34,0),Vector2(-34,0),Vector2(0,34),Vector2(0,-34),Vector2(24,24),Vector2(-24,24),Vector2(24,-24),Vector2(-24,-24)]:
        if hit(p+q,"stack" if dragging=="detail" else "pull"):return false
    return true

func hold_pose():
    if holding:return
    holding=true
    carry_held=stopped
    stopped=true
    spin=false
    hit_cache.erase("inspect")

func release_hold():
    if not holding:return
    holding=false
    stopped=carry_held
    target_organ={}
    hit_cache.erase("inspect")
    overlay.queue_redraw()

func finish():
    if dragging=="":return
    var clicked={}
    if edit_page=="Details" and button==MOUSE_BUTTON_LEFT and not row_tool and not sculpting:
        if dragging=="orbit" and last.distance_to(drag_start)<4.:
            hit_cache.erase("pull")
            clicked=direct.locate(self,last)
        elif dragging=="pull" and grip.has("organ"):
            if not direct.moved:clicked=grip.area
            elif grip.get("off",false):
                for k in direct.driver.initial:
                    if model.has(k):model[k]=direct.driver.initial[k].duplicate(true) if direct.driver.initial[k] is Array or direct.driver.initial[k] is Dictionary else direct.driver.initial[k]
                organ_removed.emit(grip.organ)
        elif dragging=="detail" and grip.get("off",false):part_removed.emit()
    if dragging=="pull":direct.finish(self)
    if dragging=="clay":clay.finish(self)
    if dragging=="ink":
        actor.g.marks=model.marks.duplicate(true)
        actor.canvas.finish(model.marks)
        actor.apply_paint()
        active_layer=-1
    if dragging=="part_row" and row_tool:row_tool.finish(self)
    var is_edit=dragging not in ["orbit","pan","part_row"]
    dragging=""
    inspect_bite=false
    stopped=held
    grip={}
    dirty=true
    if is_edit:
        hit_cache={}
        ended.emit()
    if clicked:organ_picked.emit(clicked)

# Double-click on the current pose, including a custom fitting. Regenerate
# the ray data each time since the animal could be in a different stride.
func select_at(p:Vector2):
    if dragging:finish()
    if edit_page in ["Anatomy","Details","Traits"]:
        hit_cache.erase("inspect")
        var area=hit(p,"inspect")
        hit_cache.erase("inspect")
        if area:
            open_region.emit(area)
            return
    show_angle("Whole")

func _gui_input(event:InputEvent):
    if not actor:return
    if event is InputEventMouseButton:
        if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
            var turn=1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.
            var over=selected_under(event.position)
            if over:part_resized.emit(over,turn*maxf(.2,event.factor))
            else:zoom_by(turn*.116*event.factor)
        elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
            if event.pressed:
                if not row_tool and event.double_click and event.button_index==MOUSE_BUTTON_LEFT and not painting and not modeling and not pulling:
                    select_at(event.position)
                else:
                    begin(event.position,event.button_index,event.shift_pressed or event.button_index!=MOUSE_BUTTON_LEFT,event.alt_pressed)
            elif event.button_index==button:finish()
        accept_event()
    elif event is InputEventMouseMotion:move(event.position)
    elif event is InputEventMagnifyGesture:
        zoom_by(log(maxf(.25,event.factor)))
        accept_event()
    elif event is InputEventPanGesture:
        yaw=wrapf(yaw-event.delta.x*.036,-PI,PI)
        pitch=clampf(pitch+event.delta.y*.026,-.136,1.551)
        dirty=true
        accept_event()

var organ_selected=""
func selected_under(p:Vector2)->Dictionary:
    if edit_page!="Details" or dragging or sculpting or limb_page in ["Joints","Tip"]:return {}
    if selected>=0:
        var pin=nearest_pin(p)
        if pin.get("type","")=="detail" and pin.index==selected:return {"detail":{"index":selected}}
        hit_cache.erase("details")
        var area=hit(p,"details")
        return area if area.has("detail") and area.detail.index==selected else {}
    if organ_selected:
        hit_cache.erase("pull")
        var area=direct.locate(self,p)
        if Body.locate(area)==organ_selected:return area
    return {}

func hide_preview():
    if fitting:fitting.visible=false
    if drop_data:
        drop_data={}
        overlay.queue_redraw()

func drag_preview(kind:String,location:Vector2,mirrored:bool,assembly:Array=[]):
    if drag_type.is_empty():
        held=stopped
        stopped=true
        spin=false
        drag_type=kind
        held_parts=assembly
        preview_mirror=assembly[0].mirrored if assembly else mirrored
        drop_index=model.decorations.size()
        fitting=Beast.new()
        fitting.visible=false
        scene.add_child(fitting)
    var at=hit(location,"stack")
    cursor=location
    if drop_data!=at:
        drop_data=at
        fit_pending=true
        dirty=true
    overlay.queue_redraw()

func show_fitting():
    fit_pending=false
    if not fitting:return
    fitting.visible=not drop_data.is_empty()
    if not fitting.visible:return
    # Build only the held appendage. Never modify the design or its history
    # until the button has actually been released over a valid surface.
    var items=[]
    if held_parts:
        items=preload("res://simulation/crafted.gd").placement(model,held_parts,drop_data)
        if not items:
            fitting.visible=false
            return
    else:
        var d=Design.ornament(drag_type,preview_mirror,drop_index)
        d.merge(drop_data,true)
        items=[d]
    var g=model.duplicate()
    g.marks=[]
    g.decorations=model.decorations+items
    fitting.install(Sculpt.new().run(g,1,true,false,items.size()))
    for name in ["walking","run","phase","glance","nod","bite","call_amt","glide","air"]:
        fitting.set(name,actor.get(name))
    fitting.transform=actor.transform
    fitting.animate(t)

func end_preview():
    if drag_type.is_empty():return
    if is_instance_valid(fitting):
        fitting.visible=false
        fitting.queue_free()
    fitting=null
    drop_data={}
    held_parts=[]
    drag_type=""
    stopped=held
    dirty=true
    fit_pending=false
    overlay.queue_redraw()

func _exit_tree():
    if direct.job.busy():direct.job.reset()
    if sizes.busy():sizes.reset()

func _notification(what:int):
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not dragging.is_empty():finish()

func picture()->String:
    if DisplayServer.get_name()=="headless":return ""
    var img=viewport3.get_texture().get_image()
    if not img:return ""
    img.resize(268,maxi(70,roundi(268.*img.get_height()/img.get_width())),Image.INTERPOLATE_LANCZOS)
    return "RIFF_"+Marshalls.raw_to_base64(img.save_webp_to_buffer(true,.811))


func paint_style_change():
    # Keep the isolated in-progress sculpt in sync with palette-only edits.
    if adjusting():rebuild(model,editing)
    actor.Markings.store(actor.g,model.get("markings",{}))
    actor.g.patternScale=model.patternScale
    actor.g.furLength=model.furLength
    actor.g.form.motif=model.form.motif
    actor.paint_style()
    dirty=true

func joint_pins(rig):
    # Each ring is anchored to the posed bone. Editing writes the neutral
    # pose, keeping a running or suspended creature fully adjustable.
    var side=1 if sin(yaw)>0 else 0
    for k in range(rig.legs.size()>>1):
        var index=k*2+side
        var l=rig.legs[index]
        if l.off:continue
        var points=[actor.pose[6+index]*l.hip,actor.pose[6+index]*l.knee,
            actor.pose[32+index]*l.heel,actor.pose[18+index]*l.foot]
        var previous=mapped(points[0])
        for j in 4:
            var p=mapped(points[j])
            if j:
                overlay.draw_line(previous,p,Color("031214a3"),4.2,true)
                overlay.draw_dashed_line(previous,p,KIT.GOLD if active_pair==k else Color("f8edc993"),1.7,5,true)
            pins.append({"point":p,"type":"joint","leg":index,"index":k*4+j,
                "posed":points[j],"label":str(j+1),"on":active_pair==k and j==active_joint})
            previous=p

func draw_tools():
    var main={}
    var nearest=INF
    var mark=model.decorations[selected]
    for pin in pins:
        if not pin.on or pin.type!="detail":continue
        var j=int(pin.flip)
        var distance_to_eye=(camera.position-actor.r.mounts[selected][j].origin).length()
        if distance_to_eye<nearest:
            main=pin
            nearest=distance_to_eye
    if not main:return
    var color=Color("ebe1cdb6")
    var faint=Color("040f16a1")
    var shade=Color("0b181bdf")
    var tone=KIT.GOLD
    var legible=KIT.IVORY
    var p:Vector2=main.point
    if not Rect2(Vector2.ZERO,size).has_point(p):return
    var radius=62.
    var snapped=p.clamp(Vector2(86,104),size-Vector2(86,165))
    if snapped.distance_to(p)>1. and dragging!="tune":
        if snapped.distance_to(p)>21.:
            overlay.draw_dashed_line(snapped,p,faint,3.,6.)
            overlay.draw_dashed_line(snapped,p,KIT.GOLD,1.25,6.)
            overlay.draw_circle(snapped,6.5,shade,true,-1,true)
            overlay.draw_circle(snapped,4.5,KIT.GOLD,true,-1,true)
            var surrogate=main.duplicate()
            surrogate.point=snapped
            pins.append(surrogate)
        p=snapped
    if dragging=="tune":p=grip.base
    overlay.draw_arc(p,radius-.5,-PI,PI,64,faint,3.5,true)
    overlay.draw_arc(p,radius,-PI,PI,64,color,1.33,true)
    var scale_dir=Vector2(1,-1).normalized()
    var sign_v=-1. if main.flip else 1.
    var wobble=.0
    if dragging=="tune" and grip.key=="twist":wobble=wrapf(mark.twist-grip.data.twist,-PI,PI)*sign_v
    var drag_label=""
    for entry in [["size","Size","expand",scale_dir,1.],["twist","Rotate","spin",Vector2.LEFT.rotated(wobble),sign_v],["tilt","Tilt","orbit",Vector2.DOWN,-1.],["roll","Roll","switch",Vector2.RIGHT,sign_v]]:
        var at=p+entry[3]*radius
        var current=dragging=="tune" and grip.key==entry[0]
        var on=current or (dragging=="" and at.distance_to(cursor)<17)
        var tint=tone if on else legible
        if on:drag_label=entry[1]+"   "+("%.2f×"%mark.size if entry[0]=="size" else "%d°"%roundi(rad_to_deg(mark[entry[0]])))
        var icon=Wild.icon(entry[2])
        overlay.draw_circle(at,16.8,faint,true,-1,true)
        overlay.draw_circle(at,14.8,shade,true,-1,true)
        overlay.draw_circle(at,14.8,tint,false,1.48,true)
        if icon:overlay.draw_texture_rect(icon,Rect2(at-Vector2(8.5,8.5),Vector2(17,17)),false,tint)
        gizmos.append({"type":"tune","index":selected,"base":p,"point":at,"vector":entry[3],"sign":entry[4],"key":entry[0]})
    if drag_label:
        var label_pos=(p-Vector2(64,109)).clamp(Vector2(8,8),size-Vector2(136,42))
        overlay.draw_style_box(KIT.box(shade,Color("d9ba7864"),6),Rect2(label_pos,Vector2(128,30)))
        overlay.draw_string(KIT.BOLD,label_pos+Vector2(0,20),drag_label,HORIZONTAL_ALIGNMENT_CENTER,128,14,KIT.GOLD)

func nearest_pin(p:Vector2)->Dictionary:
    var target={}
    var best=18.001
    for pin in pins:
        var d=p.distance_to(pin.point)
        if d<best:
            target=pin
            best=d
    return target

func annotation(p:Vector2,caption:String):
    var width=KIT.BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+22
    var at=Vector2(clampf(p.x-width*.5,7.,maxf(8.,size.x-width-7)),p.y-53)
    if at.y<66.:at.y=p.y+28
    var rect=Rect2(at,Vector2(width,30))
    overlay.draw_rect(rect,Color("0a161af5"))
    overlay.draw_rect(rect,Color("eabd7559"),false,1.2)
    overlay.draw_string(KIT.BOLD,at+Vector2(0,20.5),caption,HORIZONTAL_ALIGNMENT_CENTER,width,14,KIT.GOLD)

func spine_pins(rig):
    var nodes=model.spine
    var previous=Vector2.ZERO
    for i in nodes.size():
        var u=nodes[i].station
        var q=rig.section(u)
        var posed=actor.bound(Vector3(0,q.y,q.z),rig.binding("body",u))
        var pos=mapped(posed)
        if i>0:
            overlay.draw_line(previous,pos,Color("0d1419dd"),4,true)
            overlay.draw_dashed_line(previous,pos,KIT.IVORY,1.72,6,true)
        previous=pos
        var caption=Wild.book.boneNames[roundi(u*4.)]
        pins.append({"point":pos,"posed":posed,"type":"spine","index":i,"label":str(i+1),"on":node==i,"tip":caption})
    if node>=nodes.size():return
    var u=nodes[node].station
    var origin=pins[node].point
    var bind=rig.binding("body",u)
    var arc=PackedVector2Array()
    for j in 57:arc.append(rig_point(rig.point_on("body",u,j*TAU/56.),bind))
    overlay.draw_polyline(arc,Color("0f1819b0"),4,true)
    overlay.draw_polyline(arc,Color("ffdc9add"),1.55,true)
    for j in [0,2,1,3]:
        var at=arc[j*14]
        var dir=at-origin
        var length=dir.length()
        if length<27.:continue
        var next=nearest_pin(at)
        if next and at.distance_to(next.point)<18:continue
        var key="width" if j%2 else "ribHeight"
        pins.append({"point":at,"posed":pins[node].posed,"type":"rib","index":node,"label":"<>",
            "axis":dir/length,"extent":length,"on":true,"key":key,"tip":Design.Spine.LIMITS[key][0]})
