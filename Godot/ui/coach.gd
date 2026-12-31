extends RefCounted
# Draws the walkthrough card. One lesson at a time, out of the way on the
# left, with the reason first and the keys underneath.
const Tutorial=preload("res://simulation/tutorial.gd")
const WIDE=346.
var lesson=Tutorial.new()
var shown=.0

func reset(w):
    lesson.farewell=.0
    shown=.0
    lesson.begin(w)

func running(w)->bool:
    return Wild.settings.hints and w.p.lesson>=0

func busy(h)->bool:
    var w=h.w
    return w.down or w.duet or w.trial or w.ranges.job or w.epic.present or w.dive.active or w.tailwind.active or w.nacre.active or w.outing.active

func advance(h,dt:float):
    var w=h.w
    # Menus and tools can show the interface without a live camera.
    lesson.observe(w,h.view.cam.heading if h.view else w.camera_yaw,dt)
    if running(w) and lesson.advance(w,dt):w.sound("chime",1.12,.42)
    var on=1. if (running(w) or lesson.farewell>.0) and Wild.settings.hints and not busy(h) else .0
    shown=on if Wild.settings.reduce_motion else move_toward(shown,on,dt*4.)

func paint(h):
    if shown<.02:return
    var w=h.w
    var pad=h.pad
    var ending=not running(w)
    var row=[] if ending else Tutorial.LESSONS[w.p.lesson]
    var title="You know the basics" if ending else row[1]
    var body="Follow the goal in the top right to grow through six levels. If you get lost, press %s for goals or %s for controls."%(["LT + Right","View"] if pad else ["L","H"]) if ending else row[2]
    var x=31.
    var y=92.
    if Wild.settings.hud=="Full":x=h.dims.x*.5-WIDE*.5
    var a=shown
    var inner=WIDE-40.
    var lines=fold(h,body,inner,16)
    var tasks=[] if ending else lesson.tasks(w)
    var keys=[] if ending else row[4 if pad else 3]
    var tall=(78. if tasks else 88.)+lines.size()*22.+(12.+tasks.size()*25. if tasks else .0)+(44. if keys else .0)
    h.slab(x,y,WIDE,tall,Color("0b1415",.86*a),Color(h.IV,.16*a),18)
    var ink=Color(h.IV,a)
    var gold=Color(h.AU,a)
    h.label("Tutorial complete" if ending else "Tutorial   %d / %d"%[w.p.lesson+1,Tutorial.LESSONS.size()],x+20.,y+14.,14,gold,h.NUM,0,0)
    var word="Close" if ending else "Skip tutorial"
    var length=h.width(word,14)
    var hot=h.hit("skip_tutorial",Rect2(x+WIDE-length-30.,y+7.,length+22.,30.),"Bring it back from How to play  [H]")
    h.label(word,x+WIDE-20.,y+14.,14,ink if hot else Color(h.K.MUTED,a),h.NUM,2,0)
    h.label(title,x+20.,y+37.,20,ink,h.NUM,0,0)
    var at=y+69.
    for text in lines:
        h.label(text,x+20.,at,16,Color(h.IV,.84*a),h.BODY,0,0)
        at+=22.
    if tasks:
        at+=9.
        for task in tasks:
            var spot=Vector2(x+29.,at+11.)
            if task[1]:
                h.circle(spot,9.,Color(h.JADE,a))
                h.glyph("check",spot.x,spot.y,13.,Color("0b1415",a))
            else:h.arc(spot,8.,Color(h.IV,.5*a),1.,1.6)
            h.label(task[0],x+48.,at,16,Color(h.JADE,a) if task[1] else ink,h.NUM,0,0)
            at+=25.
    if keys:
        at+=9.
        var left=x+20.
        for pair in keys:
            var k=maxf(27.,h.width(pair[0],14,h.NUM)+16.)
            h.slab(left,at,k,25.,Color(h.IV,.14*a),Color(h.IV,.34*a),6)
            h.label(pair[0],left+k*.5,at+3.,14,ink,h.NUM,1,0)
            h.label(pair[1],left+k+8.,at+2.,15,ink,h.NUM,0,0)
            left+=k+8.+h.width(pair[1],15,h.NUM)+18.

func fold(h,text:String,span:float,n:int)->Array:
    var out=[]
    var line=""
    for word in text.split(" "):
        var test=word if not line else line+" "+word
        if line and h.width(test,n,h.BODY)>span:
            out.append(line)
            line=word
        else:line=test
    out.append(line)
    return out
