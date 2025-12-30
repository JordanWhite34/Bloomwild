extends RefCounted
# Editable marks are stored in normalized skin coordinates. Seams on the
# belly wrap around, mirrored limbs occupy separate islands in the atlas.
const W=2048
const H=1264
const MAX_MARKS=144
const MAX_POINTS=7200
var texture:ImageTexture
var canvas:Image
var painted=false
var origin:Vector2
var span:Vector2
var brush:Color
var radius:float
var mode:String
var opacity:float
var active_mark:Dictionary={}
var last=Vector2.ZERO
var changed=false

# Geometry can change dozens of times in a single drag. Paint lives in
# normalized skin coordinates, independent of the current mesh resolution.
var committed:Array=[]
var raster_passes=0
var restores=0
static var recent:Array=[]

func finish(marks:Array):
    active_mark={}
    committed=marks.duplicate(true)
    if not canvas or committed.is_empty():return
    # Image data is copy-on-write. A second or third saved state covers
    # typical undo/redo and lets the player inherit the edited coat.
    recent.append([committed,canvas.get_data()])
    if recent.size()>3:recent.pop_front()

func init():
    if canvas:return
    canvas=Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
    canvas.fill(Color.TRANSPARENT)
    texture=ImageTexture.create_from_image(canvas)

func update(marks:Array):
    if painted and committed==marks and active_mark.is_empty():return
    painted=not marks.is_empty()
    if not painted:
        if canvas:canvas.fill(Color.TRANSPARENT)
        committed=[]
        active_mark={}
        return
    init()
    for i in range(recent.size()-1,-1,-1):
        if recent[i][0]==marks:
            var match_=recent.pop_at(i)
            recent.append(match_)
            committed=match_[0]
            canvas.set_data(W,H,false,Image.FORMAT_RGBA8,match_[1])
            changed=true
            restores+=1
            upload()
            active_mark={}
            return
    raster(marks)
    upload()
    finish(marks)

# Wild animals can share one finished atlas across the entire herd and
# every mesh resolution. Paint the private image on the fitting worker.
# Only publish() touches the renderer, and only from the main thread.
var shared=false

func imprint(marks:Array):
    shared=true
    painted=true
    committed=marks.duplicate(true)
    canvas=Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
    raster(marks)
    active_mark={}

func publish():
    if not texture:texture=ImageTexture.create_from_image(canvas)
    changed=false

func raster(marks:Array):
    raster_passes+=1
    canvas.fill(Color.TRANSPARENT)
    for mark in marks:
        active_mark=mark
        if mark.points.size()<2:continue
        last=Vector2(mark.points[0],mark.points[1])
        stroke(last,last)
        for i in range(2,mark.points.size()-1,2):
            var next=Vector2(mark.points[i],mark.points[i+1])
            stroke(last,next)
            last=next

func upload():
    if not canvas or not changed:return
    texture.update(canvas)
    changed=false

func begin(m:Dictionary,uv:Vector2):
    init()
    active_mark=m
    last=uv.snapped(Vector2(.0001,.0001))
    painted=true
    add(uv)

func add(uv:Vector2):
    uv=uv.snapped(Vector2(.0001,.0001))
    var points:Array=active_mark.points
    if points.size()>1 and uv.distance_to(last)<.0011:return
    points.append(float(uv.x))
    points.append(float(uv.y))
    stroke(last,uv)
    last=uv

func stroke(a:Vector2,b:Vector2):
    var m=active_mark
    mode=m.brush
    opacity=m.strength
    brush=Color(m.ink)
    for flip in ([false,true] if m.mirrored else [false]):
        var layer=int(m.surface)
        if flip and layer:
            layer=((layer-1)^1)+1
        origin=Vector2((layer-1)*340,768) if layer else Vector2.ZERO
        span=Vector2(340,496) if layer else Vector2(2048,768)
        radius=maxf(1.4,m.size*(187. if layer else 315.))
        var from=Vector2(a.x,1-a.y if flip else a.y)
        var to=Vector2(b.x,1-b.y if flip else b.y)
        if absf(to.y-from.y)>.5:to.y+=1 if to.y<from.y else -1
        from*=span
        to*=span
        if from.distance_to(to)>520:from=to
        segment(from,to)
        if minf(from.y,to.y)<radius:segment(from+Vector2(0,span.y),to+Vector2(0,span.y))
        if maxf(from.y,to.y)>span.y-radius:segment(from-Vector2(0,span.y),to-Vector2(0,span.y))
    changed=true

func fracture(x:int,y:int)->float:
    return ((x*2654435761+y*7331377) & 1023)*.000977

func segment(a:Vector2,b:Vector2):
    var d=b-a
    var w=maxf(.01,d.length_squared())
    var scar=mode=="scar"
    var soft=mode=="soft"
    var erase=mode=="erase"
    var r=radius*(.456 if scar else 1.)
    var minx=maxi(0,floori(minf(a.x,b.x)-r))
    var maxx=mini(int(span.x),ceili(maxf(a.x,b.x)+r+1))
    var miny=maxi(0,floori(minf(a.y,b.y)-r))
    var maxy=mini(int(span.y),ceili(maxf(a.y,b.y)+r+1))
    var length_y=absf(d.y)
    var edge=sqrt(w)*r/maxf(.01,length_y)
    var inv_r2=1./(r*r)
    var slope=d.x/d.y if length_y>.01 else .0
    var ox=int(origin.x)
    var oy=int(origin.y)
    for yy in range(miny,maxy):
        # Only visit the capsule around the brush, even for a long stroke
        # made with a large diagonal pointer movement.
        var center=a.x+(yy-a.y)*slope
        var low=maxi(minx,floori(center-edge)) if length_y>.01 else minx
        var high=mini(maxx,ceili(center+edge+1)) if length_y>.01 else maxx
        for xx in range(low,high):
            var v=Vector2(xx,yy)-a
            var rel=v-d*clampf(v.dot(d)/w,0,1)
            var amt=rel.length_squared()*inv_r2
            if amt>1:continue
            var k=opacity*(pow(1-amt,2.5)*.422 if soft else 1-smoothstep(.617,1.,amt))
            var x=xx+ox
            var y=yy+oy
            var old=canvas.get_pixel(x,y)
            if erase:old.a*=1-k
            else:
                var c=brush
                if scar:
                    var grain=fracture(x,y)
                    var indent=smoothstep(.03,.368,amt)
                    var ridge=(1.-smoothstep(.076,.418,absf(sqrt(amt)-.47)))
                    c=c.lerp(Color("3e231e"),.434*(1.-indent)+.18*grain)
                    c=c.lerp(Color("ccab93"),(.156+.108*grain)*ridge)
                    k=opacity*(1.-smoothstep(.075+.133*grain,1.,amt))*.784
                c.a=k
                old=old.blend(c)
            canvas.set_pixel(x,y,old)

