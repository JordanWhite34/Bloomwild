extends Node3D
# The only extra animal instance is the Opalfin between sea and bill. All
# dimpled wakes and flying water share a single, transient transparent pass.
const Sim=preload("res://simulation/simulation.gd")
const Climate=preload("res://world/climate.gd")
const BREAK=.108
const LAND=.459
const SWALLOW=.812
const END=1.36
const FOAM=Color(.87,1.,.963)
const TEAL=Color(.246,.728,.756)
var hooked=MultiMeshInstance3D.new()
var wash=MeshInstance3D.new()
var foam=ImmediateMesh.new()
var drawing=false
var age=END
var source:Vector3
var anchor:Vector2
var course:float
var pitch:float
var turn:float
var stroke:float
var style:float
var size:float
var sun=1.
var wind=.0
var waves=false
var right:Vector3
var agitation=.0

func setup(model:Mesh,skin:ShaderMaterial):
    name="Feeding wakes"
    var m=MultiMesh.new()
    m.transform_format=MultiMesh.TRANSFORM_3D
    m.use_custom_data=true
    m.mesh=model
    m.instance_count=1
    m.set_instance_transform(0,Transform3D.IDENTITY)
    hooked.name="Opalfin in flight"
    hooked.multimesh=m
    hooked.material_override=skin
    hooked.visible=false
    add_child(hooked)
    var water=StandardMaterial3D.new()
    water.vertex_color_use_as_albedo=true
    water.vertex_color_is_srgb=true
    water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    water.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    water.cull_mode=BaseMaterial3D.CULL_DISABLED
    water.render_priority=2
    # A short falloff softens the airborne beads. The waterline uses the
    # solid center texel with its own tapered vertex transparency.
    var falloff=GradientTexture2D.new()
    falloff.width=48
    falloff.height=48
    falloff.fill=GradientTexture2D.FILL_RADIAL
    falloff.fill_from=Vector2(.5,.5)
    falloff.fill_to=Vector2(.5,.0)
    falloff.gradient=Gradient.new()
    falloff.gradient.offsets=PackedFloat32Array([.0,.47,.78,1.])
    falloff.gradient.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(1.,1.,1.,.57),Color(1.,1.,1.,.0)])
    water.albedo_texture=falloff
    wash.mesh=foam
    wash.material_override=water
    wash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(wash)

func take(at:Vector3,fish,blend:float,player:Vector2):
    age=.0
    anchor=player
    source=at
    course=lerp_angle(fish.old_course,fish.course,blend)
    pitch=lerpf(fish.old_pitch,fish.pitch,blend)
    turn=lerpf(fish.old_turn,fish.turn,blend)
    stroke=lerpf(fish.last_beat,fish.beat,blend)
    style=fish.style
    size=fish.size

func begin(sky:Climate,eye:Camera3D):
    if foam.get_surface_count():foam.clear_surfaces()
    drawing=false
    sun=1.-sky.night*.43
    wind=sky.clock
    waves=sky.advanced
    agitation=sky.rain
    right=eye.global_basis.x

func finish():
    if drawing:foam.surface_end()
    wash.visible=drawing

func vertex(v:Vector3,c:Color,uv=Vector2(.5,.5)):
    if not drawing:
        foam.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
        drawing=true
    foam.surface_set_color(Color(c.r*sun,c.g*sun,c.b*sun,c.a))
    foam.surface_set_uv(uv)
    foam.surface_add_vertex(v)

func surface(p:Vector2)->Vector3:
    # See the two gravity waves in water.gdshader.
    var y=.008
    if waves:y+=smoothstep(.068,1.71,-Wild.soil(p))*(.052*sin(p.x*1.03+p.y*.65+wind*1.378)+.038*cos(p.y*2.167-wind*1.724))
    return Vector3(p.x,y,p.y)

func ripple(origin:Vector3,t:float,scale:float):
    if t<=.0 or t>=1.:return
    var radius=scale*(.091+.887*pow(t,.729))
    var strength=smoothstep(.0,.09,t)*(1.-smoothstep(.28,1.,t))
    var a:Vector3
    var b:Vector3
    var c:Color
    for i in 35:
        var u=i*TAU/34.
        var vein=.52+.232*sin(u*3.+origin.x+t)+.24*cos(u*7.+.738*origin.z)+.167*sin(u*4.-2.*t)
        var out=Vector3(sin(u),.0,cos(u))
        var span=radius*(1.+.026*cos(u*4.-t))+.013*vein+.009*sin(u*11.+t*2.6)
        var edge=origin+out*span
        if waves:
            # Conform each crest to the same gravity waves seen on the water.
            edge.y=surface(Wild.pos(edge)).y+.008
        var inner=edge-out*(.012+.045*vein)*scale
        var ink=Color(FOAM,strength*(1.-.39*agitation)*clampf(vein*1.64-.327,.0,.814))
        if i>0:
            vertex(a,c);vertex(b,Color(TEAL,.07*c.a));vertex(edge,ink)
            vertex(b,Color(TEAL,.07*c.a));vertex(inner,Color(TEAL,.07*ink.a));vertex(edge,ink)
        a=edge
        b=inner
        c=ink

func bead(at:Vector3,h:Vector3,width:float):
    var r=right*width
    var dull=Color(TEAL,.254)
    vertex(at-r-h,dull,Vector2(.0,1.));vertex(at-r+h,FOAM,Vector2.ZERO);vertex(at+r+h,FOAM,Vector2.RIGHT)
    vertex(at-r-h,dull,Vector2(.0,1.));vertex(at+r-h,dull,Vector2.ONE);vertex(at+r+h,FOAM,Vector2.RIGHT)

func drops(origin:Vector3,t:float,scale:float,count:int):
    if t<.0 or t>.78*scale:return
    for i in count:
        var dt=t-.058*fposmod(1.27*i,.92)
        var speed=(1.448+1.926*fposmod(.352*i,1.))*scale
        var rise=dt*(speed-4.9*dt)
        if rise<=.0 or dt<.0:continue
        var u=i*2.39996
        var d=Vector3(cos(u),.0,sin(u))
        var vx=(.42+1.273*fposmod(.828*i,1.))*scale
        var at=origin+d*(.048+vx*dt)+Vector3.UP*rise
        var v=Vector3.UP*(speed-9.8*dt)+d*vx
        var width=(.008+.021*fposmod(.682*i,1.))*scale
        bead(at,v.normalized()*width*(1.12+.418*v.length()),width)
        if i%3==1 and dt<.261:
            bead(at-.046*v,v*.012,width*.577)

func feed(at:Vector2,t:float):
    var origin=surface(at)
    ripple(origin,t*.568,.792)
    ripple(origin,(t-.248)*.748,.583)
    drops(origin,t,.473,8)

func breach(at:Vector2,t:float,landing:bool,axis:Vector2):
    if t<.0 or t>1.62:return
    var origin=surface(at)
    var scale=1.27 if landing else .873
    ripple(origin,t*.629,scale*1.21)
    ripple(origin,(t-.149)*.794,scale*.962)
    drops(origin,t,scale,34 if landing else 18)
    if landing and waves:
        # Short secondary crowns where the tips of the fins shear the sea.
        for i in 2:
            var pocket=surface(at+axis*(.438 if i==1 else -.438))
            drops(pocket,t-.073,.698,12)

func flick(mouth:Vector3):
    var t=clampf((age-.069)/(LAND-.069),.0,1.)
    var chord=Wild.pos(mouth-source)
    var facing=Wild.aim(chord)
    # Clear the surface first, then turn crosswise to the opening bill.
    var side=1. if sin(course-facing)>.0 else -1.
    var across=Vector3(cos(facing),.0,-sin(facing))*side
    var arc=4.*t*(1.-t)
    var at=source.lerp(mouth,t*(.61+.39*t))
    at+=(Vector3.UP*(.613+.053*chord.length())+across*.184)*arc
    var swallowed=smoothstep(.624,SWALLOW,age)
    var yaw=lerp_angle(course,facing+side*PI*.5,smoothstep(.092,.89,t))
    var nod=lerpf(pitch,-.86*cos(PI*t)*arc,smoothstep(.0,.2,t))
    var beat=stroke+age*29.67
    var bank=-.282*turn+side*arc*(.93+.231*sin(beat))
    var axes=Basis.from_euler(Vector3(nod,yaw,bank)).scaled(Vector3.ONE*size*(1.-swallowed*.96))
    hooked.transform=Transform3D(axes,at)
    hooked.multimesh.set_instance_custom_data(0,Color(fposmod(beat,TAU),2.31,lerpf(turn,.52*sin(beat),t),style))
    # Water shed from the fins continues forward before falling back.
    for i in 12:
        var released=.12+i*.018
        var dt=age-released
        if dt<=.0 or dt>.34:continue
        var u=(released-.069)/(LAND-.069)
        var angle=i*2.39996
        var drop=source.lerp(mouth,u*(.61+.39*u)+dt*.47)
        drop+=across*(.173*sin(angle)+.092)
        drop.y+=(.592+.051*chord.length())*4.*u*(1.-u)-dt*(4.9*dt+.253+.281*cos(angle))
        if drop.y>.012:bead(drop,Vector3.UP*(.018+.024*dt),.009+.006*sin(angle))

func advance(w:Sim,dt:float,mouth:Vector3):
    if age>=END:return
    var before=age
    age+=dt
    if w.down or anchor.distance_squared_to(w.player.pos)>30.25:age=END
    hooked.visible=age<SWALLOW
    if age>=END:return
    if hooked.visible:flick(mouth)
    if before<BREAK and age>=BREAK:
        w.sound("splash",1.116,.98,Wild.pos(source))
    if before<LAND and age>=LAND:w.sound("eat",1.13)
    if before<.611 and age>=.611:w.b.eat=.596
    var t=age-BREAK
    var water=surface(Wild.pos(source))
    ripple(water,t*.811,1.36)
    ripple(water,(t-.143)*1.153,.966)
    drops(water,t,1.,49)
