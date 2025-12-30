extends "res://ui/ink.gd"
# Choose a lineage before committing its starting DNA. This overlay
# previews the actual playable mesh with its field lighting and animations.
const Catalog=preload("res://simulation/founders.gd")
const Kin=Catalog.KIN
const Design=Catalog.Design
signal action(key:String)
var current="stalker"
var names={}
var editor:LineEdit
var host:Node
var pictures={}
var costs={}
var lineage=1
var allow_back=false
var settled=false
var clock=.0
const REST_TURN=.974
const PREVIEW_BANK=Vector2(-14.13,11.04)
const PORTRAIT_BIT=1<<7
var turn=REST_TURN
var key_light:DirectionalLight3D
var return_angle=-.248
var highlight=.736
var bearing=-2.763
var zoom=1.
var dragging=false
var down=""
var left_margin=.0
var panel=404.
var fade:GradientTexture1D
var voice_at=0.
var samples={}
var tags={}
var intro_time=.0
var field_box=Rect2()

func setup(root:Node,index:int,allow_cancel:bool):
    host=root
    lineage=index
    allow_back=allow_cancel
    setup_menu()
    setup_preview()

func setup_menu():
    K.fill(self)
    mouse_filter=Control.MOUSE_FILTER_STOP
    editor=K.field(self,"Veyr",0,0,260,46,20)
    editor.placeholder_text="Name your species"
    editor.add_theme_font_override("font",NUM)
    editor.add_theme_stylebox_override("focus",K.box(K.CLEAR,K.CLEAR,0,0,4))
    editor.add_theme_color_override("font_selected_color",K.INK)
    editor.add_theme_color_override("selection_color",AU)
    editor.text_changed.connect(func(s):names[current]=s)
    editor.focus_exited.connect(finish_name)
    editor.focus_entered.connect(func():queue_redraw())
    K.tag(editor,"name_hatchling")
    var wash=Gradient.new()
    wash.offsets=PackedFloat32Array([0.,.326,.524,.664,.762,.857,.950,1.])
    wash.colors=PackedColorArray([Color("09100ffc"),Color("0b1314f8"),Color("0b1416ee"),Color("0b1416d5"),Color("091414ad"),Color("08111154"),Color("06121009"),Color("08151100")])
    fade=GradientTexture1D.new()
    fade.width=768
    fade.gradient=wash
    for id in Kin:
        names[id]=Kin[id][1]
        pictures[id]=Wild.plate("founder-"+id)
        costs[id]=Catalog.cost(id)
        var m=Catalog.design(id)
        var q=Wild.stats(m,1)
        tags[id]=[q.life,q.power,q.voice]
    layout()
    resized.connect(layout)

func setup_preview():
    key_light=DirectionalLight3D.new()
    key_light.light_color=Color("ffdfbc")
    key_light.light_cull_mask=PORTRAIT_BIT
    key_light.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
    host.view.add_child(key_light)
    host.w.settle(PREVIEW_BANK)
    choose(current,true)

func finish_name():
    var next=editor.text.strip_edges()
    names[current]=Design.label(next) if next else Kin[current][1]
    editor.text=names[current]
    editor.caret_column=0
    queue_redraw()

func layout():
    if not editor:return
    begin_units()
    left_margin=clampf(dims.x*.05,44.,96.)
    panel=clampf(dims.y*.47,370.,480.)
    if dims.x<1296:panel=minf(panel,dims.x*.311)
    var y=dims.y-168.
    field_box=Rect2(left_margin,y,panel,51.)
    K.rect(editor,(field_box.position.x+16.)*unit,(field_box.position.y+1.)*unit,(panel-62.)*unit,49.*unit)
    editor.add_theme_font_size_override("font_size",roundi(unit*21.))
    var fraction=clampf((left_margin+panel+52.)/dims.x,.255,.421)
    if is_instance_valid(host):host.view.cam.portrait_margin=fraction
    queue_redraw()

func begin_units():
    var ratio=minf(size.x/1196.,size.y/768.)
    unit=clampf(Wild.settings.ui_scale,.8,maxf(.81,minf(1.25,ratio)))
    dims=size/unit

func choose(id:String,immediate=false):
    if not id in Kin:return
    if editor.has_focus():editor.release_focus()
    if current==id and not immediate:return
    current=id
    editor.text=names[id]
    editor.caret_column=0
    if not immediate:
        host.cue("focus")
        clock=.0
    var world=host.w
    var new_model=Catalog.design(current)
    world.b.erase("vocal")
    host.audio_mix.stop_local_calls()
    world.player.model=new_model
    world.player.name=names[id]
    world.refresh_stats()
    world.player.health=world.health_max
    var hero=host.view.actors.hero
    if id in samples:hero.install(samples[id])
    else:
        host.view.actors.grow(world)
        samples[id]=hero.sculpt
    if not immediate:
        turn=REST_TURN
        zoom=1.
    voice_at=.0
    update(.0,true)
    queue_redraw()

func tone():
    if voice_at>0.:return
    var world=host.w
    var note=world.Calls.character(world.player.model)
    voice_at=.78
    world.b.vocal=note
    world.b.vocal_at=world.clock
    host.audio_mix.vocal(note,.796)
    queue_redraw()

func update(dt:float,force=false):
    var world=host.w
    clock+=dt
    if intro_time<14. and intro_time+dt>=14.:queue_redraw()
    if clock>=.31 and clock-dt<.31:queue_redraw()
    intro_time+=dt
    world.clock+=dt
    world.camera_yaw=bearing
    world.player.yaw=bearing+turn+(.023*sin(.384*clock) if not (dragging or Wild.settings.reduce_motion) else .0)
    world.b.sing=voice_at
    world.b.look=return_angle*cos(turn-REST_TURN)+.044*sin(1.241*clock)
    var f=Wild.dir(bearing+.72)
    key_light.look_at(key_light.global_position-Vector3(f.x,.871,f.y),Vector3.UP)
    key_light.light_energy=highlight
    host.view.actors.hero.body.layers|=PORTRAIT_BIT
    if voice_at>0.:queue_redraw()
    voice_at=maxf(.0,voice_at-dt)
    if clock<.31 and not Wild.settings.reduce_motion:queue_redraw()
    host.view.cam.portrait_zoom=zoom
    host.view.move(dt,force)
    if not settled and intro_time>.35:
        settled=true
        queue_redraw()

func leave_preview():
    if is_instance_valid(key_light):
        key_light.visible=false
        key_light.queue_free()
        key_light=null
    if is_instance_valid(host) and host.view and host.view.actors.hero:
        host.view.actors.hero.body.layers&=~PORTRAIT_BIT

func restore_camera():
    leave_preview()
    var world=host.w
    world.settle(Wild.Continent.ENTRY)
    world.player.yaw=-.476
    world.camera_yaw=-2.967
    world.camera_pitch=-.152
    world.camera_zoom=.896
    host.view.cam.manual=2.4
    world.b.sing=.0
    world.b.look=world.entry_gaze()
    world.clock=.0
    host.view.cam.portrait_margin=0.
    host.view.cam.portrait_zoom=1.
    host.view.cam.tremor=.0
    host.view.cam.centered=false
    host.view.move(.01,true)

func button(id:String,caption:String,icon:String,box:Rect2,primary=false):
    var over=hit(id,box)
    var pressed=down==id and over
    var fill=AU if primary else Color("e1f5f01c")
    var txt=VOID if primary else IV
    if over:fill=Color("ffdb95") if primary else Color("e6f8f334")
    if pressed:
        box=box.grow(-2.)
        fill=fill.darkened(.1)
    slab(box.position.x,box.position.y,box.size.x,box.size.y,fill,K.CLEAR,36,0,primary)
    var c=box.get_center()
    var n=18 if panel>398. else 17
    var inset=(width(caption,n,NUM)+30.)*.5
    var first=c.x-inset
    var y=c.y-NUM.get_height(n)*.5
    glyph(icon,first+10.+(width(caption,n,NUM)+10. if primary else 0.),c.y,21.,txt)
    label(caption,first+(.0 if primary else 30.),y,n,txt,NUM,0,0)

func portrait(id:String,center:Vector2,radius:float,bounds:Rect2):
    var over=hit(id,bounds)
    var chosen=id==current
    var fast=Wild.settings.reduce_motion or clock>.29
    var f=1. if fast else 1.-pow(1.-minf(1.,clock/.28),3.)
    var grow=(1. if fast else 1.-cos(f*PI*.5)) if chosen else 0.
    if (down==id and over):radius-=2.
    elif chosen:radius+=2.*grow
    elif over:radius+=2.
    var fill=Color("f8cc8139") if chosen else Color("ecfaf84b") if over else Color("e7f1ed18")
    circle(center,radius,fill)
    var light=1. if chosen or over else .828
    disc(pictures[id],center,radius-.5,Vector2(.481,.502),.475,.0,Color(light,light,light))
    if chosen or over:arc(center,radius+4.,AU if chosen else IV,1.,2.9 if chosen else 1.6)
    if chosen:
        var badge=center+Vector2(.783,.681)*radius
        circle(badge,14.,VOID)
        circle(badge,11.6,AU)
        glyph("check",badge.x,badge.y,17.,VOID)

func _draw():
    if not editor:return
    begin()
    var l=left_margin
    var r=l+panel
    var h=dims.y
    var y=field_box.position.y
    var tag=Kin[current]
    draw_texture_rect(fade,Rect2(.0,.0,(r+11.)/.758,h),false)
    var small=h<797.
    var top=28. if small else clampf(h*.061,39.,104.)
    var brand_size=31 if small else 34
    emblem(Vector2(l+18.,top+22.),40.,AU)
    spread("Bloomwild",l+52.,top-.5,brand_size,IV,TITLE,.8,0,0)
    var start=top+clampf((h-566.)*.265,57.,119.)
    var caption_size=29 if small else 33
    label("Choose your ancestor",l,start,caption_size,IV,NUM,0,0)
    var grid_y=start+(59. if small else 72.)
    var space_y=clampf((y-grid_y-234.)*.5,88.,panel*.285)
    var radius=minf(space_y*.401,panel*.124)
    var edge=radius+6.
    var step_x=(panel-edge*2.)*.5
    for i in Kin.size():
        var center=Vector2(l+edge+(i%3)*step_x,grid_y+(.5+floori(i/3.))*space_y)
        portrait(Kin.keys()[i],center,radius,Rect2(center-Vector2.ONE*space_y*.5,Vector2.ONE*space_y))
    var end=grid_y+2.*space_y
    var a=end+clampf((y-end-168.)*.48,12.,52.)
    var cost=costs[current]
    var f=1. if Wild.settings.reduce_motion else smoothstep(.0,.24,clock)
    var an=a+5.*(1.-f)
    label(tag[0],l,an,29,IV,NUM,0,0)
    var amount="%d DNA left"%(Catalog.Parts.STARTER_DNA-cost)
    var d=width(amount,16)
    glyph("dna",r-d-19.,an+21.,20.,AU)
    label(amount,r,an+10.,16,AU,NUM,2,0)
    var lines=tag[3].split("\n")
    for j in lines.size():
        var n=17 if width(lines[j],18,BODY)>panel else 18
        label(lines[j],l,an+48.+j*24.,n,DUST,BODY,0,0)
    var stats=tags[current]
    var x=l
    for j in 3:
        var key=["Health","Bite","Song"][j]
        var count=str(stats[j])
        glyph(["heart","bite","sing"][j],x+10.,an+123.,19.,DUST)
        x+=26.
        x+=label(key,x,an+112.,16,DUST,BODY,0,0)+7.
        x+=label(count,x,an+111.,17,IV,NUM,0,0)+27.
    label("Species name",l+1.,y-33.,16,IV,NUM,0,0)
    var ready=editor.has_focus()
    var hot=hit("rename",field_box)
    var border=AU if ready else Color("f5f7fd83") if hot else K.CLEAR
    slab(l,y,panel,field_box.size.y,Color("dcefef19"),border,14,2 if ready else 1)
    glyph("pencil",r-27.,y+25.,18.,AU if ready or hot else DUST)
    y+=69.
    var first=roundf(panel*.441)
    var on_pad=is_instance_valid(host) and host.get("controller") and host.controller.live
    button("edit","X   Customize" if on_pad else "Customize","dna",Rect2(l,y,first,55.))
    button("enter","A   Enter the wild" if on_pad else "Enter the wild","arrow",Rect2(l+first+11.,y,panel-first-11.,55.),true)
    var sx=dims.x-54.
    var on=hit("sound",Rect2(sx-25.,26.,50.,50.))
    circle(Vector2(sx,51.),24.,Color("091111eb") if on else Color("081213ac"))
    glyph("sound" if Wild.settings.sound else "muted",sx,51.,23.,AU if on else IV)
    var mid=(dims.x+r)*.5
    var foot_y=h-74.
    var over=hit("call",Rect2(mid-65.,foot_y-3,130.,47.))
    var bright=over or voice_at>0.
    slab(mid-64.,foot_y,128.,44.,Color("0e1a1bea") if bright else Color("081211c6"),K.CLEAR,26)
    glyph("voice",mid-37.,foot_y+22.,21.,AU if bright else IV)
    label("Y   Call" if on_pad else "Hear call",mid-18.,foot_y+10.,16,AU if bright else IV,NUM,0,0)
    if voice_at>0. and not Wild.settings.reduce_motion:
        var v=clampf(voice_at/.78,.001,1.)
        arc(Vector2(mid-37.,foot_y+22.),9.+(1.-v)*13.,Color(AU,v),1.,1.6)
    if intro_time<14. or hover=="call" or dragging or not is_instance_valid(host):
        label("RS   Turn" if on_pad else "Drag to turn",mid-90.,foot_y+11.,16,IV,NUM,2,6)
        label("LT / RT   Zoom" if on_pad else "Scroll to zoom",mid+90.,foot_y+11.,16,IV,NUM,0,6)
    if allow_back:
        hit("return",Rect2(l,h-43.,165.,39.))
        glyph("back",l+9.,h-22.,18.,IV)
        label("Back to lineages",l+28.,h-33.,15,AU if hover=="return" else IV)

func invoke(key:String):
    dragging=false
    down=""
    if key in Kin:
        choose(key)
        return
    if key=="rename":
        editor.grab_focus()
        return
    if key=="call":
        tone()
        return
    if key=="sound":
        Wild.settings.sound=not Wild.settings.sound
        host.settings_changed("sound")
        if Wild.settings.sound:host.cue("toggle_on")
        if not Wild.test_run:Wild.save_settings()
        queue_redraw()
        return
    if key=="return" and not allow_back:return
    if key in ["edit","enter","return"]:
        if editor.has_focus():editor.release_focus()
        finish_name()
        host.cue("back" if key=="return" else "attach" if key=="edit" else "success")
        action.emit(key)

func control(e:InputEvent)->bool:
    if e is InputEventKey:
        if editor.has_focus():
            if e.pressed and e.keycode==KEY_ESCAPE:
                editor.release_focus()
                return true
            return false
        if not e.pressed or e.echo or e.is_command_or_control_pressed():return false
        var code=e.keycode
        if code in [KEY_ENTER,KEY_KP_ENTER]:invoke("enter")
        elif code==KEY_SPACE:invoke("call")
        elif code==KEY_V:invoke("edit")
        elif code==KEY_U:invoke("sound")
        elif code==KEY_ESCAPE:invoke("return")
        elif code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
            var delta={KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-3,KEY_DOWN:3}[code]
            var ids=Kin.keys()
            choose(ids[posmod(ids.find(current)+delta,ids.size())])
        elif code>=KEY_1 and code<=KEY_6:choose(Kin.keys()[code-KEY_1])
        elif code==KEY_C:turn=1.124;zoom=1.
        else:return false
        return true
    if e is InputEventMouseMotion:
        if dragging:
            turn=wrapf(turn+e.relative.x*.012,-PI,PI)
        else:pick(e.position)
        return false
    if e is InputEventMouseButton:
        if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
            if e.position.x>field_box.end.x*unit:
                var delta=(-1. if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.)*maxf(.05,e.factor)
                zoom=clampf(zoom*exp(delta*.111),.61,1.28)
            return true
        if e.button_index!=MOUSE_BUTTON_LEFT:return false
        if editor.get_global_rect().has_point(e.position) and not dragging:return false
        var id=key_at(e.position)
        if e.pressed:
            down=id
            queue_redraw()
            dragging=not id and e.position.x>field_box.end.x*unit
            if editor.has_focus():editor.release_focus()
        else:
            var prev=down
            dragging=false
            down=""
            queue_redraw()
            if prev and prev==id:invoke(id)
        return true
    if e is InputEventMagnifyGesture:
        zoom=clampf(zoom/maxf(.1,e.factor),.61,1.28)
        return true
    if e is InputEventPanGesture:
        turn=wrapf(turn+e.delta.x*.024,-PI,PI)
        return true
    return false

