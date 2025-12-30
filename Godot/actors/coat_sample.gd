extends RefCounted
# A portable approximation of the dry coat in linear RGB. This samples
# the same noise seed, markings, palette and wrinkle atlas used in the
# material, including custom strokes in the live atlas. A GLB viewer
# supplies its own lighting, shadows, wetness and post processing.
const Markings=preload("res://simulation/markings.gd")
var detail:Vector4
var zones:Vector4
var flecks:float
var tiles:PackedByteArray
var paint:Image
var leather:Image
var relief:Image
var rig
var pattern:String
var surface:String
var scale:float
var saddle:Vector3
var under:Vector3
var dims:Vector2i
var height_dim:Vector2i

func setup(r,canvas:Image=null,hide_image:Image=null,etch_image:Image=null):
    rig=r
    detail=Markings.pattern(r.g)
    zones=Markings.regions(r.g)
    flecks=Markings.flecks(r.g)
    surface=r.g.coatType
    pattern=r.g.form.motif
    scale=1./maxf(.1,r.g.patternScale)
    saddle=Wild.color3(r.g.form.accent)
    under=Wild.color3(r.g.form.belly)
    paint=canvas
    leather=hide_image
    relief=etch_image
    if leather:dims=leather.get_size()
    if relief:height_dim=relief.get_size()
    var rng=RandomNumberGenerator.new()
    rng.seed=1223195
    tiles.resize(256*256*4)
    for i in 256*256:tiles.encode_u32(i*4,rng.randi())

func grain(x:float,y:float)->float:
    # The shader already adds half a texel before sampling the tile.
    var u=floori(x)
    var v=floori(y)
    x=u+smoothstep(.0,1.,x-u)
    y=v+smoothstep(.0,1.,y-v)
    u=floori(x)
    v=floori(y)
    var a=(u&255)<<2
    var b=((u+1)&255)<<2
    var c=(v&255)<<10
    var d=((v+1)&255)<<10
    return lerpf(lerpf(tiles[c+a],tiles[c+b],x-u),lerpf(tiles[d+a],tiles[d+b],x-u),y-v)/255.

func spots(st:Vector2,z:float,y:float,x:float,spine:float,micro:float,crease:float,blotch:float,wash:float,section:float,coords:Vector4)->Vector2:
    var shift=detail.w
    var scatter=detail.z
    var spread=detail.y-1.
    var ripple=blotch*.581+crease*.168+micro*.043
    if pattern=="bands":
        var a=z*25.65*scale+1.42*sin(5.17*y-1.528*z)+x*8.948+1.161*blotch+.213*micro
        a+=shift*7.841+scatter*(blotch+crease*.451)
        var strength=clampf(.134+.81*spine+.684*wash-.267*absf(y),.0,1.)
        var wave=sin(a)+.288*sin(a*1.931+2.39*y)+.593*spread
        return Vector2(smoothstep(.24-strength*.613,.469-strength*.51,wave)*strength,
            smoothstep(.836,1.014,wave)*smoothstep(.45,.822,wash+spine*.28))
    elif pattern=="freckles":
        var k=grain(st.x*6.71*scale+.65*crease+1.02*blotch,st.y*6.71*scale+.34*blotch)
        k+=.239*spread+.181*scatter*ripple
        return Vector2(.872*smoothstep(.468,.592,k),smoothstep(.676,.784,k))
    elif pattern=="blaze":
        if section>1.5:return Vector2.ZERO
        var side=absf(coords.y)/maxf(1.,Vector2(coords.y,coords.z).length())
        var crosscut=sin(15.62*z+3.71*y+shift*10.14+1.381*blotch)
        var line=cos(z*4.36+shift*5.741)
        var field=grain(st.x*38.17+blotch,st.y*8.56+.193*crease)-.5
        var barb=.041*crosscut+.172*field+.055*micro+.093*crease
        var stripe=(.596*x/maxf(.36,rig.g.form.bulk)+.404*side)*scale+.121*blotch+.058*line+scatter*(barb-.096*ripple)+.31*shift-.272*spread
        var dorsum=smoothstep(-.132,.427,coords.z)
        var comb=smoothstep(.12,.47,wash+.262*crosscut+.471*crease+field*.499)
        var midrib=(1.-smoothstep(.16,.361,stripe))*lerpf(1.,.427+.579*comb,scatter)
        midrib+=.418*comb*smoothstep(.292,.517,stripe)*(1.-smoothstep(.531,.748,stripe))
        return Vector2(1.-smoothstep(.424,.681,stripe),midrib)*dorsum
    elif pattern=="marble":
        var marble=sin(13.9*scale*(st.y+.352*st.x+.286*blotch+.035*micro)+sin(x*21.+crease)+scatter*ripple)+.45*spread
        return Vector2(smoothstep(.1,.75,marble),smoothstep(.79,.99,marble))
    elif pattern=="rosettes":
        var at=st*Vector2(5.9,5.2)*scale+.17*Vector2(blotch,crease)+Vector2.ONE*(.068*micro)
        var center=at.floor()
        var radius=.619
        for j in range(-1,2):
            for k in range(-1,2):
                var idx=(((int(center.y)+j)&255)<<10)+(((int(center.x)+k)&255)<<2)
                var seed=Vector2(tiles[idx],tiles[idx+1])/255.
                var target=center+Vector2(k,j)+Vector2(.5,.5)+(seed-Vector2(.5,.5))*.671
                radius=minf(radius,at.distance_to(target))
        radius=(radius+.19*scatter*ripple)/(.997+.642*spread)
        return Vector2((1.-smoothstep(.292,.387,radius))*smoothstep(.08,.22,radius+.212*crease),
            .67*(1.-smoothstep(.094,.181,radius)))
    elif pattern=="saddle":
        var along=z+.71*shift
        var a=y+.321-.986*along*along+.193*blotch+.036*micro+.691*spread+.431*scatter*ripple
        return Vector2(smoothstep(-.1,.12,a),smoothstep(.064,.238,a))
    return Vector2.ZERO

func stroke(section:float,u:float,v:float)->Color:
    var rect=Rect2(0.,0.,2048.,768.) if section<1.5 else Rect2((roundi(section)-2)*340.,768.,340.,496.)
    var uv=rect.position+Vector2(.6,.6)+(rect.size-Vector2(1.2,1.2))*Vector2(u,v)
    return paint.get_pixel(clampi(floori(uv.x),0,2047),clampi(floori(uv.y),0,1263))

# The animated file has no island clock. Bake the night state onto a
# second UV set in rest space so the lights travel with the skinned body.
func radiance(p:Vector3,section:float)->Vector2:
    if section<=.37:return Vector2.ZERO
    var x=absf(p.x)
    var z=p.z/rig.half
    var y=(p.y-rig.core.y-rig.slope*clampf(z,-1.,1.))/rig.g.form.bulk
    var amount=smoothstep(-.428,-.18,y) if section<1.5 else smoothstep(-.748,-.241,y)
    amount*=(1.-smoothstep(-.37,.04,p.z-rig.head.z))*smoothstep(.153,.427,x+.161*p.y)
    if amount<.001:return Vector2.ZERO
    var st=Vector2(z+.176*x,y+.769*x)
    var micro=grain(st.x*117.,st.y*117.)-.5
    var crease=grain(st.x*25.,st.y*25.)-.5
    var blotch=grain(st.x*7.67+.176*crease,st.y*7.67+.176*crease)-.5
    var trail=.116+.182*sin(5.497*z)+.112*blotch
    var strand=Vector2((p.z+.23*x)*scale*5.317+4.*detail.w,(y-trail)*5.759)
    var row=floorf(strand.y+.5)
    if absf(row)>2.:return Vector2.ZERO
    strand.x+=.431*row+.127*crease
    var node=(strand+Vector2.ONE*.5).floor()
    var phase=fposmod(sin(node.dot(Vector2(21.24,18.781)))*931.342,1.)
    var center=strand-node
    center.y+=.163*(phase-.5)+.062*micro
    center.x+=.217*(phase-.5)
    var radius=(center*Vector2(.929,.831)).length()
    var span=(.167+.067*phase+.034*(detail.y-1.))/(1.+.466*absf(row))
    var tip=1.-smoothstep(span*.476,span*1.237,radius)
    var light=tip+.241*(1.-smoothstep(.0,.48,radius))
    amount*=1.-smoothstep(.38,2.879,absf(row))
    amount*=smoothstep(.096,.263,phase+.053*flecks+.031*blotch)
    return Vector2(clampf(amount*light*(.667+.283*phase),.0,1.),tip)

func pigment(color:Color,p:Vector3,section:float,coords:Vector4)->Color:
    var c=Vector3(color.r,color.g,color.b)
    if section< -7.5:return Color(pow(maxf(c.x,.015),2.12),pow(maxf(c.y,.015),2.12),pow(maxf(c.z,.015),2.12),.145)
    var x=absf(p.x)
    var z=p.z/rig.half
    var y=(p.y-rig.core.y-rig.slope*clampf(z,-1.,1.))/rig.g.form.bulk
    var st=Vector2(z+.176*x,y+.769*x)
    var micro=grain(st.x*117.,st.y*117.)-.5
    var crease=grain(st.x*25.,st.y*25.)-.5
    var blotch=grain(st.x*7.67+.176*crease,st.y*7.67+.176*crease)-.5
    var wash=grain(st.x*4.27+.17*crease,st.y*4.27+.17*crease)
    var rough=.603
    var axis=atan2(coords.y,coords.z)/TAU+.5
    if section>.37:
        var spine=smoothstep(-.19,.26,y)
        var taper=1.-smoothstep(-.37,.04,p.z-rig.head.z)
        var amount=(smoothstep(-.428,-.18,y) if section<1.5 else smoothstep(-.748,-.241,y))*taper
        var fitted=section>8.5 and section<10.5 and coords.w>.005 and coords.w<.26 and (coords.x>.00001 or absf(coords.y)>.00001)
        var limb=(section>1.5 and section<7.5) or fitted
        if surface=="hide" and section>1.5:
            var ankle=smoothstep(.371,.859,coords.x) if limb else .741
            c=c.lerp(under*.627,.537*ankle)
        var coal=(c*Vector3(.413,.441,.488)).lerp(Vector3(.067,.058,.068),.411)
        if pattern!="plain":
            var field=st+Vector2(detail.w*.727,detail.w*.123)
            var strength=.623 if pattern=="saddle" else .593 if pattern=="marble" else .732 if pattern=="rosettes" else .796 if surface=="hide" else .788
            if surface=="slick":strength*=.893
            var gap=1.-detail.z*(1.-smoothstep(.071,.511,wash+.42*crease+.079*micro))
            var force=amount*detail.x*gap
            var sable=pattern=="saddle" and surface=="fur"
            if sable:
                c=c.lerp(cape(c,z+.71*detail.w,coords,section,y,crease,blotch,micro),minf(1.15,detail.x*gap))
            else:
                var mark=spots(field,z,y,x,spine,micro,crease,blotch,wash,section,coords)
                c=c.lerp(coal,minf(1.,mark.x*force*.97*strength))
                c=c.lerp(saddle,minf(1.,mark.y*force*.817*strength))
            var dots=smoothstep(.779,.907,grain(field.x*16.4*scale+.4*blotch,field.y*16.4*scale+.4*blotch)+.196*micro)
            var specks=maxf(.0,flecks-1.) if sable else flecks
            c=c.lerp(saddle.lerp(under,.289),minf(1.,dots*force*.674*specks))
            if not sable and section<1.5:
                var edge=smoothstep(.255,.357,x+.033*sin(p.z*24.)+blotch*.062)
                var mask=smoothstep(-.41,.016,p.z-rig.head.z)*edge*detail.x
                c=c.lerp(coal,mask*.643)
                c=c.lerp(saddle,mask*smoothstep(.46,.87,wash+.31*crease)*.378)
        if zones!=Vector4.ZERO:c=patches(c,coal,p,section,coords,limb,micro,crease,blotch)
        if paint and section<7.5:
            var point=stroke(section,coords.x,axis)
            c=c.lerp(Vector3(point.r,point.g,point.b),point.a*.966)
        var h=.0
        if relief:
            var f=Vector2(-p.z+.306*x+.136*p.y,-p.y+.339*x-.236*p.z)
            f.x-=.176*cos(2.61*p.y+.682*p.z)
            f.y+=.111*cos(2.81*p.z+.879*p.y)
            var uv=(f*2.627+Vector2(.039*blotch,.027*blotch)).posmod(1.)*Vector2(height_dim)
            var tex=relief.get_pixel(int(uv.x)%height_dim.x,int(uv.y)%height_dim.y)
            h=(tex.b if surface=="fur" else tex.a if surface=="plumage" else tex.r if surface=="scales" else tex.g)-.5
        var texture_value=1.+.082*blotch+.042*crease+.033*micro+.193*h
        rough=.781 if surface=="fur" else .696 if surface in ["plumage","hide"] else .553 if surface=="scales" else .457
        if leather:
            var axis_y=p.y+.204*cos(2.51*p.z)+.322*p.x*p.x+.091*sin(.65*p.y-4.*p.z)
            var scale_factor=.713 if surface=="fur" else 1.
            var uv=Vector2((axis_y-.181*p.z)*.36,p.z*.422)+Vector2(.363,.363)
            uv=uv.posmod(1.)*Vector2(dims)
            var layer=leather.get_pixel(int(uv.x)%dims.x,int(uv.y)%dims.y)
            var grit=(.387*(layer.r-.5)+.413*(layer.g-.5)+.471*(layer.a-.5))*scale_factor
            texture_value+=.412*grit
            rough+=.133*(.456-layer.g)-.081*grit
        c*=texture_value
    else:
        c*=1.+.078*blotch+.083*micro+.036*crease
        rough=.421 if section<-.5 else .622
        if section< -6.5:rough=.533+.142*blotch
        if section< -6.5 and section> -7.5 and coords.z>3.5 and coords.w>3.69:
            var y_c=clampf((coords.w-4.)*4.,-1.,1.)
            var tip=smoothstep(.477,.907,coords.x+.023*blotch+.048*crease)
            var edge=(1.-smoothstep(-.964,-.787,coords.y))*smoothstep(.289,.516,coords.x)
            var fibers=grain(8.17*coords.x+1.492*crease,35.59*y_c+28.313*coords.y+3.827*coords.x)
            c=c*(1.+.092*(fibers-.5)+.029*y_c+.05-.104*tip)+Vector3(.067,.048,.032)*edge
            rough=.491-.181*tip-.073*edge-.081*micro
    return Color(pow(clampf(c.x,.014,1.),2.12),pow(clampf(c.y,.014,1.),2.12),pow(clampf(c.z,.014,1.),2.12),clampf(rough,.05,.98))


func cape(c:Vector3,along:float,chart:Vector4,section:float,y:float,crease:float,blotch:float,micro:float)->Vector3:
    var side=absf(chart.y)/maxf(1.,Vector2(chart.y,chart.z).length())
    var up=chart.z/maxf(1.,Vector2(chart.y,chart.z).length())+.262*(detail.y-1.)
    var streak=.036*blotch+.016*crease+.014*micro
    var stripe=up-.067-.224*sin(3.42*along-.437)-.174*along+streak
    var level=(.57+.191*smoothstep(.143,.516,up))*(.813+.234*absf(crease))
    if section>1.5:level*=1.-.48*smoothstep(-.56,.01,y)
    var tipped=c*Vector3(.588,.558,.603)+Vector3(.012,.011,.009)
    c=c.lerp(tipped,clampf(level,.0,1.))
    if section<1.5:
        var chest=1.-smoothstep(.981,1.368,along)
        var locus=(1.-smoothstep(.061,.31,absf(stripe+.041*side*side)))*smoothstep(.218,.698,side)*smoothstep(-1.49,-.803,along)*chest
        var beard=(1.-smoothstep(-.881,-.341,up))*smoothstep(.731,1.145,along)
        var eyebrow=(1.-smoothstep(.127,.423,absf(up-.416+streak)))*smoothstep(1.087,1.316,along)*smoothstep(.293,.776,side)
        c=c.lerp(saddle.lerp(under,.277)*.814,.786*locus)
        c=c.lerp(under,.471*beard+.489*eyebrow)
    return c*(1.026+.177*crease+.148*blotch+.089*micro)

func patches(c:Vector3,coal:Vector3,p:Vector3,section:float,chart:Vector4,limb:bool,micro:float,crease:float,blotch:float)->Vector3:
    var irregular=.054*crease+.078*blotch+.023*micro
    var weight=.0
    if section<1.5:
        var u=chart.x
        var up=chart.z/maxf(1.,Vector2(chart.y,chart.z).length())
        var side=absf(chart.y)/maxf(1.,Vector2(chart.y,chart.z).length())
        var ruff=smoothstep(.589,.712,u+irregular*.312)*(1.-smoothstep(.81,.899,u+irregular*.267))
        var shield=1.-smoothstep(-.534,.035,up+irregular*1.62+.063*sin(u*66.))
        var point=1.-smoothstep(.013,.094,absf(u-.671)+.111*side+irregular*.31)
        var tip=1.-smoothstep(.039,.095,u+irregular*.284+.009*up)
        var bar=smoothstep(.102,.111,u+irregular*.176)*(1.-smoothstep(.118,.137,u+irregular*.221))
        weight=zones.y*shield*maxf(ruff,point)*.81+zones.w*(tip*.906+bar*.519)
        if u>.723:
            var pos=(p-rig.eyes)/maxf(.06,rig.size)
            var path=pos.y-.161*pos.z+.113*pos.z*pos.z+irregular
            var stripe=1.-smoothstep(.049,.159,absf(path)+.043*absf(pos.z))
            var liner=(1.-smoothstep(.214,.507,absf(pos.z+.046)+irregular))*smoothstep(.141,.315,side)
            var brow=1.-smoothstep(.023,.083,absf(path-.134))
            var ink=zones.x*liner*(.923*stripe-.426*brow)
            weight=lerpf(weight,ink,minf(1.,(stripe+brow)*liner*absf(zones.x)*4.))
    elif limb:
        weight=.846*zones.z*smoothstep(.402,.681,chart.x+irregular+.031*chart.z)
    if absf(weight)<.000001:return c
    var dest=coal*Vector3(.794,.791,.879) if weight<.0 else (under*.951).max(c*Vector3(1.127,1.105,1.069))
    return c.lerp(dest,minf(1.,absf(weight)))

