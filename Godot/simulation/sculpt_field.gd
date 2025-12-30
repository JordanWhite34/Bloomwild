extends RefCounted

# A little displacement field in the same material coordinates as the
# skin. The first sheet runs continuously from tail to muzzle. The next
# six wrap the legs. A stroke is a change to geometry, not a paint mark.
# Every sheet has a shared seam at -pi / pi. Each sample is one byte
# around neutral (128). Empty sheets have no save-game cost.
const WIDTH=256
const HEIGHT=96
const SIZE=WIDTH*HEIGHT
const COUNT=7
const ZERO=128
const UNIT=.00304
const VERSION="h1."
const TOOLS={"raise":"Raise","carve":"Carve","soften":"Smooth","erase":"Restore"}
const ENDPOINTS=[.0,.299,.705,.795,1.]
var sheets:Array[PackedByteArray]=[]
var mirror=true
var mode="raise"
var radius=.221
var strength=.64
var hardness=.34
var modified=false

static func unpack(code)->PackedByteArray:
    if not code is String or not code.begins_with(VERSION) or code.length()>SIZE*2:return PackedByteArray()
    var payload=code.substr(VERSION.length())
    if payload.length()<8 or payload.length()%4:return PackedByteArray()
    var size=payload.length()
    var end=size-(2 if payload.ends_with("==") else 1 if payload.ends_with("=") else 0)
    for i in end:
        var c=payload.unicode_at(i)
        if not ((c>=65 and c<=90) or (c>=97 and c<=122) or (c>=48 and c<=57) or c==43 or c==47):return PackedByteArray()
    var compressed=Marshalls.base64_to_raw(payload)
    if compressed.size()<4 or compressed.size()>SIZE+384:return PackedByteArray()
    if compressed[0]!=40 or compressed[1]!=181 or compressed[2]!=47 or compressed[3]!=253:return PackedByteArray()
    # Output length is fixed, including when loading shared blueprints.
    var raw=compressed.decompress(SIZE,FileAccess.COMPRESSION_ZSTD)
    if raw.size()!=SIZE:return PackedByteArray()
    return raw

static func clean(source)->Dictionary:
    var restored={}
    if not source is Dictionary:return restored
    for i in COUNT:
        var key=str(i)
        if not source.has(key):continue
        var raw=unpack(source[key])
        if raw.size()==SIZE and raw.count(ZERO)!=SIZE:restored[key]=source[key]
    return restored

func load_model(g:Dictionary):
    sheets.clear()
    var source=g.get("relief",{})
    for i in COUNT:
        sheets.append(unpack(source.get(str(i))) if source else PackedByteArray())
    modified=false

func save(g:Dictionary):
    var result={}
    for i in sheets.size():
        var sheet=sheets[i]
        if sheet.size()==SIZE and sheet.count(ZERO)!=SIZE:
            var compressed=sheet.compress(FileAccess.COMPRESSION_ZSTD)
            result[str(i)]=VERSION+Marshalls.raw_to_base64(compressed)
    if result:g.relief=result
    else:g.erase("relief")

static func fit_legs(g:Dictionary,six:bool):
    if not g.has("relief"):return
    # Sheet zero is the trunk. Hind limbs are 1/2, forelimbs are the
    # last pair. Inserting or removing middle limbs preserves the forepair.
    for lane in 2:
        var old=str((5 if six else 3)+lane)
        var new_key=str((3 if six else 5)+lane)
        g.relief.erase(new_key)
        if old in g.relief:g.relief[new_key]=g.relief[old]
        g.relief.erase(old)
    if g.relief.is_empty():g.erase("relief")

static func longitude(zone:String,u:float)->float:
    match zone:
        "body":return .299+.406*u
        "neck":return .705+.09*u
        "head":return .795+.205*u
        "tail":return .299*(.069+.931*u)
    return u

static func segment(zone:String)->int:
    if zone.begins_with("leg"):return 1+int(zone[-1])
    return 0

func sample(zone:String,u:float,sn:float,cn:float)->float:
    var sheet=sheets[segment(zone)]
    if sheet.is_empty():return 0.
    var uv=longitude(zone,u)
    var x=clampf(uv*(WIDTH-1),.0,WIDTH-1.001)
    var y=fposmod(atan2(sn,cn)/TAU+.5,1.)*HEIGHT
    var head=int(x)
    var low=head+(int(y)%HEIGHT)*WIDTH
    var high=head+((int(y)+1)%HEIGHT)*WIDTH
    var a=lerpf(float(sheet[low]),sheet[low+1],x-head)
    var b=lerpf(float(sheet[high]),sheet[high+1],x-head)
    var value=lerpf(a,b,y-int(y))-ZERO
    # Protect the inner eye socket and feather the end of each extremity.
    if zone=="head":
        value*=1.-.68*exp(-pow((u-.319)*8.3,2)-pow((cn-.173)*4.6,2))
    if zone.begins_with("leg"):value*=1.-smoothstep(.794,.933,u)
    return value*UNIT

static func metric(r,slot:int,uv:Vector2)->Vector2:
    var radius_estimate=.48
    var length=2.*r.half/.406
    if slot>0:
        var leg=r.legs[slot-1]
        length=(leg.upper+leg.lower+leg.heel.distance_to(leg.foot))/.87
        radius_estimate=lerpf(.217,.092,smoothstep(.16,.88,uv.x))*leg.thickness
    elif uv.x<.299:
        length=r.tail[3].distance_to(r.tail[0])/.291
        radius_estimate=.12+.191*uv.x/.299
    elif uv.x>.795:
        length=(r.head_span+.42*r.size)/.205
        radius_estimate=.327*r.size
    elif uv.x>.705:
        length=r.head.distance_to(r.neck)/.09
        radius_estimate=.336*r.g.throat
    else:
        var trunk:Vector4=r.section((uv.x-.299)/.406)
        radius_estimate=.5*(trunk.x+trunk.w)
    return Vector2(maxf(.9,length),TAU*maxf(.082,radius_estimate))

static func neutral()->PackedByteArray:
    var bytes=PackedByteArray()
    bytes.resize(SIZE)
    bytes.fill(ZERO)
    return bytes

func dab(slot:int,uv:Vector2,metres:Vector2,effort=1.)->bool:
    if slot<0 or slot>=COUNT:return false
    var span=(Vector2(WIDTH-1,HEIGHT)*radius/metres).max(Vector2(3.1,4.1))
    span.y=minf(span.y,HEIGHT*.496)
    var center=uv*Vector2(WIDTH-1,HEIGHT)
    var delta=absi(int(HEIGHT-2*center.y)) if mirror and slot==0 else HEIGHT
    var dual=mirror and slot==0
    var near_axis=dual and mini(delta,HEIGHT-delta)<ceili(2.*span.y+1.)
    var twin=(1+((slot-1)^1)) if slot>0 and mirror else -1
    var edited=false
    if near_axis:
        # Use the nearer of the two centres so a mirrored stroke is not
        # twice as deep along the spine or the underside.
        edited=stamp(slot,center,span,effort,true)
    else:
        edited=stamp(slot,center,span,effort,false)
        if dual or twin>=0:
            if stamp(slot if dual else twin,Vector2(center.x,HEIGHT-center.y),span,effort,false):edited=true
    modified=modified or edited
    return edited

func stamp(slot:int,c:Vector2,span:Vector2,effort:float,both:bool)->bool:
    var sheet=sheets[slot]
    if sheet.is_empty():
        if mode in ["soften","erase"]:return false
        sheet=neutral()
        sheets[slot]=sheet
    var original=sheet.duplicate() if mode=="soften" else sheet
    var changed=false
    var start_x=maxi(0,floori(c.x-span.x))
    var end_x=mini(WIDTH,ceili(c.x+span.x)+1)
    var start_y=0 if both else floori(c.y-span.y)
    var end_y=HEIGHT if both else ceili(c.y+span.y)+1
    var gain=strength*effort
    for j in range(start_y,end_y):
        var y=posmod(j,HEIGHT)
        var dy=absf(j-c.y)
        if both:
            var twin=absf(j-(HEIGHT-c.y))
            dy=minf(minf(dy,HEIGHT-dy),minf(twin,HEIGHT-twin))
        var d2=dy*dy/(span.y*span.y)
        if d2>=1.:continue
        for i in range(start_x,end_x):
            var d=sqrt(d2+(i-c.x)*(i-c.x)/(span.x*span.x))
            if d>=1.:continue
            var amount=gain*(1.-smoothstep(.61*hardness,1.,d))
            var index=i+WIDTH*y
            var before=float(original[index])
            var next=before
            match mode:
                "raise","carve":
                    var sign_v=1. if mode=="raise" else -1.
                    var fade=1.-smoothstep(.0,125.,(before-ZERO)*sign_v)
                    next+=sign_v*amount*67.*(.2+.8*fade)
                "erase":
                    next=lerpf(before,ZERO,minf(1.,amount*2.17))
                    if absf(next-ZERO)<1.46:next=ZERO
                "soften":
                    var sum_v=.0
                    for t in range(-1,2):
                        var offset=posmod(y+t*2,HEIGHT)*WIDTH
                        for k in range(-1,2):sum_v+=original[offset+clampi(i+2*k,0,WIDTH-1)]
                    next=lerpf(before,sum_v/9.,minf(1.,amount*1.783))
            var value=clampi(roundi(next),8,248)
            if value!=int(before):
                sheet[index]=value
                changed=true
    return changed

