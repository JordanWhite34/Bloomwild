extends Node3D
const Sim=preload("res://simulation/simulation.gd")
const Climate=preload("res://world/climate.gd")
const Lens=preload("res://world/lens.gd")
const Ground=preload("res://world/terrain.gd")
const Colony=preload("res://shaders/colony.gdshader")
const Pulses=preload("res://shaders/pulses.gdshader")
const SKY=Color(.681,.941,1.)
const FIRE=Color(.994,.279,.052)
const ALARM=Color(1.,.113,.044)
const GOLD=Color(1.,.731,.31)
const GREEN=Color(.34,.89,.644)
const SONG=Color(1.,.368,.313)
const PALETTE={"stars":GOLD,"spark":SKY,"music":SONG,"pollen":GOLD,"fire":FIRE,"hearts":SONG,
    "heal":GREEN,"toxin":Color(.712,.884,.325),"dust":Color(.493,.343,.163),"splash":SKY,"hit":Color(.78,.164,.061),"crumb":Color(.967,.581,.132)}
var weather:Climate
var camera:Lens
var ground:Ground
var rng=RandomNumberGenerator.new()
var air=[]
# Each local effect has a fixed centre and a known visibility radius. Keep
# only nearby cells in the per-frame pass, with enough overlap for a pan.
var near_air=[]
var air_center=Vector3.INF
const AIR_RADIUS=[.0,.0,34.,97.,.0,36.,89.,49.,49.,71.]
const AIR_FRINGE=8.
var yearlings=[]
const Pollinators=preload("res://world/pollinators.gd")
var pollinators:Pollinators
var lamps=preload("res://world/photophores.gd").new()
var particles=[]
var ripples=[]
var tracks=preload("res://world/footprints.gd").new()
var strands=ImmediateMesh.new()
var echoes=MeshInstance3D.new()
var pulses=ShaderMaterial.new()
var templates={}
var job_areas=[]
var triangles=0
var shown=true
var last=0.
var density=1.
var low=false
var line_started=false
var w:Sim
var shadow_centers=PackedVector4Array()
var trail_clock=.0
var small_flies=[]
var falls=[]

func _init():
    add_child(lamps)
    add_child(echoes)
    add_child(tracks)

func model(kind:int)->Mesh:
    if kind in templates:return templates[kind]
    var m=ArrayMesh.new()
    var v=PackedVector3Array()
    var uv=PackedVector2Array()
    var indices=PackedInt32Array()
    var a=[]
    a.resize(Mesh.ARRAY_MAX)
    if kind in [2,3]:
        var shape=[[.017,.011,-.041],[.061,.0,-.047],[.104,.0,-.011],[.089,.008,.032],[.058,.0,.023],[.047,.0,.067],[.019,.0,.071],[.0,.0,.016]] if kind==2 else [[.0,.016,-.114],[.216,.044,-.163],[.517,.0,-.031],[.361,.0,.005],[.296,.0,.066],[.181,.023,.107],[.1,.011,.091],[.0,.0,.138]]
        for s in [-1,1]:
            var b=v.size()
            for pt in shape:
                v.append(Vector3(s*pt[0],pt[1],pt[2]))
                uv.append(Vector2(.5+.486*pt[0]*s/shape[2][0],.5+pt[2]))
            for j in range(1,7):indices.append_array([b,b+j,b+j+1])
        v.append_array([Vector3(0,.016,.294),Vector3(-.063,.027,.13),Vector3(0,.0,-.246),Vector3(.063,.027,.136)])
        if kind==2:
            for j in range(16,20):v[j]*=.223
        uv.append_array([Vector2(.5,.96),Vector2(.34,.7),Vector2(.5,.0),Vector2(.66,.7)])
        indices.append_array([16,17,18,18,19,16])
    elif kind in [4,9]:
        # Creased blade with a bent petiole. A shared rib runs from the
        # base to the tip so a rolling leaf can be seen edge-on.
        const CROSS=[.009,.011,.037,.174,.246,.377,.348,.424,.382,.413,.294,.277,.163,.146,.067,.034,.006]
        for j in CROSS.size():
            var along=j/16.
            var offset=.078*sin(along*5.4+.07)
            var stem=.374*(along-.378)**2+.064*cos(along*6.216)
            for k in 5:
                var ray=(k-2)*.5
                var lobe=cos(j*1.835-2.14*ray)
                var side=CROSS[j]*ray*(1.+.128*lobe)
                var fold=stem+absf(side)*(.262+.103*ray)+side*(.82*along-.16)
                v.append(Vector3(side+offset,fold,.967-1.967*along+absf(side)*.182))
                uv.append(Vector2(.5+.5*ray,along))
                if j>0 and k>0:
                    var n=j*5+k
                    indices.append_array([n-6,n-5,n,n,n-1,n-6])
    else:
        v.append_array([Vector3(-1,-1,0),Vector3(1,-1,0),Vector3(1,1,0),Vector3(-1,1,0)])
        uv.append_array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
        indices.append_array([0,1,2,2,3,0])
    a[Mesh.ARRAY_VERTEX]=v
    a[Mesh.ARRAY_TEX_UV]=uv
    a[Mesh.ARRAY_INDEX]=indices
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    templates[kind]=m
    return m

# Half extents in the colony's own frame. The shader moves each insect
# and particle independently. Include wingbeats, gusts and the full arc
# of the periodic weather cells, even above a high mountain pass.
func cloud_span(kind:int,k:float)->Vector3:
    match kind:
        0,1,4:return Vector3(25.,32.,25.)
        2:return Vector3(2.27,1.15,1.74)*k
        3:return Vector3(24.5,5.,16.6)*k+Vector3(.0,4.,2.)
        4:return Vector3.ONE*16.28
        5:return Vector3(2.55,6.35,2.55)
        9:return Vector3(5.7,15.1,5.7)
        6,7:return Vector3.ONE*13.2*k
        _:return Vector3(15.,8.,14.)

func cloud(kind:int,n:int,tint:Color,at:Vector3=Vector3.ZERO,k=1.)->Dictionary:
    var obj=MultiMeshInstance3D.new()
    var mat=ShaderMaterial.new()
    mat.shader=Colony
    mat.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))
    mat.set_shader_parameter("size",float(k))
    obj.position=at
    mat.set_shader_parameter("kind",kind)
    mat.set_shader_parameter("grain",Wild.noise_map())
    Wild.bind_heights(mat)
    var field=MultiMesh.new()
    field.transform_format=MultiMesh.TRANSFORM_3D
    field.use_custom_data=true
    field.mesh=model(kind)
    field.instance_count=n
    for i in n:
        field.set_instance_transform(i,Transform3D.IDENTITY)
        field.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
    var span=cloud_span(kind,k)
    field.custom_aabb=AABB(-span,span*2.)
    obj.multimesh=field
    obj.material_override=mat
    obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(obj)
    var result={"obj":obj,"mat":mat,"pos":at,"kind":kind,"size":k,"count":n,"seed":rng.randf_range(-17,17)}
    air.append(result)
    air_center=Vector3.INF
    return result

func setup(s:Sim,c:Climate,cam:Lens,g:Ground,plants=null):
    name="Air, insects and trails"
    w=s
    weather=c
    camera=cam
    ground=g
    rng.seed=714048
    cloud(0,651,Color(.991,.74,.374),Vector3.ZERO,.717)
    cloud(1,2312,SKY)
    var leaves=cloud(4,39,Color(.846,.463,.112))
    # The green channel is a tree-cover survey, also used by water.
    leaves.mat.set_shader_parameter("woodland",ground.waves.get_shader_parameter("shoreline"))
    for spring in w.thermals:cloud(5,95,Color("d7d5bf"),Wild.point(spring.pos,.08),.96)
    var prior_state=rng.state
    for site in w.wind.canopy.sites.values():
        cloud(9,68,Color("dba359"),Wild.point(site.point,.076))
    rng.state=prior_state
    var i=0
    for k in w.ranges.dens:
        var den=w.ranges.dens[k]
        if den.get("planted",false):continue
        var col=Color(.959,.441,.068) if i%2 else Color(.18,.61,.574)
        var summer=cloud(2,7+i%9,col,Wild.point(den.pos,1.447),.89)
        if i%3==1:
            cloud(2,11,Color(.98,.714,.312),Wild.point(den.pos+Vector2(2.2,1.4),1.531),.651)
        i+=1
    for k in 3:
        var q=cloud(2,42,Color(.958,.711,.179),Vector3.ZERO,1.118)
        q.job=true
        job_areas.append(q)
    for a in [Vector2(2.6,-2.8),Vector2(-4.4,-6.6),Vector2(-12.,5.),Vector2(-4.6,-14.),Vector2(18.,-32.)]:
        cloud(2,4,Color(.918,.521,.142),Wild.point(a,1.392),.812)
    pulses.shader=Pulses
    pulses.render_priority=4
    echoes.mesh=strands
    echoes.material_override=pulses
    echoes.name="Encounter signs"
    echoes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    tracks.setup(ground.relief,ground.atlas,ground)
    w.water_step=tracks.splash.heard
    if plants:
        pollinators=Pollinators.new()
        pollinators.beacon=lamps
        add_child(pollinators)
        pollinators.setup(w,weather,camera,plants)
    quality()

func microclimates(vents:Array):
    for v in vents:
        var at=Wild.point(Wild.at(v),3.179*v.scale)
        cloud(6,27,Color("dfb892"),at,v.scale)
        cloud(7,44,Color("ff8129"),at,v.scale)
    for p in [Vector2(34,66),Vector2(-5,60),Vector2(-14,81),Vector2(35,84),Vector2(-4,94),
            Vector2(41.,74.),Vector2(24,95),Vector2(10,105),Vector2(20,112),Vector2(29,84),
            Vector2(-60,31),Vector2(6,51),Vector2(34,58),Vector2(-42,-49)]:
        cloud(8,15,Color("a2c7c1"),Wild.point(p,.397),.794)
    quality()

func quality():
    low=not weather.advanced
    if pollinators:pollinators.quality()
    density=1. if weather.high_quality else .78 if not low else .49
    for c in air:c.obj.multimesh.visible_instance_count=maxi(2,int(c.count*density))

func event(e:Dictionary):
    match e.event:
        "burst":
            var at=Wild.point(e.at,e.h)
            var k=e.kind
            var color=PALETTE.get(k,GOLD)
            var dust=k=="dust"
            var down=k in ["dust","hit","splash","crumb","toxin"]
            var arcs=k in ["hearts","music","spark","stars","pollen","fire"]
            var strength=.596 if dust else 1.72 if k=="splash" else .962
            var count=mini(int(e.count*density),36)
            for j in count:
                var a=rng.randf_range(.0,TAU)
                var speed=rng.randf_range(.427,2.089)*strength
                var vel=Vector3(sin(a)*speed,rng.randf_range(.76,2.88)*strength,cos(a)*speed)
                var start=at+Vector3(.22*cos(a),rng.randf_range(-.168,.127),.22*sin(a))
                var size=rng.randf_range(.027,.071)*(2.763 if dust else .729 if down else .77)
                var gravity=3.41 if dust else 8.26 if down else 1.753
                var life=rng.randf_range(.481,.816)*(1.78 if arcs else .943)
                particles.append({"p":start,"v":vel,"gravity":gravity,"age":.0,"life":life,"type":k,"r":size,"c":color,"glow":arcs})
        "ring":
            ripples.append({"at":e.at,"age":.0,"life":e.duration,"radius":e.radius,"color":e.color})
        "footstep":
            if e.swimming:
                ripples.append({"at":e.pos,"age":.0,"life":1.321,"radius":1.336,"color":SKY,"quiet":true})
        "recenter":tracks.reset()

func atmos():
    for j in job_areas.size():
        var q=job_areas[j]
        var sites=w.ranges.job.get("sites",[])
        q.obj.visible=j<sites.size() and w.ranges.job.type=="bloom"
        if q.obj.visible:
            q.pos=Wild.point(sites[j].pos,1.28)
            q.obj.position=q.pos
    var eye=camera.global_position
    var center=eye-camera.global_basis.z*6.76
    if not air_center.is_finite() or air_center.distance_squared_to(eye)>AIR_FRINGE*AIR_FRINGE:
        air_center=eye
        near_air.clear()
        for c in air:
            var limit=AIR_RADIUS[c.kind]+AIR_FRINGE
            if c.kind in [0,1,4] or c.get("job",false) or c.pos.distance_squared_to(eye)<=limit*limit:
                near_air.append(c)
            elif c.obj.visible:c.obj.visible=false
    for c in near_air:
        var k=c.kind
        var m=c.mat
        var drifter=k<=1 or k==4
        if not c.get("job",false):
            if drifter:
                c.obj.visible=weather.rain>.042 if k==1 else weather.rain<.43 if k==4 else true
                if k==4:
                    if Wild.settings.reduce_motion:c.obj.visible=false
                    if c.obj.visible:
                        m.set_shader_parameter("sun",weather.direction)
                        m.set_shader_parameter("density",1.-smoothstep(.21,.43,weather.rain))
                c.obj.position=center
                if k==1:m.set_shader_parameter("density",weather.rain)
            else:
                var span=AIR_RADIUS[k]
                c.obj.visible=c.pos.distance_squared_to(eye)<span*span
                if c.obj.visible and k==2 and pollinators:
                    # The old silhouettes continue beyond the real flowers.
                    # Keep the distinct objective swarms on active jobs.
                    var d=minf(c.pos.distance_to(eye),Wild.pos(c.pos).distance_to(pollinators.garden.observation))
                    var scale_k=smoothstep(9.,16.,d)*(1.-smoothstep(.21,.66,weather.rain))
                    c.obj.visible=scale_k>.12
                    if c.obj.visible:m.set_shader_parameter("size",c.size*scale_k)
                if c.obj.visible and k==3:
                    c.obj.position=c.pos+Vector3(sin(w.clock*.067+c.seed)*11.,1.37*cos(w.clock*.184+c.seed),cos(w.clock*.114+c.seed)*9.678)
        if not c.obj.visible:continue
        var time=weather.air_phase if drifter else weather.clock+c.seed
        m.set_shader_parameter("clock",time)
        if k==9:
            m.set_shader_parameter("sun",weather.direction)
            m.set_shader_parameter("density",.44 if Wild.settings.reduce_motion else 1.)
        if k==8:m.set_shader_parameter("density",.63+weather.rain*.621+weather.dusk*.671)
        m.set_shader_parameter("night",weather.night)
        if drifter or k==6 or k==7:m.set_shader_parameter("gale",weather.velocity)

func vertex(q:Vector3,uv:Vector2,c:Color):
    strands.surface_set_color(c)
    strands.surface_set_uv(uv)
    strands.surface_add_vertex(q)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,band=.0):
    if not line_started:
        strands.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
        line_started=true
    var ul=Vector2(0,band)
    var ur=Vector2(1,band)
    var bl=Vector2(0,band+1)
    var br=Vector2(1,band+1)
    vertex(a,ul,color)
    vertex(b,ur,color)
    vertex(c,br,color)
    vertex(c,br,color)
    vertex(d,bl,color)
    vertex(a,ul,color)
    triangles+=2

func dot_light(point:Vector3,size:float,color:Color,scale_y=1.):
    var x=camera.basis.x*size
    var y=camera.basis.y*size*scale_y
    quad(point-x-y,point+x-y,point+x+y,point-x+y,color,2.)

func surface(at:Vector2,h:float)->Vector3:
    return Vector3(at.x,maxf(.024,Wild.soil(at))+h,at.y)

func ring(at:Vector2,radius:float,width:float,h:float,color:Color,resolution:int=36):
    if radius<=0 or color.a<.02:return
    var outer:Vector3
    var inner:Vector3
    for i in range(resolution+1):
        var d=Wild.dir(TAU*i/resolution)
        var a=surface(at+d*(radius+width),h)
        var b=surface(at+d*maxf(.004,radius-width),h)
        if i>0:quad(outer,a,b,inner,color)
        outer=a;inner=b

func lane(a:Dictionary):
    var axis=Wild.dir(a.yaw)
    var cross=axis.orthogonal()
    var d=7.2 if a.boss or a.role=="giant" else 4.37
    var width=.61+.337*a.size
    var hot=1.-clampf(a.tell_left/maxf(.01,a.tell_total),0.,1.)
    var outer:Vector3
    var inner:Vector3
    for j in range(12):
        var p=a.pos+axis*(j/11.)*d
        var l=surface(p+cross*width,.226)
        var r=surface(p-cross*width,.226)
        if j>0:
            quad(outer,l,r,inner,Color(ALARM,.127+.413*hot))
            var delta=Vector3(cross.x,0.,cross.y)*.119
            quad(outer-delta,l-delta,l+delta,outer+delta,Color(ALARM,.64))
            quad(inner-delta,r-delta,r+delta,inner+delta,Color(ALARM,.64))
        outer=l;inner=r
    var tip=a.pos+axis*(d*hot)
    ring(tip,width*.41,.112,.23,Color(ALARM,.802),12)

# The open foot of each gate follows the bank. The illuminated arc is
# perpendicular to the incoming run and the wake points to the next gate.
func gate(i:int,at:Vector2,t:float):
    var active=i==w.trial.gate
    var previous=w.course[i-1] if i else w.sites.tide.pos
    var face=at-previous
    var axis=face.normalized()
    var plane=axis.orthogonal()
    var x=Vector3(plane.x,.0,plane.y)
    var center=surface(at,1.086)
    var y=Vector3.UP
    var col=GOLD if active else GREEN
    var n=48 if active else 26
    var r=2.141
    var tempo=.0 if Wild.settings.reduce_motion else t
    var last_a:Vector3
    var last_b:Vector3
    var start=asin(1.35/r)
    for j in range(n+1):
        var a=lerpf(-start,PI+start,float(j)/n)
        var d=x*cos(a)+y*sin(a)
        var tip=center+d*r
        var pulse=.824+.147*cos(5.*a-3.971*tempo)
        var p=tip+d*(.117 if active else .074)
        var q=tip-d*(.117 if active else .074)
        if j>0:
            quad(last_a,p,q,last_b,Color(col,pulse if active else .304))
        if active and j%4==2:dot_light(tip,.132,Color(GOLD,pulse*.58))
        last_a=p
        last_b=q
    if not active:return
    ring(at,r,.137,.084,Color(GOLD,.573))
    for side in [-1.,1.]:
        var root=surface(at+plane*r*side,.059)
        dot_light(root,.42,Color(GOLD,.744),1.714)
        var stripe=x*.12
        quad(root-stripe,root+stripe,root+stripe+y*3.75,root-stripe+y*3.75,Color(GOLD,.456),4.)
    var point=center+y*(r+.36)
    dot_light(point,.21,Color(GOLD,.794))
    if i==w.course.size()-1:return
    # Past the current gate, leave the next approach visible through it.
    var travel=w.course[i+1]-at
    if travel.length()<3.12:return
    var right=travel.normalized().orthogonal()
    var step=travel.normalized()
    for marker in 3:
        var head=at+step*(2.16+marker*.93)
        var fade=.39+.317*cos(tempo*5.138-marker*1.781)
        if Wild.settings.reduce_motion:fade=.48
        for side in [-1.,1.]:
            var target=head+right*side*.506-step*.445
            quad(surface(head,.097),surface(target,.097),surface(target-step*.23,.097),surface(head-step*.23,.097),Color(GOLD,fade))

func best_run(trial:Dictionary):
    if not shown or not trial.has("ghost") or trial.ghost.size()<2:return
    var points:PackedVector3Array=trial.ghost
    var current:int=trial.ghost_index
    var glint:Vector3=trial.ghost_pos+Vector3.UP*.275
    var far=mini(points.size()-1,current+31)
    var motion=not Wild.settings.reduce_motion
    var left=Vector3.ZERO
    var right=Vector3.ZERO
    var begin=maxi(0,current-23)
    var k=0
    var last_point=Vector3.ZERO
    for j in range(begin,far+1):
        var position=points[j]+Vector3.UP*.16
        if k>0 and last_point.distance_squared_to(position)<.001:continue
        var axis=points[mini(points.size()-1,j+1)]-points[maxi(0,j-1)]
        if axis.length_squared()<.0001:continue
        var dist=absf(j-current)
        var strength=1.-smoothstep(.0,23. if j<current else 32.,dist)
        var thickness=.053+strength*.066
        var dir=axis.cross(camera.global_position-position).normalized()
        var a=position-dir*thickness
        var b=position+dir*thickness
        var alpha=strength*(.77 if j<=current else .316)
        if k>0 and alpha>.024:quad(left,a,b,right,Color(SKY,alpha))
        if j%4==0 and dist<14.:dot_light(position,.104,Color(SKY,alpha*.812))
        left=a
        right=b
        k+=1
        last_point=position
    if current>=points.size()-1:return
    var pulse=.09*sin(w.clock*4.518) if motion else 0.
    dot_light(glint,.475,Color(SKY,.58+pulse),1.92)
    dot_light(glint,.177,Color(Color.WHITE,.863),1.33)
    var stem=glint+Vector3.UP*1.328
    var width=camera.basis.x*.162
    quad(glint-width,glint+width,stem+width,stem-width,Color(SKY,.68),4.)

func path_marks():
    if not shown:return
    if not w.route.is_empty():
        var end=w.route.back()
        ring(end,.361,.079,.067,Color(GOLD,.634))
        var start=w.player.pos
        var total=0
        for p in w.route:
            var u=(p-start).normalized()
            var count=int(start.distance_to(p)/.77)
            for j in range(1,count+1):
                var q=surface(start+u*(j*.77),.151)
                dot_light(q,.092,Color(GOLD,.661))
                total+=1
                if total>20:return
            start=p
    if not w.near.is_empty() and w.live(w.near):
        var a=w.near
        var info=w.describe(a)
        var k=1.476 if a.tag in ["den","nest","site"] else .89*a.size if a.tag=="animal" else .611
        ring(a.pos,k,.06,.117,Color(info.color,.467+.091*sin(w.clock*2.43)),26)
    if w.scanned>0:
        var intensity=smoothstep(.0,.79,w.scanned)
        var age=w.scan_age
        var reach=w.sense_range
        for f in w.food_near(w.player.pos,reach):
            if f.timer>0:continue
            var ds=f.pos.distance_to(w.player.pos)
            if ds>reach or ds>age*reach:continue
            dot_light(Wild.point(f.pos,1.14),.135,Color(GOLD,intensity))

func encounters(t:float):
    var e=w.epic
    if e.stage=="slam" and (Wild.settings.hud=="Full" or Wild.settings.reduce_motion or Wild.settings.quality=="Performance"):
        var decay=1.-smoothstep(.841,1.,e.time)
        var surf=Color("f6dbb5")
        ring(e.threat,e.pulse,.373,.148,Color(surf,.63*decay),114)
        ring(e.threat,e.pulse*.973,.162,.079,Color(ALARM,.313*decay),96)
    if e.stage=="inhale" or (e.stage=="sweep" and not e.hit):
        # The gold edge reaches the red rim on impact, after flight.
        var ready=e.time*.773 if e.stage=="inhale" else lerpf(.773,1.,clampf(e.time/e.Pose.STONE_TIME,.0,1.))
        ring(e.threat,e.STONE_RADIUS,.246,.103,Color(ALARM,.367+ready*.412),48)
        ring(e.threat,e.STONE_RADIUS*ready,.13,.127,Color(GOLD,.49+ready*.377),48)
    if e.visible_clue and e.eligible(w) and w.scanned>0. and w.player.pos.distance_to(e.BANK)<44.:
        ring(e.BANK,1.481+.053*sin(t*3.21),.078,.126,Color(GOLD,.713),34)
    for j in range(w.shocks.size()):
        var shock=w.shocks[j]
        if shock.radius<.0:continue
        ring(shock.pos,shock.radius,.391,.128,Color(ALARM,.739),64)
        ring(shock.pos,shock.radius,.083,.267,Color(GOLD,.896),64)
        ring(shock.pos,shock.radius*.96,.147,.413,Color(ALARM,.383),54)
    for a in w.awake:
        if a.mode=="dead":continue
        if a.telegraph=="charge":lane(a)
        elif a.telegraph=="wave":
            var r=1.-a.tell_left/maxf(.021,a.tell_total)
            ring(a.pos,2.416,.361,.224,Color(ALARM,.612))
            ring(a.pos,1.016+1.4*r,.166,.287,Color(GOLD,.74))
    if w.trial.get("site")=="tide":
        best_run(w.trial)
        for i in range(w.trial.gate,mini(w.course.size(),w.trial.gate+4)):
            gate(i,w.course[i],t)
    var job=w.ranges.job
    if not job.is_empty():
        var den=job.home
        ring(den.pos,1.981,.137,.132,Color(GREEN,.553))
        for q in job.sites:
            var at=surface(q.pos,.314)
            if q.type=="fall":
                dot_light(at,.53,Color(FIRE,.932))
                var x=camera.basis.x*.571
                quad(at-x,at+x,at+x*.387+Vector3.UP*4.871,at-x*.387+Vector3.UP*4.871,Color(GOLD,.541),4.)
                ring(q.pos,.821,.223,.136,Color(FIRE,.48))
                for i in 8:
                    var phase=t*.579+i*.3184
                    dot_light(at+Vector3(sin(i*7.14)*.451,fposmod(phase,1.891),cos(i*6.81)*.384),.093,Color(GOLD,.861))
            else:
                ring(q.pos,1.574,.168,.127,Color(GOLD,.57))
                dot_light(at+Vector3.UP*1.027,1.484,Color(GOLD,.217))
    meteor()

func rising_air(flight):
    # Hairline tracers reveal the updraft. Flat russet seed wings catch
    # the sun inside them. Depth testing leaves the birds and terrain intact.
    var now=flight.age
    var low_speed=.42 if Wild.settings.reduce_motion else 1.
    var arc=now*low_speed
    var first=maxi(0,flight.index-1)
    for n in range(first,mini(flight.RISES.size(),flight.index+2)):
        var center=flight.current(n,now)
        var gap=center.y-w.player.pos.y
        if gap<-13. or gap>148.:continue
        var origin=Vector3(center.x,flight.curve(flight.FLOOR,center.y),center.y)
        var next=n==flight.index
        var gain=smoothstep(-13.,-2.,gap)*(1.-smoothstep(92.,148.,gap))*(1. if next else .46)
        var radius=flight.WIDTH+(3.2 if Wild.settings.difficulty=="Story" else .0)
        for row in 6:
            var height=19.+2.16*cos(row*23.11)
            var theta=row*1.12+arc*.634
            var last=Vector3.ZERO
            for i in 16:
                var u=i/15.
                var at=theta+u*2.84
                var span=radius*(.67+.16*sin(row+2.2*u))
                var v=origin+Vector3(span*cos(at),(u-.543)*height+1.57*sin(row*.682+arc*.61),span*sin(at))
                var wide=(.074+.0034*absf(gap))*sin(PI*u)*smoothstep(2.7,9.4,v.distance_to(camera.global_position))
                var offset=camera.basis.x*wide
                if i>0:
                    var shade=Color("fbe3b2" if row%2==0 else "c6eced",gain*(.34+.42*cos(row*.39+u))*sin(u*PI))
                    quad(last-offset,last+offset,v+offset,v-offset,shade)
                last=v
        for i in (49 if low else 82):
            var seed=i*5.341+13.*n
            var radius_seed=radius*(.48+.54*absf(cos(3.58*i)))
            var angle=arc*(.41+.286*sin(seed*2.04))+seed
            var rise=fposmod(arc*(.146+.036*cos(seed))+i*.2174,1.)
            var pos=origin+Vector3(cos(angle)*radius_seed,21.*rise-11.,sin(angle)*radius_seed)
            var proximity=smoothstep(2.4,10.4,pos.distance_to(camera.global_position))
            if proximity<.03:continue
            var width=(.169+.0021*maxf(gap,0.))*(1.+.42*sin(seed*1.74))
            var tilt=sin(angle+arc*1.59)
            var alpha=gain*proximity*smoothstep(.0,.14,rise)*(1.-smoothstep(.81,1.,rise))
            var edge=camera.basis.x*width
            var step=Vector3.UP*width
            var color=Color("fcdb93" if i%5!=0 else "fff7d9",alpha*.94)
            quad(pos-edge,pos+step*.33,pos+edge+step*tilt,pos-step*.21,color,6.)
            dot_light(pos,width*.86,Color(color,.67*alpha))

func meteor():
    if not w.ranges.comet.is_empty():
        var a=w.ranges.comet
        var line=Vector3(-16.,21.,5.331)
        var at=surface(a.pos,.211)+line*a.time
        dot_light(at,2.13,Color(GOLD,.976))
        var left=camera.basis.x*.774
        quad(at-left,at+left,at+left+line*.823,at-left+line*.823,Color(FIRE,.713),4.)

func step(dt:float,actors=null):
    if camera.photo:dt=.0
    lamps.step(w,actors.hero if actors else null,weather,camera.photo,dt)
    if pollinators:pollinators.step(dt,actors.hero if actors else null)
    if actors:tracks.step(w,actors,dt,weather.rain,shown and not camera.photo)
    atmos()
    var t=w.clock
    strands.clear_surfaces()
    line_started=false
    triangles=0
    for i in range(ripples.size()-1,-1,-1):
        var p=ripples[i]
        p.age+=dt
        if p.age>=p.life:ripples.remove_at(i);continue
        if camera.photo:continue
        var a=p.age/p.life
        var radius=p.radius*(1.-pow(1.-a,1.427))
        var quiet=p.get("quiet",false)
        var width=(.073 if quiet else .131)+.007*radius
        var alpha=(.271 if quiet else .671)*(1.-smoothstep(.261,1.,a))
        ring(p.at,radius,width,.033 if quiet else .122,Color(p.color,alpha),clampi(int(radius*6.),18,92))
    for i in range(particles.size()-1,-1,-1):
        var p=particles[i]
        p.age+=dt
        if p.age>=p.life:particles.remove_at(i);continue
        p.v.y-=dt*p.gravity
        p.p+=p.v*dt
        var x=p.age/p.life
        var size=p.r*(1.+x*1.761 if p.type=="dust" else 1.-x*.299)
        var col=Color(p.c,(.29 if p.type=="dust" else .921)*(1.-smoothstep(.5,1.,x)))
        dot_light(p.p,size,col,1.53 if p.glow else .963)
        if p.glow:
            dot_light(p.p,size*2.183,Color(p.c,col.a*.277))
    moves(w.special)
    if not camera.photo:
        if w.tailwind.active:rising_air(w.tailwind)
        else:
            encounters(t)
            path_marks()
    elif w.ranges.comet:
        meteor()
    if line_started:strands.surface_end()


func moves(s):
    if s.projectile or s.trail_t>0.:
        var show=clampf(s.trail_t/.15,0.,1.)
        var trace=s.trace
        var scale=mini(9,trace.size())
        for i in range(1,scale):
            var prev=trace[i-1]
            var p=trace[i]
            var axis=(p-prev).normalized()
            var n=(camera.global_position-p).cross(axis).normalized()
            var strength=float(i)/maxi(1,scale-1)
            var span=n*lerpf(.016,.078,strength)
            var tint=Color("b7df53")
            tint.a=.931*strength*show
            quad(prev-span*.7,p-span,p+span,prev+span*.7,tint)
            if i%2 and strength<.85:
                var pos=p+Vector3.DOWN*.131*(1.-strength)+n*.045
                dot_light(pos,.046,Color(.49,.71,.124,show),1.142)
        if s.projectile:
            dot_light(s.projectile.pos,.19,Color(.474,.812,.09,.441))
            dot_light(s.projectile.pos,.122,Color(.71,.882,.127,.985))
            dot_light(s.projectile.pos,.09,Color(.969,1.,.523,.941))
    if s.burst>0.:
        var age=.467-s.burst
        for j in 9:
            var d=Wild.dir(j*2.417)
            var v=Vector3(d.x,1.08+.14*j,d.y)*(1.+.49*cos(j*2.18))
            var point=s.splash+v*age-Vector3.UP*6.76*age*age
            if point.y>Wild.soil(Wild.pos(point)):dot_light(point,.067,Color(.701,.897,.186,.952*smoothstep(.0,.39,s.burst)),1.24)

