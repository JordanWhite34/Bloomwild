extends RefCounted
# Contour feathers sit on the living skin, distinct from a wing's primaries
# or a display crest. Their roots use the exact weights and brush angle of
# the host ring. The spare radial coordinate carries the length along the
# vane so wetting, marking and sculpt previews follow the same follicle.
var s
var g:Dictionary
var detail:int
var seedling=RandomNumberGenerator.new()
var spacing:float
var span:float
var reach:float
var density:float

func _init(sculpt):
    s=sculpt
    g=s.g
    detail=s.lod
    seedling.seed=5122919
    density=clampf(g.maneDensity,.066,1.84)
    reach=sqrt(g.quills)
    spacing=[.055,.12,.27][detail]/sqrt(density)
    # The Skin slider cuts the entire feather coat. Mane and quill
    # density retain their influence on crest and mantle independently.
    var haircut:=pow(clampf(g.furLength,.23,1.762)/.714,.531)
    span=[.117,.163,.187][detail]*(.506+.812*reach)*haircut

func grow():
    var n:int=s.ring_size
    var path:Array=s.ring_config
    var start:=2
    for row in range(start,path.size()-1):
        var layer:String=path[row][2]
        if layer=="head":break
        var t:float=path[row][3]
        var tail:=layer=="tail"
        var neck:=layer=="neck"
        if tail and (s.r.caudal.stub or t>.883 or (g.caudal=="rudder" and t>.329)):continue
        if neck and t>.872:continue
        var step:=4 if detail==0 else 3 if detail==1 else 2
        if (row-start)%step!=0:continue
        var collar:=.0
        var cover:=.0
        var fan:=.0
        if neck:collar=1.-smoothstep(.061,.892,t)
        elif tail:fan=smoothstep(.017,.697,t)
        else:
            collar=smoothstep(.623,.963,t)
            cover=1.-smoothstep(.059,.498,t)
        stamp(row*n,n,1.,collar,cover,fan,neck,tail,t)
    if detail<2:
        # A separate seed lets us change the short feathers that meet the
        # bill without altering the coat or the leg silhouettes.
        var state=seedling.state
        seedling.seed=3117
        auriculars(n,path)
        seedling.state=state
    if detail==2 and s.r.ground_pairs==0:return
    for region in s.surfaces:
        if not region.has("columns"):continue
        var i:int=region.part-1
        var l:Dictionary=s.r.legs[i]
        if l.off or l.hand:continue
        var cols:int=region.columns
        var rows:int=(region.end-region.begin)/cols
        for k in range(2,rows-2,1 if detail==1 else 2):
            var base:int=region.begin+k*cols
            var u:float=s.atlas[base*4]
            if u<.095 or u>.473:continue
            stamp(base,cols,2.+i,.0,.0,.0,false,false,u)

func stamp(row:int,n:int,layer:float,collar:float,cover:float,fan:float,neck:bool,tail:bool,t:float):
    var quarter:=int(n*.25)
    var width:float=s.verts[row+quarter].distance_to(s.verts[row+n-quarter])
    var high:float=s.verts[row].distance_to(s.verts[row+n/2])
    var count:=clampi(roundi((width+high)*1.57/spacing),2,n)
    var phase:=seedling.randf()
    var leg:=layer>1.5
    for k in count:
        var j:=roundi((k+phase+seedling.randf_range(-.22,.22))*n/count)%n
        var i:=row+j
        var sn:float=s.atlas[4*i+1]
        var cn:float=s.atlas[4*i+2]
        var crown:=smoothstep(-.024,.822,cn)
        var side:=absf(sn)
        if leg:
            if cn<-.223:continue
        elif cn<-.891:continue
        var p:Vector3=s.verts[i]
        var normal:Vector3=s.normals[i]
        var lengthwise:Vector3=s.verts[i+n]-s.verts[i-n]
        var around:Vector3=s.verts[row+(j+1)%n]-s.verts[row+(j+n-1)%n]
        var axis:Vector3=lengthwise.normalized()*(1. if leg else -1.)
        var length:=span*seedling.randf_range(.772,1.312)
        var down:=.11+.257*side
        var arc:=.0
        if leg:
            # The upper thigh continues the backswept contour of the
            # flank. At the knee, sweep the cuff along the shin.
            var drape:=smoothstep(.188,.342,t)
            var fore:float=sn*(1. if int(layer)%2==0 else -1.)
            axis=axis*(.323+.481*drape)+Vector3.FORWARD*(.917+.273*crown-.482*drape)
            down=.743+.236*fore
            arc=.92*(1.-drape)+.181
            length*=(1.016+.32*cn)*(1.-.789*smoothstep(.165,.451,t))
        elif neck:
            down*=.667
            length*=.426+.718*collar
            arc=.12+.139*collar
        elif tail:
            down*=.287
            length*=1.116+.178*crown+.513*fan
            length*=smoothstep(.082,.361,width+high)
            arc=.286*fan-.17
        else:
            length*=.958+.213*collar+.269*cover+.14*crown
            arc=.556*cover+.229*collar
        if not leg:length*=smoothstep(-.91,-.40,cn)
        if length<.024:continue
        var lateral:=seedling.randf_range(-.213,.213)
        var drift:=axis+Vector3.DOWN*down+around.normalized()*lateral
        if leg:
            var plane:=around.cross(lengthwise).normalized()
            if normal.dot(plane)>.021:normal=normal.lerp(plane,.659).normalized()
        if normal.length_squared()<.6:continue
        var direction:=drift.slide(normal).normalized()
        if direction.length_squared()<.5:continue
        var along:=normal.cross(direction).normalized()
        var under:Color=s.colors[i]
        var bone:=Vector3(s.bones[i*4],s.bones[i*4+1],s.weights[i*4+1])
        var base:=p-normal*minf(.0027,.031*length)
        var feather:=Vector3(under.r,under.g,under.b)
        var bright:=seedling.randf_range(.927,1.051)
        var broad:=minf(.728*spacing,length*(.129+.037*reach+.066*detail))
        var lean:=seedling.randf_range(-.188,.188)
        var lift:=seedling.randf_range(.091,.19)+.124*arc
        var tube:=Vector4(layer,s.atlas[i*4],sn,cn)
        vane(base,direction,along,normal,bone,tube,feather*bright,length,broad,lean,lift)

func vane(base:Vector3,dir:Vector3,axis:Vector3,n:Vector3,bone:Vector3,tube:Vector4,
        dye:Vector3,length:float,width:float,lean:float,lift:float):
    var start:int=s.verts.size()
    var steps:=3 if detail==0 and length>.118 else 2 if detail<2 else 1
    for k in steps+1:
        var t:=float(k)/steps
        if steps==3:t+=.085*sin(PI*t)
        var frame:=base+dir*(t*length)+n*(length*lift*t*(1.937-1.221*t))+axis*(lean*length*t*t)
        var wide:=width*(.81 if steps==1 else .139+.918*sin(PI*t)**.782)
        var fold:=n*(wide*(.137+.052*t))
        var reach_at:=1.+t*.4
        var u:=tube.z*reach_at
        var v:=tube.w*reach_at
        var pigment:=dye*(.876+.227*t)
        var surface:=(n-dir*(lift*(1.817-1.666*t))).normalized()
        if k==steps:
            s.put(frame,surface,pigment,bone,tube.x,tube.y,u,v,.731)
        else:
            var rake:=dir*(width*(.111+.121*t))
            var swing:=(axis*(.061*lean+.039)+dir*(.116+lean))*wide
            s.put(frame-axis*wide-fold-rake+swing,(surface-axis*.216).normalized(),pigment*.941,bone,tube.x,tube.y,u,v,.571)
            s.put(frame,surface,pigment*1.043,bone,tube.x,tube.y,u,v,.731)
            s.put(frame+axis*wide-fold-rake-swing,(surface+axis*.216).normalized(),pigment*.963,bone,tube.x,tube.y,u,v,.891)
    for k in steps:
        var a:=start+3*k
        if k==steps-1:
            s.indices.append_array(PackedInt32Array([a,a+1,a+3,a+1,a+2,a+3]))
        else:
            s.indices.append_array(PackedInt32Array([a,a+1,a+3,a+3,a+1,a+4,a+1,a+2,a+4,a+4,a+2,a+5]))

# Ear coverts sweep down and backwards from the cheeks. Narrow feathers
# wrap onto the sides of the raised throat and the sides of the crown.
# Leave the bill, nostrils, mouth and moving eyelids completely bare.
func auriculars(n:int,path:Array):
    var scale:float=s.r.size
    var size:=sqrt(scale)
    var density_step:=.036 if detail==0 else .063
    density_step/=sqrt(density)
    var gap:=maxi(2,roundi(3./sqrt(density)))
    var spacing_neck:=maxf(.016,density_step*.947)
    var last_y=Vector3.INF
    for row in range(2,path.size()-1):
        var layer:String=path[row][2]
        if layer!="neck" and layer!="head":continue
        var t:float=path[row][3]
        if layer=="neck" and t<.59:continue
        if layer=="head" and t>.411:break
        var cheek:=layer=="head"
        if not cheek and row%gap==1:continue
        var a:int=row*n
        var middle:Vector3=s.verts[a].lerp(s.verts[a+n/2],.5)
        var half_width:float=.5*s.verts[a+n/4].distance_to(s.verts[a+3*n/4])
        var height:float=.5*s.verts[a].distance_to(s.verts[a+n/2])
        if last_y.distance_to(middle)<spacing_neck*.557:continue
        last_y=middle
        var count=clampi(roundi((half_width+height)*3.14/density_step),6,n)
        var phase=seedling.randf()
        var region=1.-smoothstep(.272,.422,t) if cheek else smoothstep(.573,.924,t)
        for slot in count:
            var j=roundi((slot+phase+seedling.randf_range(-.27,.27))*n/count)%n
            var i:int=a+j
            var sn:float=s.atlas[4*i+1]
            var cn:float=s.atlas[4*i+2]
            if cheek and cn<-.07 and t>.278:continue
            if cheek and cn>.64 and t>.331:continue
            var cheekbone:=smoothstep(.017,.674,absf(sn))
            var crown:=smoothstep(.479,.975,cn)
            var width:=lerpf(.007,.018,cheekbone)
            var feather_len:float=span*seedling.randf_range(.43,.646)*(.467+.573*region)*size
            var quiff:=crown*smoothstep(.12,.618,reach)
            if not cheek:quiff*=smoothstep(.689,1.,t)
            else:quiff*=1.-smoothstep(.17,.376,t)
            feather_len*=1.+quiff*.756
            if cn<-.56:feather_len*=.697
            if feather_len<.018:continue
            var base:Vector3=s.verts[i]
            var normal:Vector3=s.normals[i]
            if normal.length_squared()<.99:continue
            var bias:=seedling.randf_range(-.127,.127)
            var axis:Vector3=(s.verts[i-n]-s.verts[i+n]).normalized()
            var slant:=Vector3.FORWARD*.414+Vector3.DOWN*cheekbone*.489
            var lateral:Vector3=s.verts[a+(j+1)%n]-s.verts[a+(j+n-1)%n]
            var direction=(axis+slant+lateral.normalized()*bias).slide(normal).normalized()
            if direction.length_squared()<.941:continue
            var blocked=false
            for eye in s.r.orbits:
                var socket:Vector3=eye.center
                if base.distance_squared_to(socket)<(.139*eye.radius+.019+.191*feather_len)**2:
                    blocked=true
                    break
            if blocked:continue
            var broad=minf(minf(.63*density_step,width*size),feather_len*.204)
            if broad<.0029:continue
            var drift:=seedling.randf_range(-.226,.226)
            var lift:=seedling.randf_range(.118,.217)+.167*quiff
            var chart:=Vector4(1.,s.atlas[i*4],sn,cn)
            var bone:=Vector3(s.bones[i*4],s.bones[i*4+1],s.weights[i*4+1])
            var pigment:Color=s.colors[i]
            var dye:=Vector3(pigment.r,pigment.g,pigment.b)
            dye*=seedling.randf_range(.887,1.134)
            var crosswise:=normal.cross(direction).normalized()
            var pad=minf(.0018,.033*feather_len)
            vane(base-normal*pad,direction,crosswise,normal,bone,chart,dye,feather_len,broad,drift,lift)

