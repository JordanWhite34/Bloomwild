extends RefCounted

# While circling there is no ground target in reach. Put distance, height
# and the one active flight control on a single, low-contrast strip.
static func paint(h,field):
    var w=h.w
    var high=h.dims.y-87.
    var center=h.dims.x*.5
    var climbing=w.b.vy>.42 and w.b.glide
    var soaring=w.b.glide
    var travelled=maxf(.0,w.p.distance-w.b.glide_start) if soaring else .0
    var target=25 if w.p.stage==5 else 80
    var gauge=w.p.stage>=5 and soaring and travelled<target and w.guide.get("kind")=="glide"
    var distance=str(floori(travelled))+" m" if not gauge else "%d / %d m"%[floori(travelled),target]
    var calm=Color("edf3ea")
    var blue=Color("b3e6f0")
    var label="Climbing" if climbing else distance if soaring else "Hold to glide"
    var canopy=w.wind.canopy
    if canopy.active:
        var q=canopy.current
        label=q.name
        if not canopy.emerged:label+="   ·   %d m to go"%ceili(maxf(.0,q.top-w.b.y))
    var ongoing=climbing and soaring
    var mark="wind" if ongoing else "feather"
    var key="A" if h.pad else "Space"
    var height="%d m"%ceili(w.b.jump)
    var span=51.+h.width(label,16,h.NUM)+h.width(height,16,h.NUM)+31.
    var cap=.0 if soaring else maxf(25.,h.width(key,14,h.NUM)+18.)+10.
    var left=center-(span+cap)*.5
    h.slab(left-12.,high-6.,span+cap+24.,40.,Color("101b1cda"),Color("ffffff24"),20,1)
    var offset=left+8.
    if not soaring:
        h.keycap(key,offset-4.,high+2.,14,24,calm)
        offset+=cap
    else:
        h.glyph(mark,offset+6.,high+14.,20.,blue,true)
        offset+=23.
    h.label(label,offset,high+3.,16,calm,h.NUM,0,2)
    offset=left+span+cap-h.width(height,16,h.NUM)
    field.line(h,Vector2(offset-29.,high+6.),Vector2(offset-29.,high+22.),Color(calm,.29))
    var a=Vector2(offset-13.,high+14.)
    field.line(h,a-Vector2(0,7),a+Vector2(0,7),blue,1.4)
    for i in [-1.,1.]:
        field.line(h,a+Vector2(0,i*7.),a+Vector2(-3.5,i*3.48),blue,1.4)
        field.line(h,a+Vector2(0,i*7.),a+Vector2(3.5,i*3.48),blue,1.4)
    h.label(height,offset,high+3.,16,calm,h.NUM,0,2)
    if soaring and (w.wind.source(w.player.pos) or canopy.active or w.sky.reachable(w)) and Wild.settings.hints:
        var help=("LS" if h.pad else "WASD")+"   Steer away to glide" if climbing else "Release "+key+" to descend"
        if canopy.active:help="Steer to leave the current"
        if w.sky.reachable(w) and w.clock>=w.contact_call.ready:
            help=("Up" if h.pad else "Y")+"   Call to the flock"
            if h.pad and w.sprinting:help="Release LT, then press Up to call"
        field.shadow(h,Vector2(center,high-26.),315.,71.,true,.68)
        h.label(help,center,high-37.,16,calm,h.NUM,1,3)

