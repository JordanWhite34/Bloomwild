extends Control
# Loaded paws are drawn solid. Gaps show the swing. The same gait phase
# drives the skin and the vertical playback cursor.
const K=preload("res://ui/kit.gd")
const EDGE=Color("071217da")
const LINE=Color("385254")
const TEAL=Color("87cfc0")
const IVORY=Color("f2e5ca")
var study
var scrub:Callable
var position_in_cycle=.0
var first=0
var shown=4
var active=-1
var pointer=false
var selected:Callable
const PAD=96.

func geometry():
    return Vector2(PAD,size.x-PAD-14.)

func _gui_input(event):
    var mouse=event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
    if mouse:
        pointer=event.pressed
        if not pointer:
            accept_event()
            return
    if pointer and (event is InputEventMouseMotion or mouse):
        var dim=geometry()
        if event.position.x<dim.x and mouse and study.total:
            var row=first+clampi(int(event.position.y/row_height()),0,shown-1)
            if row<study.total and selected.is_valid():selected.call(row)
            pointer=false
        elif scrub.is_valid():scrub.call(clampf((event.position.x-dim.x)/dim.y,.0,.9999))
        accept_event()

func row_height():
    return size.y/maxi(1,mini(shown,study.total-first))

func _draw():
    if not study:return
    var chart=geometry()
    if not study.total:
        draw_string(K.FONT,Vector2(14,size.y*.58),"The belly supports this animal.",HORIZONTAL_ALIGNMENT_LEFT,size.x-25,15,K.MUTED)
        return
    var h=row_height()
    for i in range(first,mini(first+shown,study.total)):
        var row=study.rows[i]
        var y=(i-first+.5)*h
        var on=i==active
        var stride=row.touch.size()
        if not stride:continue
        var planted=row.touch[clampi(int(stride*position_in_cycle),0,stride-1)]
        var pen=K.GOLD if row.pair in [1,3] else IVORY if row.pair==2 else TEAL
        if on:
            draw_rect(Rect2(4,y-.48*h,size.x-8,h*.96),Color(pen,.075))
        draw_circle(Vector2(17,y),3.5 if planted else 2.4,pen if planted else Color(pen,.23))
        draw_string(K.BOLD if on else K.FONT,Vector2(29,y+4.8),row.label,HORIZONTAL_ALIGNMENT_LEFT,64,13,pen if on else K.LIGHT)
        draw_line(Vector2(chart.x,y),Vector2(chart.x+chart.y,y),LINE,2.)
        var start=-1
        for j in stride+1:
            if j<stride and row.touch[j]:
                if start<0:start=j
            elif start>=0:
                var a=chart.x+start*chart.y/stride
                var w=chart.y*(j-start)/stride
                draw_rect(Rect2(a,y-3.25,w,6.5),Color(pen,1. if planted else .72))
                start=-1
    for j in 5:
        var tick=chart.x+chart.y*.25*j
        draw_line(Vector2(tick,1.),Vector2(tick,size.y-1.),Color(IVORY,.18),1.)
    var needle=chart.x+position_in_cycle*chart.y
    draw_line(Vector2(needle,.0),Vector2(needle,size.y),EDGE,4.7)
    draw_line(Vector2(needle,.0),Vector2(needle,size.y),IVORY,1.7)
    draw_circle(Vector2(needle,.0),3.2,IVORY)
