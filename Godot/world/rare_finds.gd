extends RefCounted
const Meshes=preload("res://world/rare_meshes.gd")
const PIECES=58
var sets={}
var swaying=[]
var branch=""
var trunk=Vector3.INF
var tilt=Basis.IDENTITY

func materialize(garden,k:String)->Dictionary:
    var find=MeshInstance3D.new()
    find.name="Find_"+k
    find.mesh=garden.template("meat") if k=="drifter" else Meshes.new().build(k)
    find.material_override=garden.kind_material("food")
    garden.add_child(find)
    var cloud=MultiMeshInstance3D.new()
    cloud.name="Drift_"+k
    var mesh=MultiMesh.new()
    mesh.mesh=Meshes.new().build(k,false)
    mesh.transform_format=MultiMesh.TRANSFORM_3D
    mesh.instance_count=PIECES
    mesh.visible_instance_count=0
    cloud.multimesh=mesh
    cloud.material_override=garden.kind_material("food")
    cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    garden.add_child(cloud)
    sets[k]={"item":find,"cloud":cloud}
    return sets[k]

# Capture only the moving tree's visible mesh and its shadow. Remember the
# batch slots on the CPU, so no per-frame scan or GPU readback is needed.
func gather(garden,w)->bool:
    var m=w.ranges.tracks.active.get("sentinel")
    if not m and not branch:return false
    var t=m.time+w.fauna_accum-m.release if m else 99.
    var live=m and t>-.32 and t<2.4 and w.ranges.rares.sentinel.mode==m.mode and not Wild.settings.reduce_motion
    if not live and not branch:return false
    var rebuild=live and not branch
    if rebuild:
        var tree=m.site.tree
        branch=garden.landmark(tree)
        trunk=Vector3(tree.x,tree.y,tree.z)
    var impact=.081*sin((t+.32)*10.1)*exp(-1.61*(t+.32)) if live else 0.
    tilt=Basis(Vector3.BACK,impact)
    for slot in swaying:
        var tr:Transform3D=slot[2]
        tr.basis=tilt*tr.basis
        slot[0].set_instance_transform(slot[1],tr)
    if not live:
        branch=""
        swaying.clear()
    return rebuild

func sway(group:MultiMesh,index:int,tr:Transform3D)->Transform3D:
    if tr.origin.is_equal_approx(trunk):
        swaying.append([group,index,tr])
        tr.basis=tilt*tr.basis
    return tr

# Use simulation time so feathers, airborne fruit and droplets stay suspended
# at the chosen instant when the player enters Photo mode.
func move(garden,w,p:Vector2):
    var tracks=w.ranges.tracks
    if not sets and not tracks.active and not tracks.finds and not tracks.falling:return
    for k in tracks.DELAY:
        var m=tracks.active.get(k)
        if m and w.ranges.rares[k].mode!=m.mode:m=null
        var drop=tracks.falling.get(k)
        var find=tracks.finds.get(k)
        var loose=drop or find and p.distance_squared_to(find.pos)<1071.
        var row=sets.get(k)
        if not row:
            if not m and not loose:continue
            row=materialize(garden,k)
        var hanging=m and k=="sentinel" and not m.released
        row.item.visible=loose or hanging
        row.cloud.visible=m!=null
        if m:drift(row.cloud.multimesh,m,w.fauna_accum)
        if hanging:row.item.transform=Transform3D(Basis.IDENTITY,m.site.from-Vector3.UP*.52)
        elif drop:fall(row.item,drop,w.p.elapsed)
        elif loose:row.item.transform=garden.transform_at(Wild.point(find.pos,-.014),find.size,find.angle)

func fall(item,m,now:float):
    var t=clampf(1.-(m.lands_at-now)/m.fall,0.,1.)
    var goal=Wild.point(m.site.land,-.014)
    var pos=m.site.from.lerp(goal,1.-(1.-t)*(1.-t) if m.kind=="drifter" else t)
    var angle=Wild.aim(m.site.dir)
    var roll=.0
    var scale=1.
    if m.kind=="redwind":
        pos+=Vector3(.63*sin(t*13.2),.13*sin(t*8.),.48*cos(t*8.7))*sin(t*PI)
        angle+=sin(t*11.5)*(1.-t)*4.
        roll=.94*sin(t*15.)*(1.-t)
    elif m.kind=="sentinel":
        var q=clampf(t/.76,0.,1.)
        pos=m.site.from.lerp(goal,q)
        pos.y=lerpf(m.site.from.y-.52,goal.y,q*q)
        if t>.76:pos.y+=.21*sin((t-.76)/.24*PI)
        angle+=TAU*(t-1.)
    else:
        pos.y+=4.*t*(1.-t)*(1.25 if m.kind=="leviathan" else .35)
        roll=.57*sin(t*TAU)
        angle+=2.14*(t-1.)
        scale=.96 if m.kind=="leviathan" else .84
    item.transform=Transform3D(Basis.from_euler(Vector3(.0,angle,roll)).scaled(Vector3.ONE*scale),pos)

func drift(group:MultiMesh,m,remainder:float):
    var t=m.time+remainder-m.release
    var water=m.kind=="leviathan"
    var dig=water or m.kind=="drifter"
    var first=t+1.02 if dig and t<-.14 else t
    var count=0
    var area=AABB()
    if first>-.14 and first<3.52:
        var n=PIECES if water else 37 if m.kind=="sentinel" else 24
        var wind=Vector3(m.site.dir.x,0.,m.site.dir.y)
        for i in n:
            var a=i*2.39996
            var u=cos(i*42.73)*.5+.5
            var v=sin(i*6.921)*.5+.5
            var age=first-.31*v+.093
            if age<=0.:continue
            var across=Vector3(cos(a),0,sin(a))
            var point:Vector3=m.site.from
            var size=.0
            var twist=Vector3(a+age*4.,age*5.+v,u*3.14)
            if water:
                var delta=across*age*(.922+2.83*u)-wind*age*1.47
                point+=delta
                var vy=4.21+4.48*v
                point.y+=age*(vy-6.21*age)
                if point.y<.04:continue
                size=.82+1.13*u
                twist=Vector3(atan2(delta.length(),(vy-12.42*age)*age),a,.0)
            elif m.kind=="sentinel":
                point+=across*(.12+1.39*u+age*.54)
                point.x+=age*.81+.34*sin(a+4.68*age)
                point.y+=.63*sin(3.41*age+a)-age*(.81+.94*v+.667*age)
                if point.y<Wild.soil(Wild.pos(point)):continue
                size=.82+1.29*v
            else:
                point=m.site.from if dig else m.site.from-wind*.54
                point.y=Wild.floor_at(Wild.pos(point))+.063+age*(1.84+3.72*u-5.87*age)
                point+=across*age*(1.72+1.73*v)
                if point.y<Wild.soil(Wild.pos(point)):continue
                size=.31+.58*v
            var tr=Transform3D(Basis.from_euler(twist).scaled(Vector3.ONE*size),point)
            group.set_instance_transform(count,tr)
            area=area.expand(point) if count else AABB(point,Vector3.ZERO)
            count+=1
    if count:group.custom_aabb=area.grow(.89)
    group.visible_instance_count=count
