extends Node3D
const SKIN=preload("res://shaders/suncup.gdshader")
const PATH="res://art/suncup.dat"
const PARTS=["Suncup","Suncup distant"]
var models=[]
var material=ShaderMaterial.new()
var near=false
var last=""
var chosen=-1
var open=.0
var answer=.0
var return_swim=.0
var flank=Vector3.ZERO

func build(view):
    material.shader=SKIN
    material.set_shader_parameter("grain",Wild.noise_map())
    models=view.ground.cascades.read_model(PATH,self,PARTS,[material,material])
    assert(models.size()==2)
    for node in models:
        node.extra_cull_margin=.763
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        node.hide()

func tick(d,dt:float,eye:Vector3,t:float,sun:float,reduced:bool):
    var gap=eye.distance_squared_to(d.shelter)
    if not d.at or gap>2218.:
        if visible:hide()
        last=""
        return
    var changed=not visible or d.at!=last
    if changed:
        show()
        last=d.at
        var index=d.SITES.keys().find(last)
        var p=Wild.pos(d.shelter)
        var dx=Vector2(.569,.0)
        var dz=Vector2(.0,.569)
        var n=Vector3(Wild.soil(p-dx)-Wild.soil(p+dx),1.14,Wild.soil(p-dz)-Wild.soil(p+dz)).normalized()
        var lift=Quaternion(Vector3.UP,n)
        basis=Basis(lift)*Basis(Vector3.UP,index*2.394)
        position=Vector3(p.x,Wild.soil(p)+.094,p.y)
        material.set_shader_parameter("strain",fposmod(index*.614,1.))
        flank=d.body
        answer=.0
    near=gap<(278. if near else 223.)
    if chosen!=int(near):
        chosen=int(near)
        models[0].visible=near
        models[1].visible=not near
    var ready=float(d.saved)/maxi(1,d.all)
    var guide=float(d.bound>0)
    var activity=clampf(d.chorus*.373,.0,1.)
    var pulse=1.-exp(-dt*1.7)
    if changed:
        open=ready
        return_swim=guide
    else:
        open=lerpf(open,ready,pulse)
        return_swim=lerpf(return_swim,guide,pulse)
    answer=lerpf(answer,activity,1.-exp(-dt*6.))
    flank=flank.lerp(d.body,1.-exp(-dt*5.1))
    material.set_shader_parameter("clock",t)
    material.set_shader_parameter("current",.26 if reduced else 1.)
    material.set_shader_parameter("flank",flank)
    material.set_shader_parameter("night",sun)
    material.set_shader_parameter("fruit",open)
    material.set_shader_parameter("answer",answer)
    material.set_shader_parameter("returning",return_swim)

