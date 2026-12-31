extends RefCounted
# Godot's SDL layout is positional, including for PlayStation and Switch pads.
# One active device at a time. Never poll a missing device as a pressed key.
const AXES={JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}
const FIELD={JOY_BUTTON_A:"jump",JOY_BUTTON_B:"dash",JOY_BUTTON_X:"use",JOY_BUTTON_Y:"technique",
    JOY_BUTTON_LEFT_SHOULDER:"sense",JOY_BUTTON_RIGHT_SHOULDER:"sing",JOY_BUTTON_LEFT_STICK:"center",JOY_BUTTON_RIGHT_STICK:"pack",
    JOY_BUTTON_DPAD_LEFT:"food",JOY_BUTTON_DPAD_UP:"hail",JOY_BUTTON_DPAD_RIGHT:"cycle",JOY_BUTTON_DPAD_DOWN:"offer"}
const ACTIONS={"bite":"RT","sing":"RB","sense":"LB","dash":"B","use":"X","jump":"A","technique":"Y",
    "cycle":"Right","hail":"Up","offer":"Down","food":"Left","pack":"RS","call":"LT+Y","journal":"View","pause":"Menu"}
const CHORD={JOY_BUTTON_RIGHT_STICK:"outing",JOY_BUTTON_A:"glide",JOY_BUTTON_Y:"call",JOY_BUTTON_DPAD_UP:"map",JOY_BUTTON_DPAD_LEFT:"journal",JOY_BUTTON_DPAD_RIGHT:"goals",JOY_BUTTON_DPAD_DOWN:"instincts"}
const K=preload("res://ui/kit.gd")
var pulse=preload("res://ui/feedback.gd").new()
var live=false
var device=-1
var left=Vector2.ZERO
var right=Vector2.ZERO
var trigger_l=.0
var trigger_r=.0
var trigger_surface=""
var quiet_lt=false
var quiet_rt=false
var jump=false
var sense=false
var pointer_down=false
var sending=false
var focused=true
var repeat=.0
var previous=0
var position=Vector2.INF
var cursor:Control
var overlay:CanvasLayer
var moved=false
var in_editor=false
var last_button_time=-10.
var last_button_pos=Vector2.ZERO
var editor_tip=true
var left_quiet=false
var current_page=""

func setup(game):
    overlay=CanvasLayer.new()
    overlay.layer=100
    game.add_child(overlay)
    cursor=Control.new()
    overlay.add_child(cursor)
    cursor.mouse_filter=Control.MOUSE_FILTER_IGNORE
    cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    cursor.hide()
    cursor.draw.connect(draw)
    Input.joy_connection_changed.connect(connection.bind(weakref(game)))

func connection(id:int,connected:bool,host:WeakRef):
    if connected or id!=device:return
    var game=host.get_ref()
    if not game:return
    var pause=live and not game.modal and game.in_game and not game.exiting
    reset(game)
    if pause:game.open_page("pause")

func select(game,on:bool):
    if live==on:return
    live=on
    game.hud.pad=live
    game.panels.pad=live
    if is_instance_valid(game.edit):game.edit.set_controller(live,editor_tip)
    if game.choosing:game.choosing.queue_redraw()
    game.hud.queue_redraw()
    game.panels.queue_redraw()
    if cursor:cursor.visible=live and (in_editor or moved)

func reset(game):
    pulse.stop()
    if pointer_down and not game.exiting:button(game,false)
    select(game,false)
    right=Vector2.ZERO
    left=Vector2.ZERO
    trigger_l=.0
    trigger_r=.0
    trigger_surface=""
    quiet_lt=false
    quiet_rt=false
    previous=0
    jump=false
    sense=false
    device=-1
    moved=false
    pointer_down=false
    editor_tip=true

static func stick(v:Vector2)->Vector2:
    var mag=v.length()
    if mag<=.185:return Vector2.ZERO
    return v.normalized()*clampf((mag-.185)/.815,0.,1.)

func motion()->Vector2:
    if not live or not focused:return Vector2.ZERO
    return stick(left)

func sprint()->bool:
    return live and trigger_l>.48

func send(game,event:InputEvent):
    sending=true
    game.get_viewport().push_input(event,true)
    sending=false

func click_event(is_down:bool,mouse_button:int=MOUSE_BUTTON_LEFT,amount=1.)->InputEventMouseButton:
    var e=InputEventMouseButton.new()
    e.position=position
    e.global_position=position
    e.button_index=mouse_button
    e.button_mask=MOUSE_BUTTON_MASK_LEFT if is_down and mouse_button==MOUSE_BUTTON_LEFT else 0
    e.pressed=is_down
    e.factor=amount
    return e

func button(game,is_down:bool):
    if not position.is_finite():position=game.get_viewport().get_visible_rect().size*.5
    if is_down==pointer_down:return
    var e=click_event(is_down)
    pointer_down=is_down
    if is_down:
        e.double_click=game.playclock-last_button_time<.363 and last_button_pos.distance_to(position)<9.
        last_button_time=game.playclock
        last_button_pos=position
    send(game,e)
    if cursor:cursor.queue_redraw()

func show_cursor(game):
    if not moved:
        position=game.get_viewport().get_visible_rect().size*.5
        if is_instance_valid(game.edit) and not game.proving:position=game.edit.s.get_global_rect().get_center()
    moved=true
    if cursor:cursor.show()

func point(game,motion_px:Vector2):
    # Mouse takeover clears moved, even if the editor stays open. Honor
    # the next stick motion so a click cannot recenter an aimed pointer.
    moved=true
    var dims=game.get_viewport().get_visible_rect().size
    if not position.is_finite():position=dims*.5
    var last=position
    position=(position+motion_px).clamp(Vector2.ONE*2.,dims-Vector2.ONE*3.)
    var e=InputEventMouseMotion.new()
    e.position=position
    e.global_position=position
    e.relative=position-last
    e.button_mask=MOUSE_BUTTON_MASK_LEFT if pointer_down else 0
    send(game,e)
    if cursor:cursor.queue_redraw()

func issue(game,k:int,reverse=false):
    var event=InputEventKey.new()
    event.keycode=k
    event.physical_keycode=k
    event.pressed=true
    event.shift_pressed=reverse
    if game.proving:game.proving._input(event)
    elif is_instance_valid(game.edit):game.edit._input(event)
    elif game.choosing:game.choosing.control(event)
    else:game.keyboard(event)

func draw():
    if not position.is_finite():return
    cursor.draw_circle(position,12.,Color("071018bf"),true,-1.,true)
    cursor.draw_circle(position,10.,K.GOLD if pointer_down else K.IVORY,false,2.,true)
    cursor.draw_circle(position,4.8 if pointer_down else 2.7,K.GOLD,true,-1.,true)

func menu_action(game,k:int):
    if k==JOY_BUTTON_B or k==JOY_BUTTON_START or k==JOY_BUTTON_BACK and game.page=="quick":
        issue(game,KEY_ESCAPE)
        return
    if k==JOY_BUTTON_RIGHT_STICK and game.page in ["map","home","den"]:
        issue(game,KEY_N)
        return
    if game.page=="photo":
        var photo={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_Y:KEY_F,JOY_BUTTON_X:KEY_TAB,
            JOY_BUTTON_LEFT_SHOULDER:KEY_G,JOY_BUTTON_RIGHT_SHOULDER:KEY_C,
            JOY_BUTTON_BACK:KEY_J}
        if k in AXES:issue(game,AXES[k])
        elif k==JOY_BUTTON_RIGHT_STICK:game.panels.activate("thirds")
        elif k in photo:issue(game,photo[k])
        return
    if k==JOY_BUTTON_A and moved:
        button(game,true)
        return
    if k in AXES or k in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
        moved=false
        cursor.hide()
        if game.page=="map" and game.panels.nav.key=="chart":game.panels.nav.clear()
    if k in AXES:
        if game.page!="rest" and not game.panels.nav.key:issue(game,KEY_TAB)
        issue(game,AXES[k])
    elif k==JOY_BUTTON_A:
        if not game.panels.nav.key and game.page not in ["pause","complete","faint","album","race","tailwind","intro"]:
            issue(game,KEY_TAB)
        else:issue(game,KEY_ENTER)
    elif k in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
        if game.page in game.Panels.PAGES:
            var pages=game.Panels.PAGES.keys()
            var which=posmod(pages.find(game.page)+(-1 if k==JOY_BUTTON_LEFT_SHOULDER else 1),pages.size())
            game.open_page(pages[which],"",true)
            return
        issue(game,KEY_TAB,k==JOY_BUTTON_LEFT_SHOULDER)
    elif k==JOY_BUTTON_Y:issue(game,KEY_PAGEDOWN)
    elif k==JOY_BUTTON_X:issue(game,KEY_PAGEUP)

func builder_action(game,k:int):
    if game.proving:
        var test={JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_BACK:KEY_ESCAPE,JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_B:KEY_3,JOY_BUTTON_X:KEY_E,JOY_BUTTON_Y:KEY_X,
            JOY_BUTTON_DPAD_RIGHT:KEY_Z,JOY_BUTTON_DPAD_DOWN:KEY_H,JOY_BUTTON_DPAD_LEFT:KEY_R,JOY_BUTTON_DPAD_UP:KEY_Y,JOY_BUTTON_RIGHT_SHOULDER:KEY_2,JOY_BUTTON_LEFT_STICK:KEY_C,JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_STICK:KEY_PAGEUP}
        if k in test:issue(game,test[k])
        return
    var e=game.edit
    if e.file_dialog and is_instance_valid(e.file_dialog):return
    if k==JOY_BUTTON_A:
        show_cursor(game)
        button(game,true)
    elif k in [JOY_BUTTON_B,JOY_BUTTON_BACK]:issue(game,KEY_ESCAPE)
    elif e.modal=="row":
        if k==JOY_BUTTON_X:issue(game,KEY_SPACE)
        elif k==JOY_BUTTON_Y:issue(game,KEY_H)
        elif k==JOY_BUTTON_START:issue(game,KEY_ENTER)
        elif k in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:issue(game,KEY_TAB)
    elif e.modal=="voice":
        if k in AXES and e.calls_panel.wild:issue(game,AXES[k])
        elif k==JOY_BUTTON_X:issue(game,KEY_SPACE)
        elif k==JOY_BUTTON_Y:issue(game,KEY_F)
        elif k==JOY_BUTTON_RIGHT_SHOULDER:issue(game,KEY_M)
        elif k==JOY_BUTTON_LEFT_SHOULDER:issue(game,KEY_R)
        elif k==JOY_BUTTON_START:issue(game,KEY_ENTER)
    elif e.modal:return
    elif k==JOY_BUTTON_X:issue(game,KEY_SPACE)
    elif k==JOY_BUTTON_Y:issue(game,KEY_T)
    elif k==JOY_BUTTON_START:
        if not e.name_edit.has_focus():e.act("apply")
    elif k in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
        e.act("undo" if k==JOY_BUTTON_LEFT_SHOULDER else "redo")
    elif k==JOY_BUTTON_DPAD_UP:issue(game,KEY_TAB)
    elif k==JOY_BUTTON_DPAD_LEFT:e.act("page:Anatomy")
    elif k==JOY_BUTTON_DPAD_RIGHT:e.act("page:Details")
    elif k==JOY_BUTTON_DPAD_DOWN:issue(game,KEY_X)
    elif k==JOY_BUTTON_LEFT_STICK:
        editor_tip=not editor_tip
        e.set_controller(live,editor_tip)

func press(game,k:int):
    # The founder preview stays alive behind its editor until the player
    # either hatches or goes back. Only the frontmost surface takes input.
    if is_instance_valid(game.edit):builder_action(game,k);return
    if game.choosing:
        if k in AXES:issue(game,AXES[k])
        elif k in [JOY_BUTTON_A,JOY_BUTTON_START]:issue(game,KEY_ENTER)
        elif k==JOY_BUTTON_B:issue(game,KEY_ESCAPE)
        elif k==JOY_BUTTON_X:issue(game,KEY_V)
        elif k==JOY_BUTTON_Y:issue(game,KEY_SPACE)
        return
    if game.page:menu_action(game,k);return
    if k==JOY_BUTTON_START:
        game.actuate("pause")
        return
    if game.finish>.0:game.finish=.001;return
    if game.w.nacre.active and not game.w.duet:
        if k==JOY_BUTTON_X:game.actuate("use")
        elif k==JOY_BUTTON_B:game.actuate("cancel")
        return
    if game.w.duet:
        var duet={JOY_BUTTON_X:"note-0",JOY_BUTTON_A:"note-1",JOY_BUTTON_Y:"note-2",JOY_BUTTON_B:"leave-song",JOY_BUTTON_LEFT_SHOULDER:"replay"}
        if k in duet:game.actuate(duet[k])
        return
    if k==JOY_BUTTON_BACK:
        if trigger_l>.48:game.actuate("evolve")
        else:game.open_page("quick")
        return
    if k==JOY_BUTTON_B and game.w.route:
        # A stick deflection and B can arrive before movement clears
        # auto-approach. In a fight, count them as the prompted dash.
        game.actuate("cancel")
        if game.w.battle>0. and motion().length_squared()>.09:game.actuate("dash")
        return
    # Holding sprint must not open a notebook instead of accepting
    # the visible lesson prompt. Other LT shortcuts remain available.
    if k==JOY_BUTTON_DPAD_LEFT and trigger_l>.48 and game.w.offering.picking(game.w):
        game.actuate("food")
        return
    if game.w.outing.active and trigger_l>.48 and k in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT]:
        var hint=game.w.outing.action(game.w,true)
        if k==JOY_BUTTON_DPAD_UP and hint=="Up" or k==JOY_BUTTON_DPAD_LEFT and hint=="Left":
            game.actuate(FIELD[k])
            return
    if k!=JOY_BUTTON_A and trigger_l>.48 and k in CHORD:game.actuate(CHORD[k])
    elif k in FIELD:game.actuate(FIELD[k])

# A trigger can mean sprint in the field, zoom on the map, or scroll
# in the studio. The press that opened a page belongs to the old view
# until release. The other trigger stays usable without a delay.
func guard_triggers(game):
    var next="test" if game.proving else "editor" if is_instance_valid(game.edit) else "founder" if game.choosing else game.page
    if next==trigger_surface:return
    trigger_surface=next
    if trigger_l>.12:quiet_lt=true
    if trigger_r>.12:quiet_rt=true
    trigger_l=.0
    trigger_r=.0

func input(game,event:InputEvent)->bool:
    if sending:return false
    if not (event is InputEventJoypadMotion or event is InputEventJoypadButton):
        if live and (event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed or
            event is InputEventMouseMotion and event.relative.length()>1.2):reset(game)
        return false
    if not focused:return true
    if event is InputEventJoypadMotion:
        if not live and absf(event.axis_value)<.24:return true
        if live and event.device!=device:return true
    if not live or device!=event.device:
        if event is InputEventJoypadButton and not event.pressed:return true
        reset(game)
        select(game,true)
        device=event.device
    guard_triggers(game)
    if event is InputEventJoypadButton:
        var k=event.button_index
        if k==JOY_BUTTON_A:jump=event.pressed
        if k==JOY_BUTTON_LEFT_SHOULDER:
            sense=event.pressed and (is_instance_valid(game.proving) or not game.page and not is_instance_valid(game.edit) and not game.choosing and not game.w.duet)
        if event.pressed:press(game,k)
        elif pointer_down and k==JOY_BUTTON_A:button(game,false)
    else:
        var v=clampf(event.axis_value,-1.,1.)
        match event.axis:
            JOY_AXIS_LEFT_X:left.x=v
            JOY_AXIS_LEFT_Y:left.y=v
            JOY_AXIS_RIGHT_X:right.x=v
            JOY_AXIS_RIGHT_Y:right.y=v
            JOY_AXIS_TRIGGER_LEFT:
                if v<.10:quiet_lt=false
                trigger_l=.0 if quiet_lt else v
            JOY_AXIS_TRIGGER_RIGHT:
                if v<.10:quiet_rt=false
                if quiet_rt:return true
                if v>.68 and trigger_r<=.68:
                    if game.proving:issue(game,KEY_1)
                    elif not game.modal and not game.w.duet:game.actuate("bite")
                trigger_r=v
    return true

func feedback(game,e:Dictionary):
    if not live or not focused or game.modal or game.exiting or game.finish>0.:return
    pulse.accept(e,game.w.player.pos,game.w.clock,device,Wild.settings.vibration,Wild.settings.reduce_motion)

func tick(game,dt:float):
    if not live or not focused:return
    guard_triggers(game)
    if current_page!=game.page:
        current_page=game.page
        left_quiet=stick(left).length()>.0
        if not pointer_down and not in_editor:
            moved=false
            cursor.hide()
    var l=stick(left)
    if not l:left_quiet=false
    if left_quiet:l=Vector2.ZERO
    var r=stick(right)
    var desk=is_instance_valid(game.edit) and not game.proving
    if in_editor!=desk:
        if pointer_down:button(game,false)
        in_editor=desk
        moved=false
        editor_tip=desk
        if desk:show_cursor(game)
        else:cursor.hide()
    if desk or game.page and game.page!="photo":
        if desk:
            var s=game.edit.s
            game.edit.set_controller(live,editor_tip)
            if l:point(game,l*(170.+869.*l.length())*dt)
            if r and (not game.edit.modal or game.edit.modal in ["row","inherit","lineage","voice","gait"]):
                s.yaw=wrapf(s.yaw-r.x*dt*2.77,-PI,PI)
                s.pitch=clampf(s.pitch+r.y*dt*1.87,-1.1,1.33)
                s.dirty=true
            if absf(trigger_l-trigger_r)>.17:
                var dir=trigger_l-trigger_r
                if position.x<game.edit.aside and not game.edit.modal and not game.edit.studio_only:
                    game.edit.bar.scroll_vertical-=roundi(dir*dt*745.)
                elif game.edit.modal:
                    if position.is_finite():send(game,click_event(true,MOUSE_BUTTON_WHEEL_UP if dir>0 else MOUSE_BUTTON_WHEEL_DOWN,absf(dir)*dt*9.))
                else:s.zoom_by(dir*dt*1.63)
            return
        if r:
            show_cursor(game)
            point(game,r*(247.+739.*r.length())*dt)
        elif l:
            var k=(KEY_LEFT if l.x<0 else KEY_RIGHT) if absf(l.x)>absf(l.y) else (KEY_UP if l.y<0 else KEY_DOWN)
            repeat-=dt
            if repeat<=.0 or previous!=k:
                moved=false
                cursor.hide()
                if game.page!="rest" and not game.panels.nav.key:issue(game,KEY_TAB)
                else:issue(game,k)
                repeat=.131 if previous==k else .362
                previous=k
        else:previous=0
        if game.page=="map" and absf(trigger_l-trigger_r)>.14:
            var at=position/game.panels.unit if moved else game.panels.map_box.get_center()
            game.panels.zoom_by(exp((trigger_r-trigger_l)*dt*1.427),at)
        return
    if moved:
        cursor.hide()
        moved=false
        pointer_down=false
    if game.choosing and not game.proving:
        if r:game.choosing.turn=wrapf(game.choosing.turn+r.x*dt*2.43,-PI,PI)
        game.choosing.zoom=clampf(game.choosing.zoom*exp((trigger_l-trigger_r)*dt*1.23),.61,1.28)
    elif r and not game.w.duet:
        var camera=game.proving.lens if game.proving else game.view.cam
        camera.orbit(game.proving.sim if game.proving else game.w,r*dt*391.)
        if game.page=="photo":game.update_photo()
    if game.page=="photo" and absf(trigger_l-trigger_r)>.15:
        game.view.cam.magnify(game.w,(trigger_l-trigger_r)*dt)
        game.update_photo()

