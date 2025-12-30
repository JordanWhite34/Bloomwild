extends "res://ui/skeleton_guide.gd"

var study
var show_rig=false
var show_paths=true
var marked=-1
func _draw():
    if not studio or not is_instance_valid(studio.actor) or DisplayServer.get_name()=="headless":return
    if show_rig:super._draw()
    var actor=studio.actor
    var hand=signf(sin(studio.yaw))
    if not study or not show_paths or not studio.camera.is_inside_tree():return
    for i in study.total:
        if marked>=0 and i!=marked:continue
        var row=study.rows[i]
        var n=row.curve.size()
        if n==0:continue
        if marked<0 and ((row.p[0].x*hand<0. and absf(hand)>.1) or i>9):continue
        var tint=GOLD if row.pair==1 else STONE if row.pair==2 else MINT
        var point=studio.mapped(row.curve[0])
        for j in range(1,n+1):
            var p=studio.mapped(row.curve[j%n])
            var contact=row.touch[j-1]
            link(point,p,Color(tint,.84 if contact else .58),2.9 if contact else 1.64)
            if j%6==0:node_at(p,Color(tint,.84),2.19)
            point=p
        var foot=actor.pose[row.bones[-1]]*row.p[-1]
        point=studio.mapped(foot)
        node_at(point,tint,5.27)
