extends "res://ui/ink.gd"
# The same photographed valley and wordmark also introduce the field film.
var elapsed=0.
var message="Opening Starfall"
var completion=.04
var done=false
var shown=.0
var title_only=false

func advance(at:float,text:String=""):
    completion=at
    if text:message=text
    if not Wild.settings.reduce_motion:shown=maxf(shown,completion-.044)
    queue_redraw()

func _process(dt:float):
    elapsed+=dt
    if done:
        modulate.a=maxf(0.,modulate.a-minf(.08,dt)*2.541)
        if modulate.a<.001:queue_free()
    shown=completion if Wild.settings.reduce_motion or done else minf(completion,shown+dt*.55)
    queue_redraw()

func wordmark(c:Vector2):
    emblem(c-Vector2(0.,92.),68.,AU)
    spread("Bloomwild",c.x,c.y-44.,92,IV,TITLE,2.,1,0)
    var text="THE ISLAND OF STARFALL"
    var length=spread(text,c.x,c.y+85.,17,Color("f3dcb6"),NUM,3.6,1,0)
    var edge=c.y+97.
    for side in [-1.,1.]:
        var at=c.x+side*(length*.5+18.)
        draw_line(Vector2(at,edge),Vector2(at+side*48.,edge),Color(AU,.55),1.,true)

func _draw():
    begin(false)
    var c=dims*.5
    if title_only:
        wordmark(c-Vector2(0.,23.))
        return
    var amount=1. if Wild.settings.reduce_motion else 1.+.045*(1.-exp(-elapsed*.227))
    var tex=Wild.plate("journey-4")
    var span=tex.get_size()
    span*=maxf(dims.x/span.x,dims.y/span.y)*amount
    draw_texture_rect(tex,Rect2(c-span*.5,span),false)
    draw_rect(Rect2(Vector2.ZERO,dims),Color("081112",.578))
    var pts=PackedVector2Array([Vector2.ZERO,Vector2(dims.x,0.),dims,Vector2(0.,dims.y)])
    draw_polygon(pts,PackedColorArray([Color("0c1616",.07),Color("0c1616",.07),Color("061116",.74),Color("061116",.74)]))
    wordmark(c-Vector2(0.,23.))
    var y=dims.y-115.
    label(message,c.x,y,17,IV,BODY,1,0)
    var w=263.
    slab(c.x-w*.5,y+42.,w,4.,Color(IV,.21),K.CLEAR,2,0)
    slab(c.x-w*.5,y+42.,w*shown,4.,AU,K.CLEAR,2,0)

