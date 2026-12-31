extends RefCounted
# The field notebook is drawn by hand, so traverse the same live hit boxes
# as a pointer. Coordinates are in the UI's logical pixel space.
const AXES={KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN,KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT}
const PASS=["chart","unavailable","me","empty","rest_time:clock"]
const ACCEPT=[KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
var key=""
var last_rect=Rect2()

func clear():
    key=""
    last_rect=Rect2()

func eligible(e,entry:Array)->bool:
    if not entry[0] or entry[0] in PASS:return false
    var rect=entry[1]
    if rect.size.x<6. or rect.size.y<6.:return false
    var center=rect.get_center()
    if not Rect2(Vector2.ZERO,e.dims).has_point(center):return false
    return e.key_at(center*e.unit)==entry[0]

func move(e,entry:Array,feedback=true):
    if feedback and key!=entry[0]:e.cue.emit("focus")
    key=entry[0]
    last_rect=entry[1]
    e.hover=key
    e.mouse=last_rect.get_center()
    e.queue_redraw()

func nearest(e,options:Array,dir:Vector2):
    var best=INF
    var answer=[]
    var axis=dir.abs()
    var side=dir.orthogonal().abs()
    for entry in options:
        if entry[0]==key:continue
        var rect:Rect2=entry[1]
        var delta=rect.get_center()-last_rect.get_center()
        var front=delta.dot(dir)
        if front<5.:continue
        # Keep vertical navigation in the same column on irregular grids,
        # and let broad enclosing rows lead to the closest aligned button.
        var gap=maxf(.0,front-.5*(last_rect.size+rect.size).dot(axis))
        var drift=absf(delta.dot(side))
        var missing=maxf(.0,drift-.5*(last_rect.size+rect.size).dot(side))
        var merit=front+gap*.3+drift*1.28+missing*2.8
        if drift>front and missing>5.:merit+=212.
        if merit<best:best=merit;answer=entry
    if answer:move(e,answer)

func first(e,entries:Array)->Array:
    var initial=""
    match e.page:
        "pause","race","complete":initial="continue"
        "faint":initial="rematch" if e.w.can_retry_guardian() else "rescue"
        "pouch":initial="snack" if e.w.can_snack() else "parts"
        "tailwind":initial="depart" if e.w.has_wings() else "open_wings"
        "quick":initial="quick:goals"
        "rest":
            for entry in entries:
                if entry[0].begins_with("sleep:"):return entry
        "map":initial="show_shelters:1" if e.shelter_index else "locate"
        "journal":
            initial="specimen:"+e.species if e.listing=="Species" else "list:"+e.listing
        "options":initial="option:"+e.option_tab
        "instincts":initial="choice:"+e.inspect_ability
        "skills":initial="skill:"+e.skill_tree.chosen
        "intro":initial="tutorial_start"
        "feats":initial="track_rival" if e.w.p.nemesis else "close"
        "help":initial="help_tab:"+str(e.guide_page)
        "goals":
            initial="chapter:"+str(e.chapter)
            for entry in entries:
                if entry[0].begins_with("track:"):return entry
        "confirm":initial="close"
        "trial":initial="challenge:peace" if e.w.offering.site==e.selected_trial and not e.w.offering.needed(e.w) else "challenge:fight"
    for entry in entries:
        if entry[0]==initial:return entry
    return entries[0]

func nudge(e,step:int):
    if not e.sliders.has(key):return
    var s=e.sliders[key]
    var k=key.get_slice(":",1)
    var val=.0
    var inc=.05
    if k=="position":
        if not e.soundscape or not e.soundscape.solo.stream:return
        val=e.soundscape.solo.get_playback_position()
        inc=5.
    elif k in e.photo_mods:
        val=e.photo_mods[k]
        inc=(s[3]-s[2])*.04
    elif k in Wild.settings:val=Wild.settings[k]
    else:return
    var next=clampf(val+inc*step,s[2],s[3])
    if is_equal_approx(next,val):return
    e.mouse.x=s[0]+inverse_lerp(s[2],s[3],next)*s[1]
    e.adjust_option(key)
    if k in Wild.settings:Wild.save_settings()
    e.cue.emit("sample_"+k if k in ["effects","music","ambience"] else "focus")

func handle(e,event:InputEventKey)->bool:
    var k=event.keycode
    if k not in AXES and k not in ACCEPT and k not in [KEY_TAB,KEY_PAGEUP,KEY_PAGEDOWN]:return false
    if e.page=="photo" or e.page=="journal" and e.journal.inspecting:return false
    if e.page in ["album","licenses"] and not key and k!=KEY_TAB:return false
    if k in [KEY_PAGEUP,KEY_PAGEDOWN]:
        if e.page=="licenses":return false
        if not e.row_max:return true
        e.top=clampi(e.top+(-1 if k==KEY_PAGEUP else 1),0,e.row_max)
        if key:e.hover="";clear()
        e.cue.emit("focus")
        e.queue_redraw()
        return true
    if not key and k in ACCEPT:return false
    var entries=[]
    var at=-1
    for entry in e.hits:
        if eligible(e,entry):
            if entry[0]==key:at=entries.size()
            entries.append(entry)
    if not entries:return true
    if e.page=="rest" and k in [KEY_LEFT,KEY_RIGHT]:
        var target="sleep:dawn" if k==KEY_LEFT else "sleep:night"
        for entry in entries:
            if entry[0]==target:
                move(e,entry)
                return true
        e.hover=""
        clear()
        e.queue_redraw()
        e.cue.emit("blocked")
        return true
    if at<0:
        var start=entries.back() if k==KEY_TAB and event.shift_pressed else first(e,entries)
        move(e,start)
    elif k==KEY_TAB:
        move(e,entries[posmod(at+(-1 if event.shift_pressed else 1),entries.size())])
    elif k in ACCEPT:
        if key=="guide_turn" and k==KEY_SPACE:e.viewer.action(e,"guide_walk")
        elif not key.begins_with("slider:"):e.activate(key)
    elif key=="guide_turn" and k in [KEY_LEFT,KEY_RIGHT]:
        e.viewer.gesture(AXES[k]*14.)
    elif key.begins_with("slider:") and k in [KEY_LEFT,KEY_RIGHT]:
        nudge(e,int(AXES[k].x))
    else:nearest(e,entries,AXES[k])
    return true

func decorate(e):
    if not key:return
    for row in e.hits:
        if row[0]!=key:continue
        last_rect=row[1]
        var bounds=last_rect.grow(3.)
        var radius=22 if key.begins_with("sleep:") else 13
        e.slab(bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y,e.K.CLEAR,e.IV,radius,2)
        e.mouse=last_rect.get_center()
        return
    if e.hover==key:e.hover=""
    clear()

