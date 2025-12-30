extends Node
const View=preload("res://ui/specimen.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Beast=preload("res://actors/beast.gd")
var checks=0
var failures=0
var view:View

func check(ok:bool,msg:String):
    checks+=1
    if not ok:
        failures+=1
        if failures<5:push_error(msg)

func expose(id:String,design:Dictionary,aim=Vector2.ZERO,dark=.0,blink=.0,angle=-1.16,zoom=.0):
    var s=Sculpt.new()
    var result=s.run(design)
    view.size=Vector2i(740,476)
    view.show_model(result,true,angle,.143)
    var a=view.subject
    a.aim_offset=aim
    a.darkness=dark
    a.eye_override=blink
    a.animate(1.877)
    if a.r.orbits:
        var eye=a.r.orbits[0]
        var pupil=eye.bone+1
        var desired=a.pose[pupil]*eye.pupil
        var actual=RenderingServer.skeleton_bone_get_transform(a.skeleton,pupil)*eye.pupil
        check(actual.distance_to(desired)<.00001,"skin matrix "+id)
    if zoom>0:
        var eye=a.r.orbits[0]
        var pt=a.pose[1]*eye.center
        var axis=Vector3(sin(angle),.149,cos(angle))
        view.lens.look_at_from_position(pt+axis*zoom,pt)
    for j in 2:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var shot=view.get_texture().get_image()
    check(shot.save_png(Wild.captures+"eye-"+id+".png")==OK,"write "+id)

func _ready():
    var b=Beast.new()
    add_child(b)
    for count in [0,1,2,4,6]:
        var g=Wild.book.base.duplicate(true)
        var shape={0:"blind",1:"cyclops",2:"paired",4:"four",6:"six"}[count]
        g.vision=shape
        g.earType="none"
        g.eyeCant=.31
        for detail in 3:
            b.rebuild(g,detail)
            check(b.r.orbits.size()==count,"eye count "+shape)
            var open_positions=[]
            for eye in b.r.orbits:
                check(eye.axis.determinant()>.999,"proper axes")
                check(eye.bone+3<Wild.BONE_NAMES.size(),"weights")
            b.relax()
            b.eye_override=.0
            b.animate(1.)
            for eye in b.r.orbits:
                var bind=b.pose[1].affine_inverse()*b.pose[eye.bone]
                var lid=b.pose[1].affine_inverse()*b.pose[eye.bone+2]
                check((bind*eye.center).distance_to(eye.center)<.0001,"rigid pivot")
                check((lid*eye.center).distance_to(eye.center)<.0001,"open lid")
                open_positions.append(bind*eye.pupil)
            b.eye_override=1.
            b.animate(1.)
            for eye in b.r.orbits:
                var upper=b.pose[1].affine_inverse()*b.pose[eye.bone+2]
                var lower=b.pose[1].affine_inverse()*b.pose[eye.bone+3]
                var axis=eye.axis.y
                check(axis.dot(upper.origin)<-.02*eye.radius and axis.dot(lower.origin)>.02*eye.radius,"lid travel")
            b.eye_override=.0
            b.aim_offset=Vector2(.235,.1)
            b.darkness=1.
            b.animate(1.)
            for j in b.r.orbits.size():
                var eye=b.r.orbits[j]
                var gaze=b.pose[1].affine_inverse()*b.pose[eye.bone]
                var aperture=b.pose[eye.bone].affine_inverse()*b.pose[eye.bone+1]
                check((gaze*eye.pupil).distance_to(open_positions[j])>.00007,"saccade")
                check(aperture.basis.determinant()>1.3,"wider in darkness")
                check((aperture*eye.pupil).distance_to(eye.pupil)<.0001,"pupil locked")
            b.relax()
            b.asleep=true
            b.animate(.5)
            if count:check(b.close_lids==1.,"sleep")
    b.queue_free()
    if DisplayServer.get_name()!="headless":
        view=View.new()
        add_child(view)
        view.setup()
        var g=Wild.book.base.duplicate(true)
        for row in [["open",.0,.0,0.],["left",-.27,.0,0.],["right",.27,.0,0.],["night",.07,.94,.0],["half",.0,.0,.53],["shut",.0,.0,1.]]:
            await expose(row[0],g,Vector2(row[1],.0),row[2],row[3],-1.12,.52)
        for vision in ["paired","four","six","blind","cyclops"]:
            g.vision=vision
            await expose(vision,g,Vector2.ZERO,.0,.0,-.302 if vision=="cyclops" else -1.051)
        await expose("suncrest",Wild.book.bestiary.mippit.look)
        await expose("highhorn",Wild.book.bestiary.grazer.look)
    print("Gaze ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

