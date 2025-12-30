extends RefCounted

# During a stroke the cursor works against a frozen, posed skin. The
# displacement shown in the studio is a small delta from the last fitted
# pose. Rebuild the actual mesh, attachments, hair and normals on release.
const Field=preload("res://simulation/sculpt_field.gd")
const Kit=preload("res://ui/kit.gd")
const BLOCK=Field.SIZE+2*Field.WIDTH
const RANGES={"radius":["Radius",.072,.59],"strength":["Strength",.05,1.],"hardness":["Firmness",0.,1.]}
var tip=Field.new()
var baseline=Field.new()
var layer=-1
var pixels=PackedByteArray()
var texture:ImageTexture
var moved=.0
var last=Vector2.ZERO
var last_stamp=Vector2.ZERO
var last_uv=Vector2.ZERO
var has_preview=false
var status=0

func projected(s)->float:
    var spacing=maxf(.12,s.distance*2.*tan(deg_to_rad(s.camera.fov*.5)))
    return maxf(4.,tip.radius*s.size.y/spacing)

func draw(s):
    if s.cursor.x<0:return
    if s.dragging not in ["","clay"]:return
    var c=s.cursor
    var ring=projected(s)
    var tint=Kit.GREEN if tip.mode=="raise" else Kit.RED if tip.mode=="carve" else Kit.IVORY if tip.mode=="erase" else Kit.GOLD
    s.overlay.draw_circle(c,ring,Color(tint,.035))
    s.overlay.draw_circle(c,ring,Color("0a1419a6"),false,3.25,true)
    s.overlay.draw_circle(c,ring,Color(tint,.91),false,1.3,true)
    s.overlay.draw_circle(c,ring*(.18+.46*tip.hardness),Color(tint,.5),false,1.,true)
    s.overlay.draw_line(c-Vector2(3,0),c+Vector2(3,0),tint,1.4)
    if tip.mode=="raise":s.overlay.draw_line(c-Vector2(0,3),c+Vector2(0,3),tint,1.4)

func begin(s,p:Vector2)->bool:
    if s.pending:s.generate();s.actor.animate(s.t)
    var part=s.hit(p,"ink")
    if part.is_empty():return false
    s.start_edit.emit("clay",-1)
    tip.load_model(s.model)
    baseline.load_model(s.model)
    layer=part.surface
    s.dragging="clay"
    last=p
    last_stamp=p
    last_uv=part.uv
    moved=0.
    status=0
    if stamp(s,part,1.):preview(s)
    return true

func stamp(s,part:Dictionary,effort:float)->bool:
    if part.is_empty() or part.surface!=layer:return false
    last_uv=part.uv
    return tip.dab(layer,part.uv,Field.metric(s.actor.r,layer,part.uv),effort)

func stroke(s,p:Vector2):
    var delta=p-last
    var span=delta.length()
    if span<.01:return
    var step=clampf(projected(s)*.237,2.,21.)
    var at=step-moved
    var changed=false
    # Arc-length sampling keeps the strength independent of display refresh.
    while at<=span and at<step*96.:
        var probe=last+delta*(at/span)
        if stamp(s,s.hit(probe,"ink"),.361):
            changed=true
            last_stamp=probe
        at+=step
    moved=fposmod(moved+span,step)
    last=p
    if changed:preview(s)

func preview(s):
    s.dirty=true
    if not s.actor.draw_skin:return
    if not has_preview:
        pixels.resize(BLOCK*Field.COUNT)
        pixels.fill(128)
    encode(layer)
    if layer>0 and tip.mirror:encode(1+((layer-1)^1))
    var view=Image.create_from_data(Field.WIDTH,(Field.HEIGHT+2)*Field.COUNT,false,Image.FORMAT_R8,pixels)
    if not texture:texture=ImageTexture.create_from_image(view)
    else:texture.update(view)
    if not has_preview:
        s.actor.material.set_shader_parameter("model_delta",texture)
        s.actor.material.set_shader_parameter("model_preview",true)
    has_preview=true

func encode(slot:int):
    var base=baseline.sheets[slot]
    var sheet=tip.sheets[slot]
    if sheet.is_empty():return
    var first=slot*BLOCK+Field.WIDTH
    if base.is_empty():
        for i in Field.SIZE:pixels[first+i]=sheet[i]
    else:
        for i in Field.SIZE:pixels[first+i]=clampi(128+int(sheet[i])-int(base[i]),0,255)
    # Mirror the periodic edge samples vertically inside each sheet.
    var last_row=first+Field.SIZE-Field.WIDTH
    for i in Field.WIDTH:
        pixels[first-Field.WIDTH+i]=pixels[last_row+i]
        pixels[last_row+Field.WIDTH+i]=pixels[first+i]

func finish(s):
    if moved>.75 and last.distance_to(last_stamp)>1.:
        stamp(s,s.hit(last,"ink"),.361*clampf(moved/(projected(s)*.237),.0,1.))
    if has_preview:
        s.actor.material.set_shader_parameter("model_preview",false)
        s.actor.material.set_shader_parameter("model_delta",null)
        has_preview=false
    if tip.modified:
        tip.save(s.model)
        s.rebuild(s.model)
    layer=-1

func panel(e):
    var x=e.PAD
    var width=e.form_width
    e.btn(e.body,"group:Overview","Anatomy",e.aside-155,e.position_y-6,119,35,"quiet","left",false,14)
    e.heading("Sculpt")
    e.choices("clay",Field.TOOLS.keys(),tip.mode,Field.TOOLS,2,39)
    e.pin_navigation()
    for key in RANGES:
        var limits=RANGES[key]
        var y=e.position_y
        Kit.text(e.body,limits[0],x,y,96,41,15)
        var label=Kit.text(e.body,caption(key),x+width-68,y,68,41,14,Kit.GOLD,Kit.BOLD,2)
        var control=Kit.slider(e.body,x+96,y+9,width-168,24,tip.get(key),limits[1],limits[2])
        control.value_changed.connect(slide.bind(e.s,label,key))
        e.position_y+=41
    e.position_y+=12
    var picked=tip.mirror
    e.btn(e.body,"clay:mirror","Mirror on" if picked else "Mirror off",x,e.position_y,(width-6)*.5,40,"plain","mirror",picked,14)
    e.btn(e.body,"clay:clear","Reset form",x+(width+6)*.5,e.position_y,(width-6)*.5,40,"plain","reset",false,14,Kit.BOLD,"Remove freehand sculpting. Bones, paint and parts stay in place.").disabled=not e.w.draft.has("relief")
    e.position_y+=59
    Kit.line(e.body,x,e.position_y,width)
    e.position_y+=17
    e.heading("Working with skin")
    var explanation={"raise":"Build up the brow, the shoulders or the muscles along the spine.","carve":"Hollow the flanks, define a jawline or cut a groove along the tail.","soften":"Blend raised edges into the surrounding skin with short, overlapping strokes.","erase":"Brush a region back to its original anatomy. Your other changes stay in place."}
    e.note(explanation[tip.mode],56)
    e.note("Drag on bare skin. Start a new stroke for each leg. Parts refit when you release.",56)
    e.btn(e.body,"hold","Resume motion" if e.s.stopped else "Freeze pose",x,e.position_y,width,40,"plain","play" if e.s.stopped else "pause")
    e.position_y+=51

func caption(key:String)->String:
    return "%.0f cm"%(100.*tip.radius) if key=="radius" else "%.0f%%"%(100.*tip.get(key))

func slide(v:float,s,label:Label,key:String):
    tip.set(key,v)
    label.text=caption(key)
    s.overlay.queue_redraw()

func action(e,value:String):
    if value in Field.TOOLS:tip.mode=value
    elif value=="mirror":tip.mirror=not tip.mirror
    elif value in ["smaller","larger"]:
        tip.radius=clampf(tip.radius*(1.17 if value=="larger" else 1./1.17),RANGES.radius[1],RANGES.radius[2])
    elif value=="clear":
        e.w.start()
        e.w.draft.erase("relief")
        e.changed()
        return
    e.refresh()

