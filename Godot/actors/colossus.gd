extends RefCounted
# Ridgeback Colossus. Body proportions use the same channels as editable
# animals. A broader pectoral girdle supports two extra weight-bearing arms.
const Design=preload("res://simulation/designs.gd")

static func genome()->Dictionary:
    var g=Design.clean(Wild.book.base)
    g.erase("relief")
    g.form.merge({"length":1.535,"bulk":1.381,"height":.979,"head":1.287,"tailSize":1.693,
        "crown":"bare","feet":"six","back":"plates","mouth":"nut","motif":"plain"},true)
    g.merge({"cranium":"shield","posture":"brute","coatType":"scales","neck":.964,"eyes":.889,
        "gaze":1.09,"skullWidth":1.228,"earType":"none","shoulder":1.297,"haunch":1.14,"limb":1.32,
        "forearm":1.474,"thigh":1.431,"pawSize":1.412,"legAngle":1.535,"mass":1.336,"toeSpread":1.33,
        "gait":"lumber","tailArc":-.566,"tailCurl":-.215,"tailSway":.706,"tailBase":1.294,"fanSize":.0,
        "quills":1.,"maneDensity":1.1,"backSize":1.153,"iris":"#d28a41","profile":-.062,
        "browSpace":.0,"hock":1.097,"clawSize":.948,"nose":"none","whiskers":.0,"brow":1.173,
        "throat":1.348,"frontLength":1.091,"backLength":1.,"stance":1.167,"jawOpen":1.396,
        "lipSize":1.047,"jaw":1.114,"pupil":"slit","vision":"paired","caudalWidth":1.121},true)
    Wild.style(g,["#56493e","#887353","#84715a"])
    g.spine=[
        {"lift":-.084,"width":1.,"ribHeight":.94},
        {"lift":.018,"width":1.084,"ribHeight":1.},
        {"lift":.039,"width":1.138,"ribHeight":1.08},
        {"lift":.022,"width":1.237,"ribHeight":1.103},
        {"lift":-.026,"width":1.238,"ribHeight":1.107}]
    g.joints=Design.Parts.Joints.clean([
        {"mode":"walk","sole":"rake","digits":4,"paw":1.093,"jointScale":1.12,"turn":.356},
        {"mode":"walk","sole":"rake","digits":4,"paw":1.287,"jointScale":1.123,"turn":.221},
        {"mode":"walk","sole":"rake","digits":4,"paw":1.143,"jointScale":1.084,"turn":.83}])
    g=Design.clean(g)
    g.dorsum="shingle"
    g.colossus=true
    g.ridgeBill=true
    g.bracers=true
    preload("res://actors/larynx.gd").native(g,"colossus")
    return g

static func girdle(pair:int,x:float,y:float,z:float,side:float,paw:float)->Array:
    var hip:=Vector3(x,y,z)
    var knee:=Vector3.ZERO
    var wrist:=Vector3.ZERO
    var tip:=Vector3.ZERO
    match pair:
        0:
            knee=Vector3(1.371*side,1.093,-1.044)
            wrist=Vector3(1.494*side,.628,-1.824)
            tip=Vector3(1.486*side,.094*paw,-1.717)
        1:
            knee=Vector3(1.727*side,1.059,-.224)
            wrist=Vector3(1.936*side,.568,-.568)
            tip=Vector3(2.156*side,.094*paw,-.456)
        _:
            knee=Vector3(1.568*side,1.067,.971)
            wrist=Vector3(2.089*side,.539,1.636)
            tip=Vector3(2.414*side,.094*paw,1.947)
    return [hip,knee,wrist,tip]

# Measure from the same neutral pose read by the editor. The stance is a
# span and set of proportions, not a replacement for limb controls.
static func articulate(k:int,g:Dictionary,j:Dictionary,hip:Vector3,side:int,paw:float)->Array:
    var p=girdle(k,hip.x,hip.y,hip.z,side,paw)
    var neutral:Vector3=[Vector3(.57354,1.314239,-.923526),Vector3(.61861,1.320167,.043109),Vector3(.773329,1.332646,1.009744)][k]
    var base:=Vector3(absf(hip.x),hip.y,hip.z)-neutral
    var width:float=clampf(g.legAngle/1.535,.444,1.317)
    var height:float=clampf(hip.y/neutral.y,.364,2.143)
    var length:float=clampf(g.form.length/1.535,.478,1.461)
    for i in range(1,4):
        var u:Vector3=p[i]
        var guide:float=1. if i==3 else .904 if i==2 else .643
        var span:float=.689*base.x+absf(u.x)*(1.+(width-1.)*guide)
        span+=j.bow if i==1 else j.heelSpan+.692*j.base if i==2 else j.base
        u.x=side*maxf(.073,span)
        u.z=hip.z+(u.z-neutral.z)*length
        if i==1:
            u.y=maxf(.174,u.y*height+j.lift*hip.y)
            u.z+=j.bend
        if i==2:
            u.y=maxf(.094*paw+.064,u.y*height+j.ankle*hip.y)
            u.z+=.718*j.reach+j.heel-(g.hock-1.097)*.29
        if i==3:u.z+=j.reach
        p[i]=u
    return p

static func claw_scale(k:int,g:Dictionary,j:Dictionary)->float:
    var nominal:float=[1.769,1.919,2.205][k]
    var edit:float=g.pawSize/1.412*j.paw/[1.093,1.143,1.287][k]
    return nominal*clampf(edit,.275,1.433)

# Radius and volume can vary without changing the muscle coordinates.
static func brace(rows:Array,pair:int,joints:Dictionary):
    var pectoral:float=[.963,1.,1.231][pair]
    var build=Vector2(1.187,1.301)*pectoral
    var carpus=Vector2(1.019,1.093)*pectoral
    var hip:Vector3=rows[3][0]
    var joint:Vector3=rows[8][0]
    var start:Vector3=hip-(joint-hip)*.68
    for k in range(3):rows[k][0]=start.lerp(hip,(k+.229)/3.229)
    for row in rows:
        var t:float=row[4]
        var fraction:=smoothstep(.257,.427,t)
        var shape:Vector2=build.lerp(carpus,fraction)
        # Retain the radius and ulna behind the elbow guard, including
        # the player's knee and calf edits. The elbow narrows into two
        # swellings of the common forearm flexors.
        var neutral:float=[1.12,1.084,1.123][pair]
        var joint_scale:float=joints.jointScale/neutral
        var elbow:=exp(-pow((t-.384)*11.693,2.))
        var calf:=exp(-pow((t-.581)*7.669,2.))
        var extension:=exp(-pow((t-.468)*11.167,2.))
        var tendon:=exp(-pow((t-.689)*12.795,2.))
        var bulge:float=1.+(joint_scale-1.)*.826*elbow+(joints.tendon-1.)*.887*calf
        shape*=Vector2(1.+.091*extension+.043*calf-.043*tendon,
                       1.+.063*elbow+.137*extension+.081*calf-.067*tendon)*bulge
        var wrist:=smoothstep(.742,.902,t)
        var root:=smoothstep(.0,.127,t)
        var muscle:=1.-.073*cos(19.*t+.312)-.162*smoothstep(.317,.627,t)
        var wrist_scale:float=1.+(.118 if pair<2 else .191)*smoothstep(.697,.81,t)
        row[1]=row[1].lerp(shape*muscle,root*(1.-wrist))*wrist_scale
