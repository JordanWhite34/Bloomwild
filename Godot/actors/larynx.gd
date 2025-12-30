extends RefCounted
# The hyoid hangs beneath the cervical spine. It carries the same skin,
# hairs, feathers and placed ornaments as the rest of the neck. Two alar
# cartilages move the rims of the breathing openings with the air stroke.
const HYOID=70
const ALAR=71
const CENTER=.437
const NATIVE={
    "stalker":[.454,.252,.087,.674],"runner":[.112,.235,.143,.721],
    "brute":[.603,.442,.234,.644],"raptor":[.18,.336,.237,.543],
    "mippit":[.061,.183,.068,.845],"puffle":[.016,.217,.051,.893],
    "pipkin":[.108,.628,.369,.418],"glint":[.294,.877,.803,.46],
    "warden":[.59,.692,.327,.741],"grazer":[.616,.351,.139,.326],
    "cinder":[.387,.18,.129,.741],"tallow":[.37,.697,.482,.71],
    "solstice":[.581,.72,.527,.389],"redwind":[.067,.233,.126,.418],
    "sentinel":[.48,.286,.171,.491],"leviathan":[.347,.8,.403,.804],
    "zephyr":[.143,.637,.64,.361],"drifter":[.028,.176,.058,.839],
    "piper":[.149,.761,.397,.513],"colossus":[.431,.573,.187,.739]
}
const KEYS=["dewlap","airSac","gularColor","nostrilFlare"]
const PROFILES={
    "Tight":[.028,.056,.033],"Ruff":[.451,.321,.176],
    "Bellow":[.713,.96,.481],"Fan":[.931,.387,.879]
}

static func native(g:Dictionary,id:String):
    if id in NATIVE:
        var row:Array=NATIVE[id]
        for j in KEYS.size():g[KEYS[j]]=row[j]

var pivot:Vector3
var capacity:float
var length:float
var depth:float
var keel:float
var shade:float
var span:float
var alae:PackedVector3Array
var scale:float
var flare:float
var membrane:float
var drape:float

func _init(r):
    var g:Dictionary=r.g
    var start:Vector4=r.throat_section(.0)
    var end:Vector4=r.throat_section(1.)
    var mid:Vector4=r.throat_section(CENTER)
    length=Vector2(end.y-start.y,end.z-start.z).length()
    var radius=maxf(.03,minf(mid.x,mid.w))
    # A narrow neck can carry an elongated fold. Limit its length on
    # a horizontal skull that is nearly touching the shoulder girdle.
    var gap=maxf(.03,end.z-start.z)
    var limit=minf(radius,lerpf(gap,length,.471)*.715)
    limit=minf(limit,maxf(.012,(mid.y-mid.w)*1.014))
    limit=minf(limit,.361*gap)
    if r.creeping:limit*=.416
    if r.colossus:limit*=.691
    pivot=Vector3(0.,mid.y-.338*mid.w,mid.z)
    keel=g.get("dewlap",.157)
    membrane=g.get("airSac",.231)
    shade=g.get("gularColor",.084)
    span=mid.x
    depth=limit*(.593*keel+.047*membrane)
    capacity=limit*membrane
    drape=clampf(.831*gap/maxf(.01,mid.w),.1,1.)
    scale=r.size
    flare=g.get("nostrilFlare",.683)
    var muzzle=r.Muzzle
    for side in [-1.,1.]:
        var key:String=g.nose
        var p:Vector3=muzzle.BASES.get(key,Vector3(.1,.0,.593))
        if p.x==0.:p.x=.081 if key=="snub" else .091
        p.x*=side
        p=muzzle.naris(r,p,.131)
        var base:Vector3=r.head+r.size*muzzle.chamber(r,p)
        if r.contours:base+=r.organ_shift("nose",side)
        alae.append(base)

# Closed at both ends, with a pair of longitudinal slips either side of
# the central tendon. Reference the same metric in the mesh and on picks.
func planar(t:float,sn:float,cn:float)->Vector3:
    var x=(t-.438)*2.29
    var curve=maxf(.0,1.-x*x)
    curve*=curve*curve
    var ventral=curve*smoothstep(.023,.966,-cn)
    if ventral<=.0:return Vector3.ZERO
    var a=absf(sn)
    var arch=1.-smoothstep(.014,.638-.34*keel,a)
    var slip=exp(-81.*(a-.246)*(a-.246))
    var crease=exp(-257.*(a-.124)*(a-.124))
    var band=cos(t*TAU*5.+a*2.241)
    var y=depth*ventral*(.29+.671*arch+.126*slip-.081*crease+.025*band)
    var lateral=sn*ventral*depth*(-.223*arch+.334*slip+.073)
    var dye=ventral*(.352+.522*arch+.139*slip-.159*crease+.066*band)
    return Vector3(lateral,-y,dye)

func binding(t:float,cn:float)->Vector3:
    var u=smoothstep(.139,.967,-cn)
    var blend=smoothstep(-.051,.838,-cn)
    var center=.521-.084*blend
    var spread=(.131+.039*drape)*blend
    if spread<.0001 or absf(t-center)>=spread:
        # Drive the hinge blend back to its ordinary curve away from
        # the sac. Retain the original derivative at chest and skull.
        if t<center:
            var x=t/(center-spread)
            var normal=t/.521
            var eased=lerpf(normal,x,smoothstep(.0,.418,x))
            return Vector3(30,31,smoothstep(.0,1.,eased))
        var x=(1.-t)/(1.-center-spread)
        var normal=(1.-t)/.479
        var eased=lerpf(normal,x,smoothstep(.0,.418,x))
        return Vector3(31,1,1.-smoothstep(.0,1.,eased))
    var q=(t-center)/spread
    var v=absf(q)
    var w=1.-smoothstep(0.,1.,v)
    return Vector3(31,HYOID,w*u)

func color(ink:Vector3,dye:float,accent:Vector3,under:Vector3)->Vector3:
    var shade_side=clampf(shade*dye*1.231,.0,.927)
    return ink.lerp(accent.lerp(under,.117),shade_side)*(1.-.147*keel*dye)

func pulse(a,t:float,inhalation:float,listen:float=.0):
    var call=clampf(a.call_amt,.0,1.)
    var chew=clampf(a.browser.chew,.0,1.)
    var work=clampf(a.walking*a.run,.0,1.)
    var idle=(1.-a.walking)*(1.-call)*(1.-a.bite)
    var breath=.5+.5*inhalation
    if a.asleep:idle*=.457
    var light=Wild.settings.reduce_motion
    var breath_cycle=breath if not light else .42
    var held=(.044+.124*breath_cycle+.119*listen)*idle
    var wind=.113+.189*work
    var pant=wind*(.523+.477*sin(t*(6.416+2.47*work))) if not light else .083
    var air=smoothstep(.0,.733,call)*(.842+.158*call)
    var vibration=sin(t*19.36)*.023*air if not light else .0
    var voice=clampf(air+held+pant*a.walking+vibration,.0,1.043)
    var swallow=minf(.423,chew*.45)+.113*a.bite
    var lower=capacity*(.413*voice+.091*swallow)+depth*(.122*air+.072*chew)
    var width=capacity/maxf(.019,span)*.301*voice
    var height=capacity/maxf(.044,span)*.051*voice
    var shift=Vector3(0.,-lower,-.052*swallow*depth)
    a.pivot(HYOID,31,pivot,Vector3.ZERO,shift,Vector3(1.+width,1.+height,1.))
    var sniff=.0
    if not light and not a.asleep:
        var pulse_at=fposmod(t,5.173)
        sniff=.749*exp(-93.*(pulse_at-.318)*(pulse_at-.318))+.621*exp(-119.*(pulse_at-.578)*(pulse_at-.578))
    # Use the stronger of the two inhalations when a call lands on a sniff.
    sniff=maxf(sniff,.726*listen)
    var gain=flare*clampf(.184+.354*breath_cycle+sniff*idle+.54*work+.41*a.bite+.688*air,.0,1.51)
    if a.swimming:gain*=.287
    for j in 2:
        var side=1. if j else -1.
        var slide=Vector3(side*.0049,.0042,.0017)*(scale*gain)
        var size=Vector3(1.+.147*gain,1.+.212*gain,1.+.042*gain)
        a.pivot(ALAR+j,1,alae[j],Vector3.ZERO,slide,size)

