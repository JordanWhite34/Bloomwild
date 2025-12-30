extends Control
const K=preload("res://ui/kit.gd")
const IV=K.IVORY
const AU=K.GOLD
const JADE=K.GREEN
const DUST=Color("c5ceca")
const FAINT=K.MUTED
const CYAN=Color("a3dddf")
const RUST=Color("f68563")
const VOID=K.INK
const SHADOW=Color("0b0f0ebc")
const NIGHT=Color("0c1718e8")
const OLIVE=Color("263639")
const EDGE=Color("bccdc738")
const GREY=Color("899998")
const BODY=K.FONT
const NUM=K.BOLD
const TITLE=K.TITLE
const NARROW=K.SMALL
var dims=Vector2(1440,900)
var unit=1.
var hover=""
var active=""
var hits=[]
var context_hits={}
var tips={}
var commands={}
var labels={}
var styles={}
var base_font=17
var wheel=0.
var pad=false
var prompts=preload("res://ui/prompts.gd").new()

func controls(instruction:String)->String:
    return prompts.for_pad(instruction) if pad else instruction


func _init():
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func begin(magnify=true):
    var ratio=minf(size.x/1196.,size.y/768.)
    unit=clampf(Wild.settings.ui_scale if magnify else 1.,.8,maxf(.81,minf(1.25,ratio)))
    dims=size/unit
    draw_set_transform(Vector2.ZERO,.0,Vector2.ONE*unit)
    hits.clear()
    context_hits.clear()
    commands.clear()
    tips.clear()

func key_at(pos:Vector2)->String:
    var pt=pos/unit
    for i in range(hits.size()-1,-1,-1):
        var row=hits[i]
        if row[1].has_point(pt):return row[0]
    return ""

func pick(pos:Vector2):
    var k=key_at(pos)
    if k!=hover:
        hover=k
        queue_redraw()
    return hover

func hit(key:String,rect:Rect2,tip:String="",data:Variant=null):
    hits.append([key,rect])
    if not tip.is_empty():tips[key]=tip
    if data!=null:commands[key]=data
    return hover==key

func style(c:Color,b:Color,r:int=4,l:int=1,shadow=false)->StyleBoxFlat:
    var id=str(c.to_rgba32())+"|"+str(b.to_rgba32())+"."+str(r)+"."+str(l)+("s" if shadow else "")
    if id not in styles:
        var box=K.box(c,b,r,l)
        if shadow:K.shadow(box,12,.326)
        if styles.size()>128:styles.clear()
        styles[id]=box
    return styles[id]

func slab(x:float,y:float,width:float,h:float,c:Color=NIGHT,edge:Color=EDGE,r:int=4,b=1,shadow=false):
    if width<=0 or h<=0:return
    draw_style_box(style(c,edge,r,b,shadow),Rect2(x,y,width,h))

func width(s:String,n:int=17,font:Font=NUM)->float:
    return font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x

func fit(s:String,span:float,n:int,font:Font=NUM)->String:
    if width(s,n,font)<=span:return s
    var len=s.length()
    while len>1 and width(s.left(len)+"…",n,font)>span:len-=1
    return s.left(len)+"…"

func label(s:String,x:float,y:float,n:int=17,color:Color=IV,font:Font=NUM,align:int=0,shade:int=2):
    if s.is_empty():return .0
    var span=width(s,n,font)
    var shift=span if align==2 else span*.5 if align==1 else 0.
    var p=Vector2(roundf(x-shift),roundf(y+font.get_ascent(n)))
    if shade>0:draw_string_outline(font,p+Vector2(0,1),s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,shade,Color(SHADOW,color.a*.62))
    draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,color)
    return span

func spread(s:String,x:float,y:float,n:int=16,color:Color=IV,font:Font=NARROW,tracking:float=1.4,align=0,shade=2)->float:
    var total=.0
    var sizes=PackedFloat32Array()
    for i in s.length():
        var current=width(s[i],n,font)
        sizes.append(current)
        total+=current+tracking
    total-=tracking
    if align==1:x-=total*.5
    if align==2:x-=total
    for i in s.length():
        label(s[i],x,y,n,color,font,0,shade)
        x+=sizes[i]+tracking
    return total

func glyph(icon:String,x:float,y:float,k:float,c=IV,shade=false):
    var r=Rect2(x-k*.5,y-k*.5,k,k)
    if shade:draw_texture_rect(Wild.icon(icon),Rect2(r.position+Vector2(1.3,1.96),r.size),false,Color("10141394"))
    draw_texture_rect(Wild.icon(icon),r,false,c)

func circle(at:Vector2,k:float,c:Color):
    if k>0:draw_circle(at,k,c,true,-1.,true)

func arc(at:Vector2,k:float,c:Color,t:float=1.,w:float=1.,a:float=-PI*.5):
    if t<.002:return
    draw_arc(at,k,a,a+TAU*t,clampi(int(k*2.79*t),12,192),c,w,true)

func tile(at:Vector2,k:float,c:Color,edge:Color=K.CLEAR,l=1.):
    var v=PackedVector2Array([at+Vector2.UP*k,at+Vector2.RIGHT*k,at+Vector2.DOWN*k,at+Vector2.LEFT*k])
    draw_colored_polygon(v,c)
    if edge.a>.003:
        v.append(v[0])
        draw_polyline(v,edge,l,true)

# Rounded photographic inset. UVs are cropped as a camera frame, preserving
# the pixel aspect ratio at every window scale. Shade only the caption area.
func inset(tex:Texture2D,box:Rect2,radius=17.,aim=Vector2(.5,.5),bottom_shade=.0):
    if box.size.x<1. or box.size.y<1.:return
    var sz=tex.get_size()
    var extent=box.size/sz
    var uv_size=extent/maxf(extent.x,extent.y)
    var uv_start=(Vector2.ONE-uv_size)*aim
    var pts=PackedVector2Array()
    var uv=PackedVector2Array()
    var colors=PackedColorArray()
    var r=minf(minf(box.size.x,box.size.y)*.5,radius)
    for i in 4:
        var corner=[box.position+Vector2.ONE*r,Vector2(box.end.x-r,box.position.y+r),
            box.end-Vector2.ONE*r,Vector2(box.position.x+r,box.end.y-r)][i]
        for j in 12:
            var p=corner+Vector2.LEFT.rotated((i+float(j)/11.)*PI*.5)*r
            var rel=(p-box.position)/box.size
            pts.append(p)
            uv.append(uv_start+uv_size*rel)
            colors.append(Color.WHITE.darkened(clampf(bottom_shade*rel.y,.0,.95)))
    draw_polygon(pts,colors,uv,tex)

func disc(tex:Texture2D,at:Vector2,radius:float,center=Vector2(.5,.5),scale_factor=.5,yaw=.0,tint=Color.WHITE):
    var pts=PackedVector2Array()
    var coords=PackedVector2Array()
    for i in 64:
        var d=Vector2.RIGHT.rotated(TAU*i/64.)
        pts.append(at+d*radius)
        coords.append(center+d.rotated(-yaw)*scale_factor)
    draw_polygon(pts,PackedColorArray([tint]),coords,tex)

func keycap(key:String,x:float,y:float,n=14,h=21.,c=IV)->float:
    var w=maxf(h,width(key,n,NUM)+13.)
    slab(x,y,w,h,Color("101817eb"),Color("dae1c873"),4,1)
    label(key,x+w*.5,y+(h-NUM.get_height(n))*.5-.76,n,c,NUM,1,0)
    return w

func tooltip(point:Vector2,phrase:String):
    if phrase.is_empty():return
    var lines=phrase.split("\n")
    var span=.0
    for text in lines:span=maxf(span,width(text,15,NUM))
    span+=30
    var h=lines.size()*23.+15.
    var x=clampf(point.x-span*.5,18.,dims.x-span-18.)
    var y=point.y-25.-h if point.y>h+42. else point.y+31.
    slab(x,y,span,h,Color("0d1719fa"),EDGE,6,1,true)
    for i in lines.size():label(lines[i],x+15,y+7.+23.*i,15,IV if not i else FAINT,NUM,0,0)

func progress(at:Vector2,span:float,h:float,frac:float,col:Color,edge=EDGE,notches=0):
    var p=at.round()
    var t=clampf(frac,0.,1.)
    slab(p.x,p.y,span,h,Color("0a1414e4"),edge,2)
    if t>0.:
        var run=maxf(1.,(span-5.)*t)
        draw_rect(Rect2(p.x+2.5,p.y+2.4,run,h-4.8),col)
        if h>=10.:draw_rect(Rect2(p.x+2.5,p.y+2.4,run,1.44),Color(IV,.294))
    if notches>0:
        for j in range(1,notches):
            var x=p.x+float(j)/notches*span
            draw_line(Vector2(x,p.y+2),Vector2(x,p.y+h-2),Color(VOID,.37),1.)

func pointer(at:Vector2,yaw:float,k:float,color:Color=IV):
    var poly=PackedVector2Array()
    for d in [Vector2(.0,-1.17),Vector2(.713,.812),Vector2(.0,.494),Vector2(-.713,.812)]:
        poly.append(at+d.rotated(yaw)*k)
    draw_colored_polygon(poly,color)
    poly.append(poly[0])
    draw_polyline(poly,Color("132322"),1.941,true)

func clock_label(minutes:float,format_time=false)->String:
    var m=floori(minutes+1e-7)
    if format_time:return "%02d:%02d"%[int(m/60)%24,m%60]
    return ("%dh %02dm"%[int(m/60),m%60]) if m>=60 else "%d min"%m


# Draw the same iris as the field guide at native canvas resolution.
func emblem(center:Vector2,scale_px:float,tint:Color=AU):
    var r=scale_px/48.
    tile(center,23*r,K.CLEAR,tint,1.72*r)
    var lid:=PackedVector2Array()
    var pupil:=PackedVector2Array()
    for k in 33:
        var u=k/16.-1.
        lid.append(center+Vector2(17.*u,11.*(u*u-1.))*r)
        pupil.append(center+Vector2(6.*(u*u-1.),12.*u)*r)
    for k in 33:
        var u=1.-k/16.
        lid.append(center+Vector2(17.*u,11.*(1.-u*u))*r)
        pupil.append(center+Vector2(6.*(1.-u*u),12.*u)*r)
    draw_polyline(lid,tint,1.65*r,true)
    draw_colored_polygon(pupil,tint)
    for side in [-1,1]:
        draw_line(center+Vector2(0,side*21.5*r),center+Vector2(0,side*11.*r),tint,2.24*r,true)
        draw_line(center+Vector2(side*20.5*r,0),center+Vector2(side*17.*r,0),tint,2.24*r,true)

