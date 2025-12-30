extends RefCounted
# The field of heavy bucklers on the Colossus uses its own anatomical
# stations, independent of world size or pose. A plate is thickest over
# the mobile joint. The free edge curls outward under a projecting spur.
const SLATE=Vector3(.146,.139,.143)
const GRIT=Vector3(.304,.267,.234)
const HONEY=Vector3(.468,.367,.221)
const BONE=Vector3(.679,.577,.433)
const LAYERS=[
    # Position toward free edge, radius, depth above muscle, spine relief.
    [Vector4(.0,.316,-.097,.0),Vector4(.078,.518,-.043,.023),
     Vector4(.126,.702,-.013,.033),Vector4(.212,.821,.014,.044),
     Vector4(.276,.921,.037,.053),Vector4(.344,.989,.043,.06),
     Vector4(.435,1.,.061,.07),Vector4(.496,.947,.066,.081),
     Vector4(.532,.926,.086,.094),Vector4(.61,.883,.106,.11),
     Vector4(.684,.797,.122,.131),Vector4(.741,.664,.124,.14),
     Vector4(.812,.553,.147,.161),Vector4(.88,.455,.164,.163),
     Vector4(.937,.288,.19,.171),Vector4(.981,.114,.23,.157),
     Vector4(1.,.019,.287,.131)],
    [Vector4(.0,.31,-.095,.0),Vector4(.188,.772,.007,.036),
     Vector4(.345,1.,.043,.06),Vector4(.545,.91,.084,.094),
     Vector4(.688,.791,.121,.132),Vector4(.832,.524,.149,.161),
     Vector4(.938,.291,.193,.171),Vector4(1.,.023,.281,.132)],
    [Vector4(.0,.354,-.092,.0),Vector4(.348,.99,.042,.061),
     Vector4(.684,.811,.114,.127),Vector4(.892,.407,.171,.165),
     Vector4(1.,.026,.281,.137)]]
var s
var r
var lod:int
var dark:Vector3
var warm:Vector3
var cool:Vector3
var gold:Vector3
var silver:Vector3

func _init(sculpt):
    s=sculpt
    r=s.r
    lod=s.lod
    dark=s.dark.lerp(SLATE,.43)*.73
    cool=SLATE.lerp(GRIT,.274)
    warm=GRIT.lerp(s.coat,.122)*.91
    gold=HONEY.lerp(s.accent,.227)*.811
    silver=BONE.lerp(s.belly,.446)*.862

func grow():
    for i in r.legs.size():
        if r.legs[i].off or r.legs[i].hand:continue
        if r.colossus:
            sleeve(i)
            continue
        var front:bool=i>=r.legs.size()-2
        var size:=1. if front else .876 if i>=2 else .662
        for k in 3:
            # Distal-to-proximal imbrication over the wrist extensor.
            var lower:=.826-.109*k
            var lift:=.527+.181*k
            var a:=.673+.157*k
            plate(i,lower,lower-.184,a,1.014,size*lift,31+k)
            if lod!=2:
                plate(i,lower-.027,lower-.186,-.316+.132*k,.61,size*lift*.736,k+7,1)
        # The projecting elbow guard overlaps the front edge of the
        # lower arm. Smaller descending plates flank the inner tendon.
        plate(i,.577,.338,.096,1.168,size*1.196,13)
        plate(i,.494,.271,1.219,.823,size*.873,17)
        plate(i,.476,.283,-.987,.849,size*.961,19)
        # A second group anchored to the pectoral muscle reaches over
        # the acromion. Its spines point away from the animal's face.
        plate(i,.372,.127,-.047,1.121,size*1.122,23)
        plate(i,.352,.153,1.071,.812,size*.809,29)
        if lod!=2:
            plate(i,.326,.136,-.984,.669,size*.645,33,1)
            plate(i,.892,.754,.955,.844,size*.358,34,1)
        if front and lod!=2:
            plate(i,.88,.629,1.437,.713,size*.391,39,1)
            plate(i,.658,.517,1.847,.571,size*.42,48,1)
            plate(i,.582,.437,1.793,.56,size*.543,53,1)
            plate(i,.453,.263,1.898,.54,size*.587,57,1)
            plate(i,.421,.248,.576,.659,size*.951,59,1)
    # A hinged nuchal shield. The lateral rows taper into the masseter,
    # and the centre row picks up the seam in the armored brow.
    for k in 3:
        var front:=.987-.292*k
        var back:=maxf(.032,front-.424)
        plate(-1,front,back,.0,.721,.991,61+k)
        for side in [-1.,1.]:
            plate(-1,front-.068,back-.057,side*.714,.579,.817,71+k)
            if lod!=2:plate(-1,front-.094,back+.014,side*1.241,.446,.554,81+k,1)

func phase(leg:int,u:float,a:float)->Array:
    if leg<0:
        var station:=clampf(u,.0,1.)
        var p:Vector3=r.neck_point(station,a)
        var section:Vector4=r.throat_section(station)
        var pitch:=Basis(Vector3.RIGHT,r.throat_pitch(station))
        var n:Vector3=(pitch*Vector3(section.w*sin(a),section.x*cos(a),.0)).normalized()
        return [p,n,r.binding("neck",station)]
    var q=r.leg_point(leg,u,-a*r.legs[leg].side)
    var n:Vector3=(q[0]-q[2]).normalized()
    return [q[0],n,q[1]]

func plate(leg:int,start:float,end:float,angle:float,arc:float,size:float,id:int,detail:int=0):
    if leg<0 and r.colossus:
        nuchal(start,end,angle,arc,size,id,detail)
        return
    if not r.colossus:
        size*=clampf(r.g.limb*sqrt(r.g.form.bulk)*.582,.234,.946)
    var base:int=s.verts.size()
    var level:=mini(2,lod+detail)
    var n:int=[18,10,6][level]
    var steps:Array=LAYERS[level]
    var seed:=2.375*id+.084*leg
    var chip:=.672+.142*cos(seed*1.031)
    var tip:=warm.lerp(cool,.43+.323*cos(seed))
    var root:=SLATE.lerp(s.dark,.36)
    var out:=.172*sin(seed*1.362)
    # Build a sparse grid of anatomical carriers. Interpolate subsegments
    # around each arc, reserving full resolution for the silhouette.
    var bands:=6 if level==0 else 4
    var hubs:Array=[]
    var mids:Array=[]
    for item in steps:
        var row:Vector4=item
        var t:=row.x
        var u:=lerpf(start,end,t)
        var reach:=(row.y+.089*(1.-smoothstep(.0,.122,t))+.018*smoothstep(.897,1.,t))*arc
        var skew:=out*t
        if leg<0:
            skew=.018 if angle==0. else .258*t*signf(angle)
        var center:=angle+skew
        hubs.clear()
        mids.clear()
        var bind:Vector3
        for j in bands+1:
            var x:=float(j)*2./bands-1.
            var carrier=phase(leg,u,center+reach*x)
            hubs.append(carrier[0])
            mids.append(carrier[1])
            bind=carrier[2]
        if t>.441 and ((id==32 and leg<2) or id==17):
            # The hock scale and elbow guard cross the line of maximum
            # bend. Their buried bases follow the skin. Ease the free
            # lips toward the socket through a running stride.
            var seat:=t-(.779 if id==32 else .521)*pow(t-.441,1.5)
            bind=r.leg_point(leg,lerpf(start,end,seat),.0)[1]
        var tail:=smoothstep(.49,1.,t)
        var distal:=smoothstep(.8,.999,t)
        var apron:=1.-smoothstep(.26,.88,t)
        var depth:=size*(.031+.034*sin(PI*t))
        var open:=1.-smoothstep(.807,1.,t)
        var basal:=1.-smoothstep(.0,.277,t)
        var peak:=.839+.135*cos(seed*1.415)
        var dye:=root.lerp(tip,smoothstep(.094,.61,t))
        var leading:=gold.lerp(silver,.091+.087*cos(1.921*seed))
        for j in n:
            var a:=TAU*j/n
            var sn:=-sin(a)
            var cn:=cos(a)
            var x:=absf(sn)
            var side:=smoothstep(.814,.998,x)
            var front:=smoothstep(-.175,.467,cn)
            var notch:=exp(-329.*(chip-t)*(chip-t))*(1. if sn>0 else .21)
            var tx:=.5+.499*sn*(1.-.079*x*notch)
            var edge:=clampi(int(tx*bands),0,bands-1)
            var f:=clampf(tx*bands-edge,.0,1.)
            var p:Vector3=hubs[edge].lerp(hubs[edge+1],f)
            var y:Vector3=mids[edge].lerp(mids[edge+1],f).normalized()
            var lines:=sin((23.36*t-6.265*sn)+1.188*seed)
            var grain:=.549*cos(sn*18.26-7.589*t)+.381*cos(15.29*sn+12.043*t+seed)
            var rise:=.5+.5*cos(t*46.47+5.73*x*x+1.731*grain)
            var keel:=1.-smoothstep(.0,.512,absf(sn+.061*grain))
            var exposed:=pow(maxf(.0,cn),.562)
            var ridges:=row.w*(.357+.514*keel+.106*grain)*exposed
            ridges-=.079*x*x*(.447+.553*apron)*(1.-.331*basal)
            ridges+=(.027*lines*notch+.012*grain+.014*rise)*(1.-.773*basal)
            var high:=(row.z+.034*basal+open*ridges+.139*tail*distal)*size*peak
            high+=signf(cn)*sqrt(absf(cn))*depth*(1.-.803*distal)
            var offset:=Vector3(.0,.0,-.239*tail*size)
            if leg<0:
                offset.z*=1.22
                high*=.76
            else:
                var heel:=.13+size*.052
                high*=.911
                offset.x+=r.legs[leg].side*heel*tail*size
            var wear:=clampf(.213*keel+.642*side+.589*distal+.221*rise-.139*grain,.0,.937)
            var c:=dye.lerp(leading,wear*(.484 if r.colossus else .617))*(.55+front*.354)
            c*=.888+.172*grain+.099*lines+.072*rise-.139*notch
            s.put(p+y*high+offset,y,c,bind,-7.,t,sn,3.,.031+.079*wear)
    # On opposite limbs the longitudinal ring winds in opposite directions.
    var flip:bool=leg>=0 and r.legs[leg].side>0
    s.row_indices(base,n,steps.size(),flip)
    s.row_normals(base,n,steps.size(),flip,true)

# Interlocked plates over the neural spines. Each broad shield carries a
# raised midrib. The two lateral rows diverge over the scapula, so there
# is room for the spurs of the forearm to pass underneath. Use the same
# ring order and paint coordinates as the other editable dorsal plates.
static func dorsal(shell,id:int,start:float,span:float,angle:float,breadth:float,size:float,hue:float,detail:int):
    var sculpt=shell.s
    var rig=shell.r
    var level:=mini(2,shell.lod+detail)
    var n:int=shell.SECTIONS[level]
    var steps:Array=shell.STATIONS[level]
    var base:int=sculpt.verts.size()
    var side:=signf(angle)
    var axle:=side==.0
    var small:=detail>0
    var station:=id%7
    var seed:=3.71*id+.931*side
    var proud:=1.-smoothstep(.71,6.01,station)
    var lip:Vector3=BONE.lerp(sculpt.belly,.49)
    var bed:Vector3=SLATE.lerp(sculpt.dark,.431)*hue
    var face:Vector3=GRIT.lerp(sculpt.coat,.135).lerp(SLATE,.351+.184*cos(seed))*hue
    var dark:=bed*.69
    var horn:=face.lerp(HONEY,.056)*(.789+.139*cos(seed*1.71))
    var reach:float=span*(.943+.185*shell.g.backSize)
    var depth:float=size*shell.scale*clampf(.821*rig.half,.63,1.257)*pow(shell.g.get("scuteDepth",1.),.53)
    var abrasion:float=shell.g.get("scuteEdge",.681)-.681
    # Interleave the median, paramedian and costal rows. The heaviest
    # shingles span the two scapular sockets just behind the neck.
    if axle:
        reach*=1.081
        breadth*=1.051
    elif small:
        reach*=1.21
        breadth*=1.182
        start-=.018
    else:
        start-=.026
        reach*=1.135
        breadth*=1.163
    if not rig.caudal.stub:reach=minf(reach,start+shell.tail_factor*.773)
    var notch:=.649+.163*sin(seed*4.991)
    var nick:=.748+.159*cos(seed*6.431)
    for sample in steps:
        var t:float=sample
        var v:=start-t*reach
        var row=shell.bed(v)
        var cs:Vector3=row[0]
        var right:Vector3=row[1]
        var up:Vector3=row[2]
        var radii:Vector2=row[3]
        var bind:Vector3=row[4]
        var u:float=row[5]
        var fan:=.346+.667*smoothstep(-.013,.492,t)
        fan*=1.-.194*smoothstep(.403,.881,t)
        fan*=pow(maxf(.023 if level==0 else .065,1.-pow(t,4.449)),.862)
        fan*=.991+.012*sin(24.183*t+seed)
        var skew:=.027*sin(seed+.616*t)
        var align:=angle+skew+side*(.173*t-.083 if not small else .216*t+.06)
        var growth:=smoothstep(.031,.552,t)
        var tip:=smoothstep(.711,1.,t)
        var cut:=smoothstep(.531,.993,t)
        var flare:=.791+.247*proud
        var withers:=.931+.071*sin(seed*3.655)
        var raise:=(-.049+.086*growth+.041*cut+.021*tip)*depth*flare
        var keel:=depth*(.008+.024*growth+.026*cut)*withers*flare
        var wall:=depth*(.012+.008*sin(PI*t))*(1.-.874*tip)
        # A coarser rim keeps its volume between widely spaced rings.
        if level==2:
            wall*=2.074+(5.617 if small else 2.388)*tip
            keel*=.742
        var stain:=dark.lerp(horn,smoothstep(.132,.644,t))
        var scar:=exp(-468.*(t-notch)*(t-notch))
        var split:=exp(-794.*(t-nick)*(t-nick))
        for j in n:
            var a:=TAU*j/n
            var turn:=-sin(a)
            var lift:=cos(a)
            var across:=turn*side if not axle else turn
            var x:=absf(turn)
            var edge:=smoothstep(.821,.997,x)
            var top:=smoothstep(-.11,.36,lift)
            var chip:=(scar if across>.0 else split)
            var flank:=.996-.061*chip*edge+.013*cos(24.99*t+seed+.551*across)*edge
            var ax:=align+turn*breadth*fan*flank
            var sn:=sin(ax)
            var cn:=cos(ax)
            var p:Vector3
            if v<.0:
                var m:Vector3=rig.caudal.cross_section(u,sn,cn)
                var off:=right*(sn*radii.x*m.x)+up*(cn*radii.y*m.y+m.z)
                p=rig.skin_sample("tail",1.-u/.931,sn,cn,cs,off)
            else:
                var m:Vector3=rig.muscle(u,ax)
                p=rig.skin_sample("body",u,sn,cn,cs,Vector3(sn*radii.x*m.x,cn*radii.y*m.y+m.z,.0))
            var normal:=right*sn+up*cn
            var rib:=1.-smoothstep(.011,.481,absf(across-.061*sin(4.483*t+seed)))
            var groove:=exp(-148.*(x-.547)*(x-.547))
            var raised:=keel*(.149+1.014*rib-.183*groove)*top*(1.-.969*tip)
            var undulate:=cos(38.26*t+5.841*x+seed)
            var score:=sin(12.39*across+.719*undulate+seed)
            var band:=wall*(signf(lift)*sqrt(absf(lift))+.096*undulate+.108*score-.21*edge*chip)
            var arch:=depth*(.011*growth-.016*x*x*fan+.013*proud*growth)
            var ledge:=raise+arch+raised+band
            if v<.0:ledge*=1.-.592*smoothstep(.0,.457,u)
            var polish:=clampf(.409*edge+.449*cut+.096*rib+.197*edge*chip,.0,.97)
            var color:=stain.lerp(lip,(.417+.382*abrasion)*polish)
            color*=.414+.584*top+.067*undulate+.094*score-.187*groove+.071*rib
            sculpt.put(p+normal*ledge,normal,color,bind,-7.,t,across,3.,.031+.078*polish)
    sculpt.row_indices(base,n,steps.size())
    sculpt.row_normals(base,n,steps.size(),false,level==2 or rig.caudal.kind!="taper" or shell.g.scuteDepth<.729)

# The giant's forearm carries oblique rows of horn plates over the
# extensor muscle. The embedded ends tuck under their neighbours'
# free edges. The side rows break at the elbow crease. The
# longest crest originates just above the olecranon, not at the wrist.
const SCUTES=[
    [.0,.094,.193,.277,.356,.435,.496,.557,.631,.704,.776,.839,.903,.951,.984,1.],
    [.0,.19,.364,.522,.686,.823,.928,.982,1.],
    [.0,.349,.611,.864,1.]]
const SCUTE_N=[20,12,8]

func sleeve(leg:int):
    var front:=leg>=4
    var back:=leg<2
    var radius:=.373 if back else .397 if front else .327
    var axis:=.734 if front else -.079 if back else .195
    var rate:=.921 if front else .841 if back else .814
    # Root, free edge, azimuth and half-width. The first two follow
    # the centreline of the arm, measured at rest.
    var primary=[
        Vector4(.993,.806,axis+.074,.607),
        Vector4(.893,.617,axis-.014,.649),
        Vector4(.781,.389,axis-.279,.779),
        Vector4(.667,.224,axis-.122,.807),
        Vector4(.436,.118,axis-.247,.774),
        Vector4(.263,.011,axis-.211,.719)]
    var span:float=clampf(r.g.backSize,.61,1.369)
    var factor:=clampf(float(r.legs[leg].thickness)/1.649,.328,1.164)
    var build:=radius*rate*factor*(.793+.179*span)
    for j in primary.size():
        var p:Vector4=primary[j]
        var height:=build*float([.371,.635,.913,1.231,.809,.739][j])
        lamella(leg,p.x,p.y,p.z,p.w,height,j)
    for j in 5:
        var reach:=.943-.163*j
        var apex:=1.-.127*absf(j-2)
        var start:=reach+.035-.011*sin(float(j)+leg*.694)
        var size:=build*apex
        if j!=4 or lod!=2:
            var pitch:=.272 if back else .302 if front else .276
            lamella(leg,start,start-pitch,axis-.981-.068*j,.566 if back else .598,
                size*.805,6+j,0 if j in [2,3] else 1)
        if j!=0 or front:
            lamella(leg,start-.055,start-(.328 if front else .295),axis+.923-.022*j,
                .483 if back else .506,size*.687,11+j,0 if front and j in [1,2] else 1)
    if lod==2:return
    # Small hinged scutes protect the basal edge of the deltoid. Leave
    # the inner fold of the elbow clear for deeply compressed poses.
    lamella(leg,.317,.105,axis+.681,.505,build*.657,16,1)
    lamella(leg,.218,.032,axis-1.036,.476,build*.569,17,1)
    if front:
        # Shorter fingers of horn protect the anterior aspect of the
        # radius. The final row tapers flat toward the wrist crease.
        for k in 3:
            var t:=.849-.233*k
            lamella(leg,t,t-.175,axis+1.419-k*.113,.314,build*(.399+.057*k),18+k,1)
        lamella(leg,.967,.772,axis-.523,.307,build*.394,21,1)

func position_at(leg:int,f:float)->float:
    var path:Array=r.leg_rings[leg]
    var from:float=path[2][5]
    var to:float=lerpf(path[16][5],path[17][5],.206)
    var p:=lerpf(from,to,clampf(f,.0,1.))
    for j in range(3,18):
        if p>path[j][5]:continue
        var w:=inverse_lerp(path[j-1][5],path[j][5],p)
        return lerpf(path[j-1][4],path[j][4],w)
    return .851

func lamella(leg:int,start:float,end:float,angle:float,arc:float,size:float,id:int,detail:int=0):
    var level:=mini(2,lod+detail)
    var n:int=SCUTE_N[level]
    var steps:Array=SCUTES[level]
    var base:int=s.verts.size()
    var main:=id<6
    end=maxf(.014,end)
    var spur:=id==3 or id==8
    var side:float=r.legs[leg].side
    var seed:=id*19.421+leg*5.839
    var old:=.5+.5*cos(seed+.637*leg)
    var origin:=dark*.72
    var face:=cool.lerp(warm,.132+.118*old)
    face=face.lerp(s.coat,.063)*(.753+.274*old)
    var rim:=silver.lerp(gold,.315+.273*old)
    var heel:=.739+.132*cos(seed*1.029)
    var fold:=.681+.113*sin(seed*.571)
    var reach:=(-.349 if main else -.279 if id<18 else -.162)*(.814+.372*old)
    var rel:=.968+.109*old
    var bands:int=[6,4,4][level]
    var hub:Array=[]
    var ends:Array=[]
    # Sink the foot of each plate a little farther on low-poly limbs.
    # The back of the flexed tarsus has the greatest change in radius.
    var settle:=.064 if lod==2 else .025
    if leg<2 and id in [6,12]:settle+=.017
    # Very slender limbs need a shallower socket at every resolution.
    var limb_radius:float=(.221 if leg<2 else .184)*r.legs[leg].thickness
    settle*=clampf(limb_radius*4.129,.163,1.)
    for sample in steps:
        var t:float=sample
        var u:=position_at(leg,lerpf(start,end,t))
        var rise:=smoothstep(.031,.481,t)
        var rake:=smoothstep(.307,1.,t)
        var lip:=smoothstep(.497,1.,t)
        var close:=smoothstep(.841,1.,t)
        var width:=.327+.673*smoothstep(.0,.411,t)-.119*smoothstep(.412,.894,t)
        width*=pow(maxf(.013 if level==0 else .033 if level==1 else .077,1.-pow(t,3.61)),.927)
        width*=.991+.009*sin(19.*t+seed)
        var center:=angle+reach*t+.059*sin(3.42*t+seed)
        var bind:Vector3
        hub.clear()
        ends.clear()
        for j in bands+1:
            var x:=float(j)*2./bands-1.
            var mark=phase(leg,u,center+arc*x*width)
            hub.append(mark[0])
            ends.append(mark[1])
            bind=mark[2]
        var raised:=(-.163+.241*rise+.164*rake+.019*lip)*size*rel
        raised-=settle*(1.-rise)
        var keel:=size*(.019+.106*rise+.029*rake)
        var flare:=size*(.039*lip+(.376 if spur and leg>=4 else .158 if spur else .031)*lip*lip)
        var wall:=size*(.063+.004*rise+.007*rake)*(.224+.795*width)
        if level==2:wall*=1.558
        var color:=origin.lerp(face,.183+.751*rise+.066*rake)
        var cut:=exp(-681.*(t-heel)*(t-heel))
        var chip:=exp(-697.*(t-fold)*(t-fold))
        for j in n:
            var phase_at:=TAU*j/n
            var x:=-sin(phase_at)
            var y:=cos(phase_at)
            var outer:=absf(x)
            var edge:=smoothstep(.843,.997,outer)
            var exposed:=smoothstep(-.139,.298,y)
            var nick:=edge*(cut if x>.0 else chip)
            var split:=smoothstep(.576,1.,outer)
            var flaw:=.021*sin(14.43*t+2.373*x+seed)*split-.099*nick*split
            var tx:=clampf((.5+.499*x*(1.+flaw))*bands,.0,float(bands))
            var k:=mini(int(tx),bands-1)
            var p:Vector3=hub[k].lerp(hub[k+1],tx-k)
            var normal:Vector3=ends[k].lerp(ends[k+1],tx-k).normalized()
            var rib:=1.-smoothstep(.036,.493,absf(x+.111*sin(2.641*t+seed)))
            var channel:=exp(-109.*(outer-.567)*(outer-.567))
            var arch:=1.+.088*outer*outer*(1.-.973*close)
            var stria:=sin(24.31*t+4.63*x*x+.83*seed)
            var streak:=cos(8.71*x+.377*stria+2.71*seed)
            var flute:=sin(17.47*x+.292*stria+seed)
            var ridge:=(.073+.713*rib-.137*channel+.052*flute)*keel*exposed*(1.-.991*close)
            var wear:=clampf(.823*edge+.138*rake+.093*rib+.374*nick,.0,1.)
            var c:=color.lerp(rim,.418*wear)
            c*=.367+.601*exposed+.082*stria+.042*streak+.168*rib-.206*channel+.062*flute
            var relief:=wall*(signf(y)*sqrt(absf(y))+.074*stria+.092*streak-.286*nick)
            var h:=raised*arch+ridge+relief+flare
            h+=size*.029*rise*width*outer*outer
            # A swept point projects over the thinner tissue behind
            # the arm. Reflect the lateral offset on the opposite side.
            var shift:=Vector3(.149*side,.129,-.489)*size*lip
            if id>=11:shift.z*=.262
            if id>=18:shift*=.611
            if leg<4 and id>=11:shift*=.61
            if leg<2:
                shift.z*=.049
                shift.y+=.038*size*lip
                shift.x+=.017*side*size*lip
            if leg>=4:shift.x*=1.726
            s.put(p+normal*h+shift,normal,c,bind,-7.,t,x,3.,.034+.087*wear)
    var flip:=side>.0
    s.row_indices(base,n,steps.size(),flip)
    s.row_normals(base,n,steps.size(),flip)

# The nuchal shields bridge the loose folds behind the jaw. Fit to
# the radius of the throat and slide the last pair onto the withers
# instead of carrying a free point through a flap of moving skin.
func nuchal(start:float,end:float,angle:float,arc:float,size:float,id:int,detail:int):
    var level:=mini(2,lod+detail)
    var n:int=[18,10,6][level]
    var steps:Array=LAYERS[level]
    var base:int=s.verts.size()
    var side:=signf(angle)
    var axial:=side==.0
    var seed:=2.374*id+side*.563
    var leading:=silver.lerp(gold,.284+.177*cos(.829*seed))
    var pigment:=cool.lerp(warm,.286+.194*sin(4.711*seed))
    var scale:float=clampf((r.shoulder_ring.w+r.collar_ring.w)*1.116,.369,1.603)
    var thickness:=size*scale
    var distance:float=r.collar_ring.z-r.shoulder_ring.z
    var bridge:float=distance/(2.*r.half)
    var margin:=.231 if axial else .189 if detail==0 else .169
    var joint:=1.-smoothstep(.279,.684,start)
    var space:=smoothstep(.193,.741,distance)
    thickness*=.882+.118*space
    arc*=.711+.289*space
    margin+=joint*space*(.104 if axial else .127)
    var nick:=.68+.129*cos(seed*.966)
    for sample in steps:
        var t:float=sample.x
        var v:=lerpf(start,end-margin,t)
        var throat:=v>=.0
        var u:=v if throat else 1.+bridge*v
        var ring:Vector4=r.throat_section(u) if throat else r.section(u)
        var centre:=Vector3(.0,ring.y,ring.z)
        var pitch:=Basis(Vector3.RIGHT,r.throat_pitch(u)*(.123+.138*space)) if throat else Basis.IDENTITY
        var fan:=.466+.564*smoothstep(-.008,.439,t)-.224*smoothstep(.366,.841,t)
        fan*=pow(maxf(.017 if level==0 else .049 if level==1 else .084,1.-pow(t,2.938)),.893)
        var fanning:=.105 if detail>0 else .244
        var bearing:=angle+side*fanning*t*(.717+.283*space)+.033*sin(seed+.628*t)
        var root:=smoothstep(.0,.464,t)
        var split:=smoothstep(.219,.986,t)
        var close:=smoothstep(.841,1.,t)
        var face:=dark.lerp(pigment,root)
        var raise:=thickness*(-.121+.229*root+.128*split+.077*close)
        raise+=thickness*joint*space*(.084*split+.059*close)
        var wall:=thickness*(.043-.014*space+.007*sin(PI*t))*(1.-.716*close)
        if level==2:
            wall*=1.443
            raise-=.043*(1.-root)
        var scar:=exp(-376.*(t-nick)*(t-nick))
        var bind:Vector3=r.binding("neck",u) if throat else r.binding("body",u,bearing)
        for j in n:
            var a:=TAU*j/n
            var x:=-sin(a)
            var y:=cos(a)
            var rim:=smoothstep(.746,.983,absf(x))
            var front:=smoothstep(-.143,.316,y)
            var tooth:=scar*rim*(.776+.193*x)
            var turn:=bearing+x*fan*arc*(.989-.083*tooth+.011*sin(seed+13.51*t))
            var sn:=sin(turn)
            var cn:=cos(turn)
            var offset:=pitch*Vector3(sn*ring.x,cn*ring.w,.0)
            var p:Vector3
            if throat:p=r.skin_sample("neck",u,sn,cn,centre,offset)
            else:p=r.skin_sample("body",u,sn,cn,centre,offset)
            var normal:=(pitch*Vector3(sn*ring.w,cn*ring.x,.0)).normalized()
            var line:=sin(5.738*x*x+31.37*t+seed)
            var grain:=cos(16.159*x+.328*line+seed)
            var keel:=1.-smoothstep(.096,.497,absf(x+.076*sin(seed+.746*t)))
            var channel:=exp(-147.*(absf(x)-.621)*(absf(x)-.621))
            var bed:=raise-thickness*(.022*x*x*fan)
            var ridge:=thickness*(.063+.056*split)*(.149+.866*keel-.104*channel)*front*(1.-.963*close)
            var high:=bed+ridge+wall*(signf(y)*sqrt(absf(y))+.083*line+.042*grain-.244*tooth)
            var wear:=clampf(.568*rim+.264*split+.113*keel+.237*tooth,.0,.987)
            var color:=face.lerp(leading,.378*wear)
            color*=.418+.536*front+.107*line+.083*grain+.11*keel-.196*channel
            var shift:=Vector3(.0,.041,-.289)*thickness*split
            shift.z-=.131*t*(1.-space)
            s.put(p+normal*high+shift,normal,color,bind,-7.,t,x,3.,.037+.079*wear)
    s.row_indices(base,n,steps.size())
    s.row_normals(base,n,steps.size())
