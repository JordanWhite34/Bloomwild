extends Control
const Stock=preload("res://simulation/stock.gd")
const Rig=preload("res://actors/physique.gd")
func _ready():
    var g=Stock.Colossus.genome()
    var rig=Rig.new(g)
    for k in ["snout","muzzleWidth","jaw","dome","earType","jawOpen","eyeCant","fangLength","mouthDepth","lipSize","gaze","legAngle","frontLength","backLength","pawSize","hock","nasalArc","eyes","mass","brow","skullWidth","quills","profile","ceres","earType","whiskers","pupil","forearm","limb","thigh"]:print(k," ",g[k])
    print(g.form," ",rig.head," ",rig.jaw)
    for i in [1,3,5]:
        var a=rig.legs[i]
        print(a.hip," ",a.knee," ",a.heel," ",a.foot," ",a.paw," ",a.thickness," ",a.joints)
    print("heavy ",Wild.book.parts.six," ",Wild.book.parts.plates)
    get_tree().quit()

