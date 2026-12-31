extends RefCounted
# The Skills page. Four small trees grow upward from a root, side by side,
# and the panel on the right explains the one you have selected.
const S=preload("res://simulation/skills.gd")
var chosen="hide"
var sure=false

func focus(w):
    sure=false
    if chosen in w.p.skills:
        for id in S.INDEX:
            if S.error(w,id)=="":chosen=id;return

func act(e,key:String):
    var group=key.get_slice(":",0)
    if group=="skill":
        chosen=key.get_slice(":",1)
        sure=false
        e.note=""
        e.cue.emit("tap")
    elif key=="learn_skill":
        if e.w.learn_skill(chosen):e.request.emit("learned",chosen)
        else:e.toast(S.error(e.w,chosen))
    elif key=="forget_skills":
        if not sure:sure=true
        else:
            sure=false
            if e.w.forget_skills():e.request.emit("learned","")
        e.cue.emit("tap")

func paint(e):
    var w=e.w
    var side=clampf(e.dims.x*.042,30.,88.)
    var span=minf(1620.,e.dims.x-2.*side)
    var start=(e.dims.x-span)*.5
    var length=minf(960.,e.dims.y-124.)
    var y=76.+(e.dims.y-76.-length)*.5
    var rail=span*.67
    var points=S.available(w.p)
    e.align_text("Skills",start,y+3.,31,e.IV)
    var status="%d skill point%s to spend"%[points,"" if points==1 else "s"]
    if S.earned(w.p)>=S.total() and not points:status="Every skill learned"
    e.align_text(status,start+rail-34.,y+8.,18,e.AU if points else e.MUTED,e.NUM,2)
    if S.earned(w.p)<S.total():
        var last=S.price_of(S.earned(w.p))
        var next=S.price_of(S.earned(w.p)+1)
        e.align_text("Next point in %d DNA earned"%(next-w.p.earned),start+rail-34.,y+34.,14,e.FAINT,e.BODY,2)
        e.progress(Vector2(start+rail-214.,y+57.),180.,5.,inverse_lerp(last,next,w.p.earned),e.AU)
    e.align_text("All the DNA you earn adds up to points, even after you spend it.",start,y+48.,15,e.FAINT,e.BODY)
    var top=y+84.
    var h=length-84.
    var col=(rail-34.+12.)/4.
    for b in 4:forest(e,b,start+col*b,top,col-12.,h)
    detail(e,start+rail,y,span-rail,length)

func spot(id:String,x:float,y:float,wide:float,h:float)->Vector2:
    var r=S.INDEX[id]
    # The root sits at the bottom, so the tree reads as growth.
    var bottom=y+h-62.
    var step=(h-164.)/3.
    return Vector2(x+wide*(.5 if r[3]==.5 else .26 if r[3]==0. else .74),bottom-step*r[4])

func forest(e,b:int,x:float,y:float,wide:float,h:float):
    var w=e.w
    var branch=S.BRANCHES[b]
    var tint:Color=branch[2]
    e.slab(x,y,wide,h,Color("1a272b"),e.K.CLEAR,20)
    var title=e.width(branch[0],17)+27.
    e.glyph(branch[1],x+wide*.5-title*.5+9.,y+24.,19.,tint)
    e.align_text(branch[0],x+wide*.5-title*.5+27.,y+12.,17,tint)
    var r=clampf(minf(wide*.15,h*.062),21.,33.)
    for id in S.INDEX:
        if S.INDEX[id][2]!=b:continue
        for other in S.INDEX[id][6]:
            var grown=id in w.p.skills and other in w.p.skills
            var from=spot(other,x,y,wide,h)
            var to=spot(id,x,y,wide,h)
            var way=(to-from).normalized()*r
            e.draw_line(from+way,to-way,tint if grown else Color(e.IV,.26 if other in w.p.skills else .1),3. if grown else 2.,true)
    for id in S.INDEX:
        var info=S.INDEX[id]
        if info[2]!=b:continue
        var at=spot(id,x,y,wide,h)
        var learned=id in w.p.skills
        var open=S.open(w.p,id)
        var ready=open and not learned and info[5]<=S.available(w.p)
        var half=minf(wide*.245,76.) if info[3]!=.5 else minf(wide*.46,100.)
        var hot=e.hit("skill:"+id,Rect2(at.x-half,at.y-r-3.,half*2.,r*2.+27.))
        if id==chosen:e.circle(at,r+5.,Color(e.IV,.95))
        elif ready:e.circle(at,r+3.,Color(e.AU,.62))
        e.circle(at,r,tint if learned else Color("354347") if hot else Color("28373b"))
        var ink=e.DARK if learned else e.IV if open else e.FAINT
        e.glyph(info[1],at.x,at.y,r*1.02,ink)
        if not learned:
            var pin=at+Vector2(r*.78,-r*.78)
            e.circle(pin,10.,e.AU if ready else Color("46565a"))
            if open:e.align_text(str(info[5]),pin.x,pin.y-9.5,13,e.DARK if ready else e.IV,e.NUM,1)
            else:e.glyph("lock",pin.x,pin.y,11.,e.IV)
        var n=14
        while n>12 and e.width(info[0],n)>half*2.:n-=1
        e.align_text(e.fit(info[0],half*2.+6.,n),at.x,at.y+r+5.,n,e.IV if learned or open else e.FAINT,e.NUM,1)

func rating(e,name:String,value:int,body:int,line:String,x:float,y:float,span:float,tint:Color):
    e.align_text(name,x,y,18,tint)
    e.align_text(str(value),x+span,y-6.,28,e.IV,e.NUM,2)
    for i in 9:e.slab(x+i*(span-40.)/9.,y+29.,(span-40.)/9.-4.,6.,tint if i<value else Color("37474b"),e.K.CLEAR,3)
    e.paragraph(line,x,y+42.,span,14,e.MUTED,18.,e.BODY)

func detail(e,x:float,y:float,wide:float,length:float):
    var w=e.w
    var info=S.INDEX[chosen]
    var tint:Color=S.BRANCHES[info[2]][2]
    e.slab(x,y,wide,length,Color("1e2d31"),e.K.CLEAR,22)
    var left=x+26.
    var span=wide-52.
    var at=y+26.
    e.circle(Vector2(left+25.,at+25.),25.,tint)
    e.glyph(info[1],left+25.,at+25.,27.,e.DARK)
    e.align_text(S.BRANCHES[info[2]][0]+"   ·   %d point%s"%[info[5],"" if info[5]==1 else "s"],left+64.,at,15,tint)
    e.align_text(e.fit(info[0],span-64.,25),left+64.,at+21.,25,e.IV)
    at=e.paragraph(e.controls(info[7]),left,at+72.,span,17,e.DUST,24.,e.BODY)
    var learned=chosen in w.p.skills
    var why=S.error(w,chosen)
    var text="Always active." if learned else why if why else "Ready to learn."
    e.paragraph(text,left,at+8.,span,15,e.JADE if learned else e.MUTED if why else e.AU,20.,e.BODY)
    var bottom=y+length
    e.chip("learn_skill","Learned" if learned else "Learn "+info[0],left,bottom-74.,span,50.,"check" if learned else "adaptation","off" if why else "main",17)
    if w.p.skills and w.at_nest() and w.can_edit:
        e.chip("forget_skills","Take back every point?" if sure else "Relearn all skills",left,bottom-118.,span,36.,"","warn" if sure else "ghost",15)
    var base=bottom-(330. if length>640. else 300.)
    e.line(left,base-18.,span)
    # The two numbers that decide what you can take on.
    rating(e,"Charm",S.charm(w),S.body_charm(w),"Befriend animals up to this level. Voice parts add %d of 2."%S.body_charm(w),left,base,span,S.BRANCHES[2][2])
    rating(e,"Might",S.might(w),S.body_might(w),"Bring down animals up to this level. Power parts add %d of 2."%S.body_might(w),left,base+92.,span,S.BRANCHES[1][2])
