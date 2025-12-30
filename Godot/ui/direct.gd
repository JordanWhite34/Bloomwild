extends RefCounted
# Surface picking uses the posed triangles exposed by the same sculptor
# as the paint tools. The two leading eye sockets live above that surface.
const Tool=preload("res://simulation/remodel.gd")
const Kit=preload("res://ui/kit.gd")
const Job=preload("res://ui/body_job.gd")
var driver=Tool.new()
var job=Job.new()
var mode="move"
var spread=.241
var gain=1.
var waiting=false
var moved=false
var pixel_length=.0
var side=-1.
var picked_kind=""
var working_since=0
var guide:Label
var measure:Label

func locate(s,screen:Vector2):
    if s.actor.sculpt.lod!=0 and not waiting:s.generate()
    var r=s.actor.r
    var spot=s.hit(screen,"pull")
    # Prefer the visible socket over an adjacent cheek plane, even on a
    # visor animal with a partly sheltered pupil. Do not select far eyes.
    var best=INF
    var chosen=-1
    var side_hint=-1. if sin(s.yaw)<0. else 1.
    var index=0
    for eye in r.orbits:
        if index>=2:break
        var posed=s.actor.pose[eye.bone]*eye.pupil
        var distance=s.mapped(posed).distance_to(screen)
        var px=s.size.y/(2.*s.distance*tan(deg_to_rad(s.camera.fov*.5)))
        var radius=clampf(.089*eye.radius*px,10.,37.)
        var near=r.vision=="cyclops" or eye.side==side_hint or absf(sin(s.yaw))<.22
        if near and distance<radius and distance<best:
            best=distance
            chosen=index
        index+=1
    if chosen>=0:
        var eye=r.orbits[chosen]
        spot={"zone":"eyes","rest":eye.center,"u":.0,"angle":.0,"pose":s.actor.pose[eye.bone]*eye.pupil}
    return spot

func begin(s,screen:Vector2)->bool:
    if s.pending:s.generate();s.actor.animate(s.t)
    if job.busy():
        # Finish a previous adjustment before grabbing its new surface.
        flush(s)
    var spot=locate(s,screen)
    if not spot:return false
    driver.grab(s.model,spot,s.actor.r,mode,spread)
    picked_kind=driver.kind
    moved=false
    var depth=-s.camera.to_local(s.actor.transform*spot.pose).z
    pixel_length=2.*depth*tan(deg_to_rad(s.camera.fov*.5))/s.size.y
    s.dragging="pull"
    s.grip={"index":driver.pair,"tip":driver.title}
    s.start_edit.emit("pull",driver.pair)
    s.cursor=screen
    side=driver.side
    var mat=s.actor.material
    var flag=2 if driver.leg>=0 else 1
    if driver.kind in ["skull","neck"] and mode=="move":flag=4
    if driver.kind in ["tail","tailtip"] and mode=="move":flag=5
    if driver.kind=="eye":flag=3
    mat.set_shader_parameter("pull_at",driver.pivot)
    mat.set_shader_parameter("pull_radius",driver.radius)
    mat.set_shader_parameter("pull_side",side if driver.leg>=0 or driver.kind in ["eye","ear","cheek","wing","crown"] else .0)
    mat.set_shader_parameter("pull_stretch",Vector3.ZERO)
    mat.set_shader_parameter("pull_shift",Vector3.ZERO)
    mat.set_shader_parameter("pulling",flag)
    update_panel()
    return true

func move(s,to:Vector2):
    var delta=to-s.drag_start
    if not moved and delta.length_squared()<4.:return
    moved=true
    # Convert the cursor displacement to the screen plane at the clicked
    # depth. Width can be edited from in front or above the creature.
    var fine=.265 if Input.is_key_pressed(KEY_CTRL) else 1.
    var d=(s.camera.basis.x*delta.x-s.camera.basis.y*delta.y)*pixel_length*(fine*gain)
    var scale=-delta.y*1.634/maxf(248.,s.size.y*.55)*fine*gain
    driver.move(s.model,d,scale)
    var mat=s.actor.material
    mat.set_shader_parameter("pull_stretch",driver.stretch)
    mat.set_shader_parameter("pull_shift",driver.translation)
    s.grip.tip=driver.title
    if mode=="grow":
        var first=driver.changes.keys().front()
        if first:s.grip.tip+="    %.2f"%driver.changes[first]
    update_panel()

func update_panel():
    if not is_instance_valid(guide) or not is_instance_valid(measure):return
    guide.text=driver.title
    var pieces=[]
    for k in driver.changes:
        if pieces.size()==3:break
        pieces.append(k+"   %.2f"%driver.changes[k])
    measure.text="\n".join(pieces) if pieces else "Drag to reshape"

func finish(s):
    if not moved or driver.initial.recursive_equal(s.model,32):
        reset_preview(s)
        return
    working_since=Time.get_ticks_msec()
    waiting=true
    # Ratios, normal frames and fitted limbs must be solved together.
    job.latest(s.model)
    s.dirty=true
    s.hit_cache={}

func reset_preview(s):
    s.actor.material.set_shader_parameter("pulling",0)
    waiting=false
    moved=false
    driver.initial={}
    driver.joint={}
    driver.site={}
    s.dirty=true
    if is_instance_valid(s.overlay):s.overlay.queue_redraw()

func tick(s,force=false):
    if not waiting:return
    var data=job.take(force)
    if not data:
        if not job.busy():
            reset_preview(s)
            s.generate()
        return
    reset_preview(s)
    s.install(data)
    s.actor.animate(s.t)
    if is_instance_valid(guide):update_panel()

func flush(s):
    if waiting:tick(s,true)

func abort(s):
    if job.busy():job.reset()
    if waiting:reset_preview(s)

func draw(s):
    if waiting:
        var time=Time.get_ticks_msec()-working_since
        if time<164:return
        var p=Vector2(s.size.x*.5,44)
        var text="Fitting anatomy"
        s.overlay.draw_rect(Rect2(p-Vector2(89,17),Vector2(178,34)),Color("0c161ceb"))
        s.overlay.draw_string(Kit.BOLD,p+Vector2(-87,5),text,HORIZONTAL_ALIGNMENT_CENTER,174,14,Kit.GOLD)
        return
    if s.cursor.x<0 or s.dragging not in ["","pull"]:return
    if not s.dragging and (s.cursor.y<98. or s.cursor.y>s.size.y-109.):return
    var ink=Kit.GOLD if mode=="move" else Kit.GREEN
    var c=s.cursor
    if s.dragging=="pull":
        var p=s.drag_start
        s.overlay.draw_line(p,c,Color("0b1619af"),3.,true)
        s.overlay.draw_line(p,c,Color(ink,.84),1.5,true)
        s.overlay.draw_circle(p,3.,Kit.IVORY)
        s.overlay.draw_circle(p,12.,Color(ink,.67),false,1.2,true)
        if mode=="move" and driver.kind in ["rib","hip","shoulder"]:
            # Show exactly which vertebrae are influenced by this drag.
            var r=s.actor.r
            var previous=Vector2.ZERO
            for node in s.model.spine:
                var pos=r.section(node.station)
                var hold=s.rig_point(Vector3(.0,pos.y,pos.z),r.binding("body",node.station))
                var weight=exp(-pow((node.station-driver.station)/spread,2.))
                var point=hold+(c-p)*weight
                if previous!=Vector2.ZERO:s.overlay.draw_line(previous,point,Color(ink,.56),1.22,true)
                s.overlay.draw_circle(point,2.5+weight*3.1,Color(Kit.INK,.81))
                s.overlay.draw_circle(point,2.+weight*3.,Color(ink,.29+.69*weight),false,1.6,true)
                previous=point
    s.overlay.draw_circle(c,9.,Color("0b1418a1"),false,4.,true)
    s.overlay.draw_circle(c,9.,ink,false,1.4,true)
    for axis in [Vector2.UP,Vector2.RIGHT]:
        if mode=="grow" and axis==Vector2.RIGHT:continue
        for sign_dir in [-1.,1.]:
            var axis_end=c+axis*sign_dir*18.
            s.overlay.draw_line(c+axis*sign_dir*9.,axis_end,ink,1.3,true)
            for k in [-1.,1.]:
                s.overlay.draw_line(axis_end,axis_end-axis*sign_dir*4.2+k*axis.orthogonal()*3.2,ink,1.5,true)

func panel(e):
    var p=e.PAD
    var width=e.form_width
    e.btn(e.body,"group:Overview","Anatomy",e.aside-155,e.position_y-6,119,35,"quiet","left",false,14)
    e.heading("Reshape")
    e.choices("pull",["move","grow"],mode,{"move":"Move","grow":"Resize"},2,41)
    e.pin_navigation()
    e.note("Pull the spine, head, tail or a joint. Turn the body to change the direction of your pull. Left and right move together." if mode=="move" else "Drag up to grow a region, down to shrink it. Target a joint, the rib cage, the head, a foot or a display part.",93)
    for k in ["spread","gain"]:
        var y=e.position_y
        Kit.text(e.body,"Spine reach" if k=="spread" else "Sensitivity",p,y,109,34,15)
        var gauge=Kit.text(e.body,"%d%%"%roundi(get(k)*100.),p+width-66,y,66,34,15,Kit.GOLD,Kit.BOLD,2)
        var slider=Kit.slider(e.body,p+110,y+7,width-180,24,get(k),.091 if k=="spread" else .25,.533 if k=="spread" else 1.5)
        slider.value_changed.connect(adjust.bind(k,gauge))
        e.position_y+=38.
    e.position_y+=11
    var context=Kit.panel(e.body,p,e.position_y,width,128,Color("0c191c"),Kit.SEAM,6)
    guide=Kit.text(context,"Grab a body part",16,9,width-33,29,17,Kit.GOLD,Kit.BOLD)
    measure=Kit.text(context,"Select part of the body to see which measurements will change.",16,41,width-34,76,15,Kit.MUTED,Kit.FONT,0,true)
    if picked_kind:update_panel()
    e.position_y+=145.
    e.heading("View")
    for j in 3:
        var view=["Side","Head","Top"][j]
        e.btn(e.body,"view:"+view,view,p+j*(width+5.)/3.,e.position_y,(width-10.)/3.,36,"plain","",false,14)
    e.position_y+=49.
    e.btn(e.body,"group:Sculpt","Sculpt skin",p,e.position_y,width,40,"plain","bone")
    e.position_y+=48.
    e.note("Use Sculpt skin for smaller creases and individual areas of muscle. In Parts you can add more limbs and eyes.",86.)

func adjust(value:float,key:String,text:Label):
    set(key,value)
    text.text="%d%%"%roundi(100.*value)

