extends Node

# The studio swaps rigs while retaining a single Beast and material. Repose
# the actual skin volumes without rendering so headless runs cover joint
# blends, extreme body proportions and fitted child parts on moving mounts.
const Beast=preload("res://actors/beast.gd")
const Origin=preload("res://simulation/founders.gd")
const Design=Origin.Design
const Colossus=preload("res://actors/colossus.gd")
var failures:=0
var checks:=0

func verify(ok:bool,note:String):
    checks+=1
    if ok:return
    failures+=1
    push_error(note)

func install(b:Beast,g:Dictionary,lod:int):
    b.install({"rig":Beast.Sculpt.new().rig_only(g,lod),"mesh":null,"lod":lod})
    b.relax()
    b.animate(.72)

func pose_check(b:Beast,label:String):
    var v:=b.volumes
    if not v:
        verify(false,label+" missing skin volumes")
        return
    var n:=v.radii.size()
    verify(n>0 and n<=v.CAPACITY and b.material.get_shader_parameter("occluder_count")==n,label+" count")
    # The headless renderer never allocates skeleton RIDs.
    if not b.draw_skin:v.upload(b.material,b.pose)
    var p:=v.placed
    verify(p.size()==v.CAPACITY,label+" uniform length")
    verify(b.material.get_shader_parameter("occluder")==p,label+" posed uniform")
    for i in n:
        var a:=b.bound(v.origin[i],v.anchor[i])
        var q:=p[i]
        verify(q.is_finite() and q.w>0. and Vector3(q.x,q.y,q.z).distance_to(a)<.00001,label+" joint "+str(i))
    var first:=p.duplicate()
    b.walking=1.
    b.phase=1.4
    b.call_amt=.86
    b.glance=.7
    b.animate(1.18)
    if not b.draw_skin:v.upload(b.material,b.pose)
    var next:=v.placed.duplicate()
    v.upload(b.material,b.pose)
    verify(next!=first and next==v.placed,label+" pose refresh")
    verify(b.material.get_shader_parameter("occluder")==next,label+" moved uniform")

func stacked()->Dictionary:
    var g=Origin.design("stalker")
    var base:=Design.ornament("earfin",true,0)
    base.zone="head"
    base.u=.27
    base.angle=-1.07
    base.size=.843
    base.offset=.073
    var child:=Design.ornament("horns",true,1)
    child.site={"parent":0,"at":[.024,.347,-.065],"normal":[.0,1.,.0],"axis":[1.,.0,.0],"weights":[0.,0.,.0]}
    g.decorations=[base,child]
    return Design.clean(g)

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    if Wild.preparation<1:Wild.prepare_more()
    var b:=Beast.new()
    add_child(b)
    var uniforms:=[]
    for entry in b.material.shader.get_shader_uniform_list():uniforms.append(entry.name)
    verify("occluder" in uniforms and "occluder_count" in uniforms,"contact shader inputs")
    for id in Origin.KIN:
        install(b,Origin.design(id),0)
        pose_check(b,id)
    install(b,Colossus.genome(),1)
    pose_check(b,"ridgeback")
    var g:=stacked()
    install(b,g,0)
    pose_check(b,"stack")
    var first:int=b.r.carriers[0][0].start
    verify(first>=0 and b.r.carriers[1].size()==2,"mirrored ear")
    var linked:=0
    for k in b.volumes.anchor if b.volumes else []:
        if int(k.x)==first or int(k.x)==int(b.r.carriers[0][1].start):linked+=1
    verify(linked==2,"both horns follow their own ear")
    for j in range(g.decorations.size(),Design.MAX_DETAILS):
        var item:=Design.ornament("spikes",true,j)
        item.u=(j+.0)/Design.MAX_DETAILS
        g.decorations.append(item)
    g.form.feet="six"
    g.form.head=2.
    g.neck=.1
    g.limb=3.
    g.thigh=.2
    g=Design.clean(g)
    install(b,g,1)
    pose_check(b,"limit")
    verify(b.volumes and b.volumes.radii.size()==b.volumes.CAPACITY,"bounded cost")
    install(b,g,2)
    verify(b.volumes==null and b.material.get_shader_parameter("occluder_count")==0,"far rig reset")
    b.free()
    print("Body shading ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
