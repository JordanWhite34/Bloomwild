extends Node3D
const Oyster=preload("res://shaders/nacre.gdshader")
const LAYERS=["Byssus","NearValve","FarValve","Mantle"]
var nodes=[]
var ink=ShaderMaterial.new()
var chosen=""
var aperture=.0
var settled=.0
var wake=.0
var phase=.0
var lower=.0
var origin:Vector3
var orientation:Basis
# There is only one nearby site at any time. Load the four meshes lazily.
func build(cascades):
    ink.shader=Oyster
    ink.set_shader_parameter("grain",Wild.noise_map())
    nodes=cascades.read_model("res://art/nacre.dat",self,LAYERS,[ink,ink,ink,ink])
    assert(nodes.size()==4)
    for n in nodes:
        n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
        n.extra_cull_margin=.34

func arrange(w,f):
    chosen=f.id
    var p=f.pos
    var dx=Vector2(.42,.0)
    var dz=Vector2(.0,.42)
    var normal=Vector3(Wild.soil(p-dx)-Wild.soil(p+dx),.84,Wild.soil(p-dz)-Wild.soil(p+dz)).normalized()
    var lean=Quaternion(Vector3.UP,normal)
    orientation=Basis(lean)*Basis(Vector3.UP,f.angle-.83)
    origin=Wild.point(p,.062)
    var dye=w.nacre.SITES[f.id][3]
    ink.set_shader_parameter("ground_color",Wild.color3(dye[0]))
    ink.set_shader_parameter("chalk",Wild.color3(dye[1]))
    ink.set_shader_parameter("band",Wild.color3(dye[2]))
    settled=float(chosen in w.p.shells)
    phase=f.angle
    wake=.0
    lower=.0

func step(w,cam,weather,terrain,dt:float,force:bool):
    var fan={}
    var eye=Wild.pos(cam.frame_point) if cam.photo else w.player.pos
    var d=46.*46.
    for f in w.nacre.fans.values():
        var k=eye.distance_squared_to(f.pos)
        if k<d:fan=f;d=k
    if not fan:
        if visible:visible=false
        if chosen:terrain.reed.set_shader_parameter("foraged",Vector2(9999.,9999.))
        chosen=""
        return
    if not nodes:build(terrain.cascades)
    if not nodes:return
    var same=chosen==fan.id and visible
    visible=true
    if chosen!=fan.id:
        arrange(w,fan)
        terrain.reed.set_shader_parameter("foraged",fan.pos)
    var n=w.nacre
    var t=w.clock
    var playing=n.active.get("id")==chosen
    var opened=chosen in w.p.shells
    var gain=1.-exp(-dt*7.64) if same and not force else 1.
    settled=lerpf(settled,float(opened),gain)
    lower=lerpf(lower,float(playing),gain)
    var exposure=(1.-smoothstep(8.,31.,sqrt(d)))*(1.-settled)
    wake=lerpf(wake,exposure,gain)
    var tick=n.progress() if playing else .0
    # Hold each reply at full extension, then fold gently as the next
    # voice prepares to enter. The final reply opens all the way.
    if playing and n.remaining>0.:tick=smoothstep(.005,.344,n.remaining)
    var light=n.collecting/1.62 if n.touched.get("id")==chosen else .0
    if opened and light>0.:tick=1.
    var resting=(.139+.151*exposure)*(.647+.353*sin(2.3*t+phase))
    var breathing=lerpf(resting,.401+.366*tick,lower)
    if Wild.settings.reduce_motion:breathing=lerpf(.196,.421+.182*tick,lower)
    aperture=lerpf(.181+breathing,1.229,settled)
    var scale_factor=(1.-smoothstep(33.,46.,sqrt(d)))
    var base=orientation.scaled(Vector3.ONE*1.32)
    var drift=Vector3.DOWN*(1.-scale_factor)*1.5
    transform=Transform3D(base,origin+drift)
    nodes[1].rotation.x=aperture
    nodes[2].rotation.x=-aperture*.932
    nodes[3].rotation.y=sin(t*1.83+phase)*.074*(1.-settled)
    ink.set_shader_parameter("iridescence",light)
    ink.set_shader_parameter("clock",t)
    ink.set_shader_parameter("pulse",tick)
    ink.set_shader_parameter("awake",wake+.34*settled)
    ink.set_shader_parameter("reveal",(.3+.7*minf(1.,w.scanned))*exposure)
    ink.set_shader_parameter("wetness",weather.rain)

