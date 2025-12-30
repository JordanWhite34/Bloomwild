"""Layer scale-invariant clumps of pinnate twigs into eight leaf charts.
The small lamina shapes come from leaf_atlas. Wind weights and curvature
are still carried by the supporting 3D branch mesh.
"""
from pathlib import Path
from math import pi,sin,cos
import numpy as np
from leaf_atlas import needles,draw_shoot,draw_leaf,smooth,write_png

DEST=Path(__file__).resolve().parents[1]/'Godot/assets/materials/crowns.png'
W,H=512,1024
V,U=np.indices((H,W),dtype='f')
X=(U+.5-8)/(W-16)
Y=(V+.5-8)/(H-16)


def prepare(number,blades):
    if number<2:return needles(32+number)
    f=np.random.default_rng(91771+541*number)
    kind=number//2
    def sway(t):return np.sin(pi*t)*np.sin(7.347*t+number+.118)*.043
    shaft=4.381-3.474*Y
    dx=(X-.5-sway(Y))*(W-16)
    color=f.standard_normal(X.shape).astype('f')*.0147
    sheet=np.stack([.517+color,.396+color,.491+color,
         smooth(-.891,.619,shaft-np.abs(dx))*smooth(-.003,.0,Y)*smooth(.955,.936,Y)],-1)
    rng=f.uniform

    def shoot(x1,y1,x2,y2,width,chart,gain):
        x1=x1*(W-16)+8
        y1=y1*(H-16)+8
        x2=x2*(W-16)+8
        y2=y2*(H-16)+8
        reach_x=x2-x1
        reach_y=y2-y1
        length=(reach_x*reach_x+reach_y*reach_y)**.5
        start_x=int(max(0,min(x1,x2)-width-3))
        start_y=int(max(0,min(y1,y2)-width-3))
        end_x=int(min(W,max(x1,x2)+width+4))
        end_y=int(min(H,max(y1,y2)+width+4))
        patch=np.s_[start_y:end_y,start_x:end_x]
        dx=U[patch]+.5-x1
        dy=V[patch]+.5-y1
        bend=rng(-.286,.354)
        u=(dx*reach_y-dy*reach_x)/(length*width)
        v=(dx*reach_x+dy*reach_y)/(length*length)
        u+=np.sin(v*pi)*bend
        ix=(8.+(u*.5+.5)*240.).clip(.0,255.).astype('i')
        iy=(8.+v*496.).clip(.0,511.).astype('i')
        src=blades[chart][iy,ix]
        src[:,:,1]*=gain*(.836+.209*v.clip(.0,1.))
        src[:,:,2]+=(.943-gain)*.091
        old=sheet[patch]
        alpha=src[:,:,3:4]
        old[:,:,:3]+=alpha*(src[:,:,:3]-old[:,:,:3])
        old[:,:,3]=np.maximum(old[:,:,3],src[:,:,3])

    count=(11,9,9,8)[kind]-(number%2)
    profile=(28,18,22,16)[kind]
    # Unequal internodes, negative spaces and paired shoots leave
    # windows under the main bough even in mipmapped silhouettes.
    for i in range(count):
        for side in (-1,1):
            t=(i+(.497 if side>0 else .193)+rng(-.121,.108))/count
            t0=.057+.767*t
            x=.5+sway(t0)
            factor=.742+.286*sin(pi*t)-.488*t
            reach=rng(.257,.559)*factor
            shoulder=.107+.046*sin(t*pi)
            tip=float(np.clip(x+side*reach,shoulder,1.-shoulder))
            rise=(.131 if kind==0 else .17)*rng(.51,1.47)+t*.017
            if kind==1:rise+=.044-.051*t
            if kind==2:rise-=.088*(1.-t)
            if i%4==2:rise*=.71
            end=min(.936,t0+rise)
            length=((tip-x)**2*(W-16)**2+(end-t0)**2*(H-16)**2)**.5
            width=length*rng(.171,.283)*(.969,.969,.789,1.037,1.121,1.157,1.,.926)[number]
            for angle in (-1,1):
                if (i+int(side>0))%3==2 and angle==(1 if number%2 else -1):continue
                if kind==2 and i%4==0:continue
                base=rng(.237,.536)
                ax=x*(1-base)+tip*base
                ay=t0*(1-base)+end*base
                bx=tip-rng(-.041,.098)*side
                by=min(.933,ay+(end-ay)*.716+angle*rng(.017,.092))
                shoot(ax,ay,bx,by,width*.793,profile+i%2,rng(.719,1.218))
            # Shoots growing forwards cover part of an otherwise bare
            # central rachis. The length falls away at the branch tip.
            if (i+number+int(side>0))%2==1:
                inner=x+side*reach*rng(.113,.373)
                shoot(x,t0,inner,min(.961,t0+rise+.041),width*.731,profile+i%2,rng(.683,1.168))
            shoot(x,t0,tip,end,width,profile+(i+int(side>0))%2,rng(.798,1.241))
    for j in range(3):
        y=.811+j*.018
        shoot(.5+sway(y),y,.5+(j-1)*.103,.934+.052*int(j==1),26.,profile+j%2,rng(.879,1.158))
    # Shade overlapping shoots at the base and backlight their exposed
    # tips. Preserve the curved twigs as the image loses resolution.
    tone=.882+.166*Y+.144*np.cos((X-.51)*7.13)*np.sin(17.571*Y+number)
    tone+=.117*np.sin(31.*X+19.48*Y+number)
    sheet[:,:,1]*=tone
    sheet[:,:,2]+=.046*np.sin(13.37*Y+8.23*X+number)
    sheet[:,:,3]*=smooth(.0,.038,X)*smooth(1.,.963,X)*smooth(.0,.008,Y)*smooth(1.,.985,Y)
    return sheet.clip(.0,1.)


def bake():
    leaves=[draw_leaf(i) for i in range(16)]
    clusters=leaves+[draw_shoot(i,leaves) for i in range(16,32)]
    out=np.empty((H*2,W*4,4),np.uint8)
    for i in range(8):
        y,x=divmod(i,4)
        src=prepare(i,clusters)
        print("Crown",i+32,"coverage",round(float(src[:,:,3].mean()),3))
        pixels=(src*255.+.5).astype('B')
        pixels[:,:,:3]&=np.array([248,248,248],dtype='B')
        out[y*H:(y+1)*H,x*W:(x+1)*W]=pixels
    write_png(DEST,out)


if __name__=='__main__':bake()

def preview_charts(mesh,rows):
    bind_charts(mesh,rows[:,11:13])


def bind_charts(mesh,offsets):
    """Accept the two packed lamina coordinates from a cage or runtime mesh."""
    x,y=offsets.T
    folded=(x>1.5)&(((y>=1.91)&(y<3.1))|((y>=6.)&(y<7.1)))
    chart=np.floor((x-1.5)*.5)
    crown=chart>=32.
    u=(x-2.-2.*chart).clip(-.011,1.011)
    v=y%1.
    small_u=((chart%8)*256+8+240*u)/2048.
    small_v=1.-(np.floor(chart/8)*512+8+496*v)/2048.
    big_u=((chart%4)*512+8+496*u)/2048.
    big_v=1.-(np.floor((chart-32.)/4)*1024+8+1008*v)/2048.
    mask=np.where(crown,2.,1.)
    data=np.stack([np.where(crown,big_u,small_u),np.where(crown,big_v,small_v),mask],axis=-1).astype('<f4')
    data[~folded]=0.
    mesh.attributes.new('Lamina','FLOAT_VECTOR','POINT').data.foreach_set('vector',data.ravel())


def preview_material(mat):
    import bpy
    image=bpy.data.images.load(str(DEST))
    image.alpha_mode='CHANNEL_PACKED'
    image.colorspace_settings.name='Non-Color'
    image.pack()
    image.filepath='//../Godot/assets/materials/crowns.png'
    for source in image.packed_files:source.filepath=image.filepath
    nodes=mat.node_tree.nodes
    links=mat.node_tree.links
    original=next(n for n in nodes if n.type=='TEX_IMAGE')
    coords=next(n for n in nodes if n.bl_idname=='ShaderNodeSeparateXYZ')
    tex=nodes.new('ShaderNodeTexImage')
    tex.image=image
    tex.location=(-1276,1061)
    links.new(original.inputs['Vector'].links[0].from_socket,tex.inputs['Vector'])
    compare=nodes.new('ShaderNodeMath')
    compare.location=(-1191,14)
    compare.operation='GREATER_THAN'
    compare.inputs[1].default_value=1.5
    links.new(coords.outputs['Z'],compare.inputs[0])
    for i,channel in enumerate(('Color','Alpha')):
        old=original.outputs[channel]
        targets=[item.to_socket for item in old.links]
        mix_node=nodes.new('ShaderNodeMixRGB')
        mix_node.location=(-883+i*214,998)
        links.new(compare.outputs[0],mix_node.inputs[0])
        links.new(old,mix_node.inputs[1])
        links.new(tex.outputs[channel],mix_node.inputs[2])
        for socket in targets:links.new(mix_node.outputs[0],socket)

