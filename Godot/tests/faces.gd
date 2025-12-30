extends Node
const View=preload("res://ui/specimen.gd")
const Sculpt=preload("res://actors/sculpt.gd")
var view:View

func take(id:String,g:Dictionary,bust=true,angle=-1.29,tilt=.103):
    var model=Sculpt.new().run(g,0)
    view.size=Vector2i(243,224) if bust else Vector2i(400,210)
    view.show_model(model,bust,angle,tilt)
    for i in 2:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var image=view.get_texture().get_image()
    var result=image.save_webp("res://assets/plates/"+id+".webp",true,.964)
    if result!=OK:push_error(error_string(result))
    print(id)

func _ready():
    view=View.new()
    add_child(view)
    view.setup()
    for i in Wild.book.plans.size():
        var plan=Wild.book.plans[i]
        await take("plan"+str(i),plan.model,false,-1.281,.138)
    var series=preload("res://simulation/templates.gd")
    for tag in series.FORMS:await take("type-"+tag,series.sculpt(tag),false,-1.281,.138)
    var base=Wild.book.base.duplicate(true)
    base.earType="none"
    base.form.crown="ears"
    base.eyes=.89
    base.ear=.487
    base.nose="none"
    base.quills=.334
    base.form.coat="#806b57"
    base.form.accent="#b5713c"
    base.form.belly="#cfb690"
    base.form.motif="plain"
    base.brow=.76
    base.dome=1.
    base.browSpace=.017
    base.snout=1.
    base.profile=0.
    base.nasalArc=0.
    base.muzzleWidth=1.
    base.skullWidth=1.
    base.vision="paired"
    base.form.mouth="snout"
    for key in Wild.Faces.FORMS:
        base.cranium=key
        await take("skull-"+key,base,true,-1.203,.152)
    base.cranium="sleek"
    for key in Wild.Faces.NOSTRILS:
        base.nose=key
        base.organScale=1.27
        await take("nose-"+key,base,true,-.56,.144)
    base.organScale=1.
    base.nose="high"
    base.earType="swept"
    for key in Wild.book.partNames.mouth:
        base.form.mouth=key
        await take("part-"+key,base,true,-.883 if key in ["borer","raker","shears","sieve"] else -1.153,.064)
    print("done")
    get_tree().quit()
