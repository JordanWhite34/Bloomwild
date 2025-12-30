extends RefCounted
# A short-lived bend in the sward, measured in world metres. One texture
# lookup per nearby grass root regardless of the number of passing feet.
# The exact toes, joint lifts and tail contacts come from Footprints.
const TILE=224
const STEP=.203125
const HALF=.5*TILE*STEP
const DISK=15.
const GUARD=HALF-DISK-2.
const LIFE=6.18
const LIMIT=136
const EMPTY=Color(.0,.0,.0,.0)

var meadow:ShaderMaterial
var field:Image
var blades:ImageTexture
var center=Vector2.INF
var epoch=.0
var now=.0
var recent=[]
var fresh=0
var written=0
var uploads=0
var live=false
var force_bind=true

func reset():
    center=Vector2.INF
    epoch=.0
    now=.0
    recent.clear()
    fresh=0
    if meadow:meadow.set_shader_parameter("track_field",Vector4.ZERO)
    live=false
    force_bind=true

func start(dt:float):
    now+=dt
    while recent and now-recent.front().at>LIFE:recent.pop_front()

# A contact is a single ellipse, including a foot that spans many ground
# tiles. Wide pads and giants part the stems more than small claws do.
func lay(place:Vector2,axis:Vector2,width:float,depth:float,role:int,slide=false):
    if axis.length_squared()<.00001 or not place.is_finite():return
    var gain=smoothstep(.075,.634,width)
    var r=clampf(.166+width*(1.073 if slide else 1.255),.246,1.342)
    var h=clampf(.194+depth*1.193,.284,1.837)
    var force=lerpf(.367,.908,gain)
    if role==2:force=maxf(.917,force)
    if slide:force*=.844
    if recent.size()>=LIMIT:recent.pop_front()
    recent.append({"point":place,"axis":axis.normalized(),"width":r,"depth":h,
        "at":now,"force":force,"slide":slide})
    fresh=mini(recent.size(),fresh+1)

func stamp(hit:Dictionary):
    var perpendicular=hit.axis.orthogonal()
    var extent=perpendicular.abs()*hit.width+hit.axis.abs()*hit.depth
    var q=(hit.point-center+Vector2.ONE*HALF)/STEP-Vector2.ONE*.5
    var low=(q-extent/STEP).ceil()
    var high=(q+extent/STEP).floor()
    var along:Vector2=hit.axis*(STEP/hit.depth)
    var across:Vector2=perpendicular*(STEP/hit.width)
    var ptime=hit.at-epoch
    for z in range(maxi(0,int(low.y)),mini(TILE,int(high.y)+1)):
        for x in range(maxi(0,int(low.x)),mini(TILE,int(high.x)+1)):
            var uv=Vector2(x,z)-q
            var v=uv.dot(along)
            var u=uv.dot(across)
            var d=u*u+v*v
            if d>=1.:continue
            var w=hit.force*(1.-smoothstep(.146,1.,d))
            if w<.022:continue
            var old=field.get_pixel(x,z)
            if old.b>w and old.b*(1.-smoothstep(.068,LIFE,ptime-old.a/old.b))>w:continue
            # Deflection, compression and local birth time are all
            # premultiplied. Bilinear filtering may cross untouched cells.
            var lean=perpendicular*(u*1.64)+hit.axis*((.616 if hit.slide else .386)+.27*v)
            lean*=w/sqrt(.138+lean.length_squared())
            field.set_pixel(x,z,Color(lean.x,lean.y,w,w*ptime))
            written+=1

func update(at:Vector2,show_again=false):
    if not meadow:return
    if not recent:
        fresh=0
        if live or show_again or force_bind:
            meadow.set_shader_parameter("track_field",Vector4.ZERO)
            force_bind=false
            live=false
        return
    # The edges stay outside the visible disk. Move in whole texels,
    # preserving identical root positions across a recenter. Rebase the
    # local seconds to preserve half-float precision during long plays.
    var rebuild=not live or now-epoch>24. or center.distance_squared_to(at)>GUARD*GUARD
    var dirty=fresh>0 or rebuild
    if dirty:
        if not field:field=Image.create_empty(TILE,TILE,false,Image.FORMAT_RGBAH)
        if rebuild:
            center=at.snapped(Vector2.ONE*STEP)
            epoch=now
            field.fill(EMPTY)
            fresh=recent.size()
        for i in range(recent.size()-fresh,recent.size()):stamp(recent[i])
        fresh=0
        if not blades:
            blades=ImageTexture.create_from_image(field)
            force_bind=true
        else:blades.update(field)
        uploads+=1
    if show_again or force_bind or not live:
        meadow.set_shader_parameter("track_bends",blades)
        force_bind=false
    live=true
    meadow.set_shader_parameter("track_field",Vector4(center.x,center.y,now-epoch,.5/HALF))
