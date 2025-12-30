extends RefCounted
# Shared visual hierarchy, keyboard focus and button states.
const GOLD=Color("f5c779")
const IVORY=Color("fbf8ee")
const LIGHT=Color("f4f6f3")
const MUTED=Color("b5c1bf")
const FAINT=Color("94a49f")
const GREEN=Color("99dfbf")
const RED=Color("ff987e")
const INK=Color("0d1517")
const WALL=Color("152023")
const SEAM=Color("303e41")
const CLEAR=Color("00000000")
const FONT=preload("res://assets/fonts/manrope520.ttf")
const BOLD=preload("res://assets/fonts/manrope720.ttf")
const TITLE=preload("res://assets/fonts/cinzel620.ttf")
const SMALL=preload("res://assets/fonts/barlow600.ttf")

static func box(bg:Color,edge:Color=CLEAR,radius:int=5,border_width:int=1,pad:float=0)->StyleBoxFlat:
    var s=StyleBoxFlat.new()
    s.bg_color=bg
    s.border_color=edge
    s.set_border_width_all(border_width if edge.a>0 else 0)
    s.set_corner_radius_all(radius)
    s.corner_detail=9
    s.set_content_margin_all(pad)
    s.anti_aliasing=true
    return s

static func shadow(style:StyleBoxFlat,size:int=21,opacity:float=.33)->StyleBoxFlat:
    style.shadow_color=Color(.015,.023,.036,opacity)
    style.shadow_size=size
    style.shadow_offset=Vector2(0,size*.23)
    return style

static func rect(c:Control,x:float,y:float,w:float,h:float):
    c.position=Vector2(x,y)
    c.size=Vector2(maxf(0,w),maxf(0,h))
    return c

static func fill(c:Control):
    c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    return c

static func clear(c:Node):
    for n in c.get_children():
        c.remove_child(n)
        n.queue_free()

static func group(parent:Node,x=0,y=0,w=0,h=0,ignore=true)->Control:
    var c=Control.new()
    if ignore:c.mouse_filter=Control.MOUSE_FILTER_IGNORE
    parent.add_child(c)
    rect(c,x,y,w,h)
    return c

static func panel(parent:Node,x,y,w,h,bg=WALL,edge=CLEAR,r=5,glow=false,ignore=true)->Panel:
    var p=Panel.new()
    var style=box(bg,edge,(r+5 if r>=4 and r<=10 and w>70 and h>26 else r))
    if glow:shadow(style)
    p.add_theme_stylebox_override("panel",style)
    if ignore:p.mouse_filter=Control.MOUSE_FILTER_IGNORE
    parent.add_child(p)
    rect(p,x,y,w,h)
    return p

static func line(parent:Node,x,y,w,h=1,col=SEAM):
    var c=ColorRect.new()
    c.color=col
    c.mouse_filter=Control.MOUSE_FILTER_IGNORE
    parent.add_child(c)
    return rect(c,x,y,w,h)

static func text(parent:Node,s:String,x,y,w,h,sz:int=16,color:Color=LIGHT,font:Font=FONT,align=0,wrap=false)->Label:
    var node=Label.new()
    node.mouse_filter=Control.MOUSE_FILTER_IGNORE
    node.add_theme_font_override("font",font)
    node.add_theme_font_size_override("font_size",sz)
    node.add_theme_color_override("font_color",color)
    node.add_theme_constant_override("line_spacing",3)
    node.text=s
    node.horizontal_alignment=align
    node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    node.clip_text=true
    if wrap:node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    parent.add_child(node)
    rect(node,x,y,w,h)
    return node

static func halo(n:Label)->Label:
    n.add_theme_color_override("font_shadow_color",Color("02050ad3"))
    n.add_theme_constant_override("shadow_offset_y",2)
    n.add_theme_constant_override("shadow_offset_x",1)
    n.add_theme_constant_override("shadow_outline_size",3)
    return n

static func spaced(n:Label,points:float=1.5):
    var font=FontVariation.new()
    font.base_font=n.get_theme_font("font")
    font.spacing_glyph=roundi(points)
    n.add_theme_font_override("font",font)
    return n

static func image(parent:Node,tex:Texture2D,x,y,w,h,tint=Color.WHITE)->TextureRect:
    var c=TextureRect.new()
    c.texture=tex
    c.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    c.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    c.mouse_filter=Control.MOUSE_FILTER_IGNORE
    c.self_modulate=tint
    parent.add_child(c)
    rect(c,x,y,w,h)
    return c

static func icon(parent:Node,id:String,x,y,width:float,color:Color=IVORY):
    return image(parent,Wild.icon(id),x,y,width,width,color)

static func themed(b:Button,style:String="plain",chosen:bool=false):
    # The label and icon tell a control from a surface. Keep the border
    # for a selection or keyboard focus, rather than outlining every row.
    var color=LIGHT
    var base=Color("233034")
    var line_color=CLEAR
    var r=11
    var hover=Color("314044")
    var width=1
    match style:
        "quiet":
            base=CLEAR
            color=MUTED
            hover=Color("d2e7eb17")
        "tab":
            base=CLEAR
            color=MUTED
            r=13
            hover=Color("e6fff610")
        "segment":
            base=CLEAR
            color=MUTED
            r=9
            hover=Color("273235")
        "primary":
            base=GOLD
            color=INK
            r=32
            hover=Color("ffdb99")
        "green":
            base=GREEN
            color=INK
            r=32
            hover=Color("b7e8cc")
        "danger":
            base=Color("8d402e")
            hover=Color("aa5340")
            r=28
        "tile":
            base=Color("202c30")
            r=14
        "circle":
            r=70
            base=Color("f1fff316")
        "dark":
            base=Color("0a1417cd")
            hover=Color("1c2c2de5")
            r=24
        "row":
            base=CLEAR
            hover=Color("e6fff613")
            r=12
        "island":
            r=36
            base=Color("ffffff15")
            hover=Color("ffffff29")
    if chosen:
        base=Color("493f2e")
        line_color=GOLD if style=="tile" else CLEAR
        color=GOLD
        width=2
        hover=Color("514531")
        if style=="segment":
            base=Color("384649")
            color=IVORY
            hover=Color("435255")
        if style=="tab":
            base=Color("fad18119")
            hover=Color("fad18127")
    var bright=style in ["primary","green"]
    var dynamic=style in ["tab","quiet","segment","row"]
    var normal_box=box(base,line_color,r,width)
    if chosen and style=="segment":shadow(normal_box,4,.14)
    b.add_theme_stylebox_override("normal",normal_box)
    b.add_theme_stylebox_override("hover",box(hover,line_color,r,width))
    b.add_theme_stylebox_override("pressed",box(hover.lightened(.052),line_color,r,width))
    b.add_theme_stylebox_override("focus",box(CLEAR,Color("ffdc9385"),r,2))
    b.add_theme_stylebox_override("disabled",box(CLEAR if dynamic else Color("1f282aae"),CLEAR,r))
    for prop in ["font","icon"]:
        b.add_theme_color_override(prop+"_normal_color" if prop=="icon" else "font_color",color)
        for k in ["hover","pressed","focus","hover_pressed"]:
            b.add_theme_color_override(prop+"_"+k+"_color",INK if bright else IVORY)
        b.add_theme_color_override(prop+"_disabled_color",Color("708080"))
    b.set_meta("style",style)
    b.set_meta("active",chosen)
    center_pair(b)

static func center_pair(b:Button):
    if not b.icon or not b.text:return
    var face=b.get_theme_font("font")
    var sz=b.get_theme_font_size("font_size")
    var measured=face.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
    var icon_w=b.get_theme_constant("icon_max_width")
    var gap=b.get_theme_constant("h_separation")
    var margin=maxf(0.,floorf((b.size.x-icon_w-gap-measured)*.5))
    for k in ["normal","hover","pressed","focus","disabled"]:
        var shape=b.get_theme_stylebox(k)
        shape.content_margin_left=margin
        shape.content_margin_right=margin

static func button(parent:Node,s:String,x,y,w,h,call:Callable,style:String="plain",id="",chosen=false,sz=15,font=BOLD,ico=19,tip="")->Button:
    var b=Button.new()
    b.text=s
    b.tooltip_text=tip
    b.add_theme_font_override("font",font)
    b.add_theme_font_size_override("font_size",sz)
    b.add_theme_constant_override("h_separation",8)
    b.add_theme_constant_override("icon_max_width",ico)
    b.expand_icon=true
    b.clip_text=true
    b.focus_mode=Control.FOCUS_CLICK
    if not id.is_empty():
        b.icon=Wild.icon(id)
        b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
        if not s.is_empty():
            b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
    b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    parent.add_child(b)
    rect(b,x,y,w,h)
    themed(b,style,chosen)
    if call.is_valid():b.pressed.connect(call)
    return b

static func tag(c:Control,label:String)->Control:
    c.set_meta("action_id",label)
    c.name=label.validate_node_name()
    return c

static func scrollbar(parent:Control,x,y,w,h)->ScrollContainer:
    var s=ScrollContainer.new()
    s.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    s.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
    parent.add_child(s)
    rect(s,x,y,w,h)
    var b=s.get_v_scroll_bar()
    b.add_theme_stylebox_override("scroll",box(Color("0a1516ac"),CLEAR,3,0,3))
    b.add_theme_stylebox_override("grabber",box(Color("798883"),CLEAR,4,0,3))
    b.add_theme_stylebox_override("grabber_highlight",box(GOLD,CLEAR,4,0,3))
    b.add_theme_stylebox_override("grabber_pressed",box(IVORY,CLEAR,4,0,3))
    return s

static func slider(parent:Node,x,y,w,h,value:float,minimum:float,maximum:float,step:float=.001)->HSlider:
    var b=HSlider.new()
    b.min_value=minimum
    b.max_value=maximum
    b.step=step
    b.value=value
    b.focus_mode=Control.FOCUS_CLICK
    b.scrollable=false
    b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    var track=box(Color("415052"),CLEAR,3,0,2)
    b.add_theme_stylebox_override("slider",track)
    b.add_theme_stylebox_override("grabber_area",box(GOLD,CLEAR,3,0,2))
    b.add_theme_stylebox_override("grabber_area_highlight",box(IVORY,CLEAR,3,0,2))
    b.add_theme_icon_override("grabber",preload("res://assets/knob.svg"))
    b.add_theme_icon_override("grabber_highlight",preload("res://assets/knob_hot.svg"))
    parent.add_child(b)
    rect(b,x,y,w,h)
    return b

static func field(parent:Control,initial:String,x,y,w,h,size=24)->LineEdit:
    var e=LineEdit.new()
    e.text=initial
    e.max_length=18
    e.placeholder_text="Name your species"
    e.add_theme_font_override("font",BOLD)
    e.add_theme_font_size_override("font_size",size)
    e.add_theme_color_override("font_color",IVORY)
    e.add_theme_color_override("caret_color",GOLD)
    e.add_theme_stylebox_override("normal",box(CLEAR,CLEAR,4,0,4))
    e.add_theme_stylebox_override("focus",box(Color("0e1819b6"),GOLD,10,1,4))
    e.caret_blink=true
    e.select_all_on_focus=true
    e.text_submitted.connect(func(_s):e.release_focus())
    parent.add_child(e)
    rect(e,x,y,w,h)
    return e

static func heading(parent:Node,s:String,x,y,w)->Label:
    return text(parent,s,x,y,w,26,17,IVORY,BOLD)

