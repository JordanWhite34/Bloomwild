extends Node
const View=preload("res://ui/specimen.gd")
const Colossus=preload("res://actors/colossus.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Plans=preload("res://simulation/founders.gd")
const Design=Plans.Design
const Frames=Plans.Plans
const FACINGS={"trail":[-2.674,.184,.961],"profile":[-1.418,.094,.591],"haunch":[-2.843,.327,.664],"side":[-1.569,.163,1.16],"back":[-2.433,.148,.984],"head":[-.803,.182,.642],"above":[-2.443,.551,.616],"feet":[-2.135,.133,.39],"front":[.443,.201,.87],"epic":[.097,.087,1.536],"roar":[-.524,.123,.709],"snarl":[.337,-.014,1.478],"roarface":[-.127,.073,.731],"frontleg":[-1.046,.133,.39],"three":[-1.249,.18,.921]}
const CLOSE={"gaze":[-.861,.123,.104],"side":[-1.51,.086,.71],"eye":[-.899,.136,.256]}
var view:View
var args=OS.get_cmdline_user_args()
var stamp:int
var i=0
var f_time=1.82

func times(g:Dictionary, label:String):
    var q=Time.get_ticks_usec()
    var data=Sculpt.new().run(g)
    var cost=(Time.get_ticks_usec()-q)*.001
    print("Building %-10s    %d vertices, %d tris, %.3f ms"%[label,data.verts,data.polys,cost])
    return data

func beast(armor:bool=false,head="drake")->Dictionary:
    var g=Design.clean(Wild.book.base)
    g.form.merge({"length":1.18,"bulk":1.203,"height":1.321,"head":.99,"tailSize":.943,"crown":"frills","back":"plates" if armor else "smooth","motif":"plain"},true)
    g.merge({"cranium":head,"posture":"brute","coatType":"hide","neck":1.077,"eyes":.627,"skullWidth":1.002,"earType":"none",
        "shoulder":1.126,"haunch":1.157,"limb":1.173,"forearm":1.121,"thigh":1.103,"pawSize":1.014,"legAngle":1.184,
        "crownSize":1.079,"gait":"lumber","tailArc":-.526,"tailCurl":-.386,"fanSize":.0,"quills":.739,"maneDensity":.94,"backSize":1.03,
        "iris":"#785435","profile":-.014,"browSpace":.022,"hock":1.194,"clawSize":.918,
        "nose":"nares","whiskers":.094,"brow":1.137,"throat":1.135,"frontLength":1.147,"backLength":1.038,"stance":1.144,
        "lipSize":.958,"jaw":1.149,"tailBase":.893,"tailSway":.894},true)
    Wild.style(g,["#615344","#856f51","#895748"])
    g.joints=Design.Parts.Joints.clean([{"reach":-.137,"bend":.08,"paw":1.058,"sole":"rake","digits":3,"tendon":1.24,"jointScale":1.085,"bow":.04,"ankle":.036},
        {"reach":.019,"bend":.062,"paw":1.113,"sole":"paw","digits":3,"tendon":1.271,"jointScale":1.103,"bow":.029,"ankle":.014,"muscle":1.053}])
    return Design.clean(g)

func prepare():
    view=View.new()
    add_child(view)
    view.setup()
    view.transparent_bg=false
    var env=view.world.environment
    env.background_color=Color("5c6262")
    env.ambient_light_energy=.375
    env.ambient_light_color=Color("baccda")
    env.tonemap_exposure=.964
    env.ssao_enabled=true
    env.ssao_radius=.461
    env.ssao_intensity=3.2
    env.ssao_sharpness=.82
    env.ssao_power=1.639
    env.ssao_ao_channel_affect=.8
    env.ssao_light_affect=.604
    var land=MeshInstance3D.new()
    var mat=StandardMaterial3D.new()
    mat.albedo_color=Color("444442")
    mat.roughness=.988
    var ground=PlaneMesh.new()
    ground.size=Vector2(120,120)
    ground.material=mat
    land.mesh=ground
    view.pivot.add_child(land)
    land.position.y=-.003
    view.size=Vector2i(1024,640)
    if "large" in args:view.size=Vector2i(1512,936)
    elif "small" in args:view.size=Vector2i(790,497)
    if "fast" in args:view.msaa_3d=Viewport.MSAA_DISABLED

func shoot(label:String,model:Dictionary,mode:String,angle:Array,t:float,posing=false):
    var e=Vector3(sin(angle[0])*cos(angle[1]),sin(angle[1]),cos(angle[0])*cos(angle[1]))
    view.show_model(model,false,angle[0],angle[1])
    var b=view.subject
    b.eye_override=1. if "shut" in args else .54 if "squint" in args else .0
    b.phase=t
    b.walking=1. if posing else .0
    b.run=.83 if "run" in args else .0
    b.nod=.0
    b.wetness=.0 if "dry" in args else 1. if "soaked" in args else .57
    b.bite=.92 if "bite" in args else .0
    if mode in ["roar","snarl","roarface"]:b.call_amt=.847
    b.animate(f_time)
    var aim=b.r.core
    var span=angle[2]*3.613
    if mode in ["head","eye","roar","roarface","gaze","profile"]:
        aim=b.pose[1]*b.r.head
        span*=b.r.size
        aim.y+=.072
        if mode in ["eye","gaze"] and b.r.orbits:aim=b.pose[1]*b.r.orbits[0].center
    elif mode in ["feet","frontleg"]:
        aim=b.pose[0]*b.r.legs[2 if mode=="frontleg" else 0].hip
        aim.y=.61
    elif mode in ["epic","snarl"]:aim.z+=.766;aim.y-=.052
    elif mode=="above":aim.y+=.524
    elif mode=="side":aim.z-=.22;aim.y+=.066
    elif mode=="back":aim.y-=.091
    elif mode=="trail":aim.y-=.157;aim.z-=.147
    elif mode=="haunch":aim.y+=.132;aim.z-=1.013
    elif mode.begins_with("stride"):aim.y-=.187;aim.z-=.67
    if label=="colossus" and mode in ["side","back","front","three"]:span*=1.547
    if "full" not in args:
        var dist=span*.5/tan(deg_to_rad(view.lens.fov)*.5)
        view.lens.look_at_from_position(aim+e*dist,aim)
    view.lights[0].light_color=Color("fff4e4")
    view.lights[0].light_energy=1.93
    view.lights[0].shadow_blur=1.723
    view.lights[1].light_color=Color("d6e9fc")
    view.lights[1].light_energy=.711
    view.lights[2].light_color=Color("fff6e9")
    view.lights[2].light_energy=.866
    for j in 2 if i==0 else 1:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var result=view.get_texture().get_image().save_png(Wild.captures+label+"-"+mode+".png")
    print("Captured ",label,"-",mode," ",result," at ",(Time.get_ticks_msec()-stamp)*.001," s")
    i+=1

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    stamp=Time.get_ticks_msec()
    var samples=[]
    for id in ["colossus","original","muskox","stoat","dire","eel","specialist","heron","blind","stag","adze","shelf","sleek","dinosaur","armored","fallow","hind","stalker","piper","veil","littoral","dust","flint"]+Wild.book.bestiary.keys():
        if id in args or "every" in args:samples.append(id)
    if samples.is_empty():samples=["stag"]
    var visual=DisplayServer.get_name()!="headless"
    if visual:prepare()
    for id in samples:
        var g:Dictionary
        if id=="colossus":g=Colossus.genome()
        elif id=="original":g=Wild.book.base
        elif id in ["eel","heron","specialist","blind"]:
            g=beast(false,{"eel":"sleek","heron":"lance","specialist":"hound","blind":"insect"}[id])
            g.form.crown="bare"
            g.earType="none"
            g.form.mouth={"eel":"fangs","heron":"pick","specialist":"snout","blind":"borer"}[id]
            g.form.feet="six"
            g.vision={"eel":"four","heron":"paired","specialist":"cyclops","blind":"blind"}[id]
            g.nose="none"
            g.quills=.0
            g.whiskers=1.272
            g.furLength=1.274
            g.eyes=1.178 if id=="specialist" else .739
            g.neck=1.721 if id in ["heron","specialist"] else .492
            g.form.length=1.418
            g.form.head=.723 if id=="heron" else 1.291
            g.form.bulk=.732 if id in ["eel","heron"] else 1.318
            g.coatType={"eel":"scales","heron":"plumage","specialist":"hide","blind":"slick"}[id]
            if id in ["eel","heron"]:
                for j in g.joints:j.mode="off"
            if id=="heron":
                g.joints[0].mode="walk"
                g.joints[0].sole="bird"
                g.posture="raptor"
            g=Design.clean(g)
        elif id in ["muskox","stoat","dire"]:
            g=beast(false,"adze" if id!="dire" else "dinosaur")
            g.coatType="fur"
            g.furLength={"muskox":1.444,"stoat":.69,"dire":1.137}[id]
            g.quills={"muskox":1.17,"stoat":.0,"dire":.72}[id]
            g.earType="wolf" if id=="dire" else "none"
            g.form.crown="bare"
            g=Design.clean(g)
        elif id in ["stag","armored","adze","shelf","sleek","dinosaur","fallow","hind"]:
            g=beast(id=="armored",id if id in ["adze","shelf","sleek","dinosaur"] else "drake")
            if id=="fallow":
                g.quills=0.
                g.form.crown="bare"
                g.form.motif="plain"
            if id=="hind":
                g.form.motif="plain"
                g.form.crown="bare"
                g.coatType="scales"
                g.quills=1.324
        elif id in Plans.KIN:g=Plans.design(id)
        else:g=Wild.book.bestiary[id].look
        if "report" in args:print("Traits ",id," ",[g.form.mouth,g.form.crown,g.form.back,g.form.feet,g.earType,g.nose,g.vision,g.coatType,g.cranium,g.decorations.map(func(d):return d.type)])
        var model=times(g,id)
        if not visual:
            for j in [1,2]:
                var cost=Time.get_ticks_usec()
                var q=Sculpt.new().run(g,j)
                print("  LOD ",j,"   ",q.verts," vertices, ",q.polys," tris, ",(Time.get_ticks_usec()-cost)*.001," ms")
            continue
        for mode in FACINGS:
            if mode not in args:continue
            await shoot(id,model,mode,FACINGS[mode],2.145,"walk" in args or mode=="back")
        if "gaze" in args:await shoot(id,model,"gaze",CLOSE.gaze,.39,false)
        if "eye" in args:await shoot(id,model,"eye",CLOSE.eye,.39,false)
        if "stride" in args:
            for k in 12:
                f_time=1.82+k*.08
                await shoot(id,model,"stride%02d"%k,[-2.507,.126,.786],TAU*k/12.,true)
        if "cycle" in args:
            for k in 12:
                f_time=1.82+k*.08
                await shoot(id,model,"cycle%02d"%k,FACINGS.side,TAU*k/12.,true)
        if "clay" in args:
            var mat=StandardMaterial3D.new()
            mat.roughness=.58
            mat.cull_mode=BaseMaterial3D.CULL_DISABLED
            mat.albedo_color=Color("907963")
            view.subject.body.material_override=mat
            for mode in ["side","back","head"]:
                await shoot(id,model,"clay"+mode,FACINGS[mode],2.142,true)
            view.subject.body.material_override=view.subject.material
    print("done")
    get_tree().quit()
