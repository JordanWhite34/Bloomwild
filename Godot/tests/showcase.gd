extends Node
# Off-line catalogue photography. Every specimen is made by equipping the
# real part on the same recipe used by the workshop. Nothing is painted on
# top of an old icon. Use --qa --plates to publish, --qa alone to audit.
const View=preload("res://ui/specimen.gd")
const Design=preload("res://simulation/designs.gd")
const Library=preload("res://simulation/parts.gd")
const Editor=preload("res://simulation/atelier.gd")
const S=preload("res://actors/sculpt.gd")
const SWATCH={"coat":"#806b57","accent":"#b5713c","belly":"#cfb690","motif":"marble"}
const DIRECTIONS={
    "armor":[-.761,.559],"barbs":[-1.076,.462],"beaklet":[-1.037,.131],
    "bladder":[-.601,.163],"branch":[-.523,.216],"bristles":[-.88,.573],
    "earfin":[-.446,.328],"fang":[-.903,.109],"feather":[-.726,.637],
    "feelers":[-.713,.104],"fins":[-.902,.453],"flippers":[-.733,.755],
    "flowers":[-.502,.651],"gems":[-.672,.382],"gills":[-.826,.809],
    "horns":[-.796,.114],"lure":[-.991,.111],"maw":[-1.17,.264],
    "membrane":[-.206,.804],"pincer":[-1.112,.367],"plates":[-.839,.841],
    "plumes":[-1.03,.348],"proboscis":[-.798,.046],"ram":[-.612,.103],
    "sails":[-1.147,.188],"scales":[-.593,.782],"spikes":[-1.168,.52],
    "strider":[-.96,.312],"talon":[-1.172,.118],"tendril":[-.767,.352],
    "tufts":[-.996,.264],"web":[-.402,.691]}
class Selective extends "res://actors/sculpt.gd":
    var regions={}
    func head():
        var first=verts.size()
        super.head()
        regions.crown=Vector2i(first,verts.size())
    func dorsal():
        var first=verts.size()
        super.dorsal()
        regions.back=Vector2i(first,verts.size())
    func tail_tip():
        var first=verts.size()
        super.tail_tip()
        regions.tail=Vector2i(first,verts.size())

var view:View
var errors=0
var rendered=0
var args=OS.get_cmdline_user_args()
var publish=false
var frames=false
var samples=[]
var discovered=0
var dry=false

func check(condition:bool,label:String):
    if condition:return
    errors+=1
    push_error(label)

func recipe()->Dictionary:
    var g=Wild.book.base.duplicate(true)
    g.form.merge(SWATCH,true)
    g.decorations=[]
    g.sensors="feelers"
    g.dorsum="bare"
    g.iris="#d88f36"
    g.brow=.853
    g.cranium="adze"
    g.form.crown="bare"
    g.earType="none"
    g.muzzleWidth=.933
    g.quills=.967
    g.pawSize=1.131
    return Design.clean(g)

func stand()->Editor:
    return Editor.new({"name":"Veyr","model":recipe(),"owned":Wild.book.defaultParts,"dna":500},6)

func setup():
    view=View.new()
    add_child(view)
    view.size=Vector2i(504,428)
    view.brightness=1.17
    view.setup()
    view.lens.projection=Camera3D.PROJECTION_ORTHOGONAL
    view.lens.far=120.
    view.world.environment.ambient_light_energy=.653
    view.world.environment.ssao_radius=.235
    view.lights[2].light_energy=.83
    view.lights[1].light_energy=1.483

func take(id:String,slot:String,genome:Dictionary,ranges:Dictionary,sculpt:S,data:Dictionary,rotation:float,tilt:float):
    var eye=view.lens
    var b=view.subject
    view.show_model(data,false,rotation,tilt)
    b.eye_override=.0
    b.wetness=.12
    b.phase=.37
    b.glance=-.154
    b.bite=.682 if id in ["detail-beaklet","detail-maw"] else .0
    b.walking=.0
    b.spread=.55 if id=="part-wings" else .0
    b.animate(1.309)
    var region=Vector2i(0,sculpt.verts.size())
    var factor=1.16
    if slot in ["crown","tail"]:region=ranges[slot]
    if slot=="feet" and genome.form.feet!="six":
        var near=1 if b.r.legs[0].foot.x>b.r.legs[1].foot.x else 0
        for surface in data.surfaces:
            var item=surface.get("organ",{})
            if item and item.leg==near and item.count>0:
                region=Vector2i(item.base,item.base+item.count)
                break
        factor=1.425
    if slot=="back" and genome.form.back not in ["smooth","wings"]:
        region=ranges.back
        factor=1.18
    if slot=="back" and genome.form.back=="smooth":factor=.753
    if slot=="tail":factor=1.26
    if slot=="crown":factor=1.125
    check(region.y>region.x,id+" geometry")
    if region.y<=region.x:return
    var frame=eye.transform.basis
    var backwards=frame.transposed()
    var bounds=AABB()
    var start=true
    for i in range(region.x,region.y):
        var j=4*i
        var bind=Vector3(sculpt.bones[j],sculpt.bones[j+1],sculpt.weights[j+1])
        var p=backwards*b.bound(sculpt.verts[i],bind)
        if start:
            bounds=AABB(p,Vector3.ZERO)
            start=false
        else:bounds=bounds.expand(p)
    check(bounds.size.is_finite() and bounds.size.x>.019 and bounds.size.y>.019,id+" finite")
    var scale=maxf(bounds.size.y,bounds.size.x*view.size.y/view.size.x)
    var target=frame*bounds.get_center()
    if slot=="feet" and genome.form.feet!="six":target+=frame.y*.108*scale
    if slot=="back" and genome.form.back=="smooth":target+=frame.y*.066*scale
    if slot=="back" and genome.form.back in ["plates","petals","fins"]:target-=frame.y*.097*scale
    if slot=="tail":target+=frame.x*.089*scale
    eye.size=maxf(.075,scale*factor)
    eye.position=target+frame.z*12.
    check(eye.position.is_finite(),id+" crop")
    if frames:
        for i in 2:
            view.render_target_update_mode=SubViewport.UPDATE_ONCE
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
        var img=view.get_texture().get_image()
        var used=img.get_used_rect()
        check(used.size.x>42 and used.size.y>32,id+" alpha extent")
        img.fix_alpha_edges()
        img.resize(294,250,Image.INTERPOLATE_LANCZOS)
        if publish:
            var code=img.save_webp("res://assets/plates/"+id+".webp",true,.959)
            check(code==OK,id+" output "+error_string(code))
        if not publish or "--photos" in args:
            check(img.save_png(Wild.captures+id+".png")==OK,id+" proof")
    rendered+=1
    print(id,"   ",region.y-region.x," vertices, span %.3f"%eye.size)

func detail(kind:String):
    var g=recipe()
    var part=Design.ornament(kind,false,0)
    part.merge({"zone":"body","u":.56,"angle":.0,"tilt":.0,"size":1.},true)
    if kind in ["fang","branch","armor","spikes","plates","horns","tendril","flippers","pincer","maw","web","strider","ram","earfin"]:part.tone="coat"
    part.angle=-1.21 if kind in ["strider","pincer","membrane","flippers","web"] else .0
    if kind in ["beaklet","maw","proboscis"]:part.tilt=.92
    if kind in ["spikes","plumes","bristles"]:part.tilt=-.31
    g.decorations=[part]
    var model=Selective.new()
    var body=model.run(g,0,true)
    check(body.verts>4,"mounted "+kind)
    var rot=DIRECTIONS[kind]
    await take("detail-"+kind,"detail",g,{},model,body,rot[0],rot[1])

func native(slot:String,kind:String):
    var lab=stand()
    lab.equip(slot,kind)
    var g=lab.draft
    var tilt=.167
    var yaw=-1.282
    if slot=="crown":
        yaw=-.952 if kind in ["antlers","ears"] else -1.143
        tilt=.094
        if kind=="ears":g.earType="swept"
    elif slot=="tail":
        g.fanSize=1.
        g.form.tailSize=1.
        yaw=-1.144
        tilt=.368 if kind in ["leaf","plume"] else .156
    elif slot=="feet":
        if kind!="six":
            tilt=.61 if kind!="webbed" else .793
            yaw=-.893
        else:
            yaw=-1.056
            tilt=.044
        for joint in g.joints:joint.sole="auto";joint.digits=0
    elif slot=="back":
        yaw=-2.121
        tilt=.467
        if kind=="plates":g.dorsum="shingle"
        elif kind=="wings":yaw=-.649;tilt=.475
    var model=Selective.new()
    var body=model.run(g)
    check(g.form[slot]==kind,"apply "+kind)
    await take("part-"+kind,slot,g,model.regions,model,body,yaw,tilt)

func _ready():
    if not Wild.test_run:get_tree().quit(1);return
    publish="--plates" in args
    frames=DisplayServer.get_name()!="headless"
    if publish and not frames:push_error("Use the Vulkan renderer to produce icons");get_tree().quit(1);return
    setup()
    for id in Library.STANDARD:
        if id in ["eyes","stalk"]:continue
        check(id in DIRECTIONS,"missing recipe "+id)
        if "filter" in args and id not in args:continue
        await detail(id)
    for slot in ["crown","back","feet","tail"]:
        for kind in Wild.book.partNames[slot]:
            if "filter" in args and kind not in args:continue
            await native(slot,kind)
    if not "filter" in args:check(rendered==53,"all part views")
    print("Showcase ",rendered," icons, ",errors," errors")
    get_tree().quit(1 if errors else 0)

