"""Short grasses, meadow flowers, spent stems and woodland litter.

Run blender -b --factory-startup --python Blender/tussocks.py. Supply
-- --atlas to redraw all 32 texture profiles too. The individual meshes
in this file are independent depth layers inside the same living sward.
"""
from pathlib import Path
import sys
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
import bpy
import numpy as np
import build_library as archive
import export_assets,leaf_atlas,sward_atlas
from botany import Field,Vector,Quaternion,Random,up,right,front,zero,flat,dirs,gold
from botany import colour,mix,sat,pi,sin,cos,sqrt,tau

class Turf(Field):
    """A germinating point may bear several basal leaves and a flowering
    culm. Keep the same flex at every fork, especially along the seed head.
    Material coordinate U is across, V follows the blade. Each atlas entry
    sits in its own two-unit interval, while [0,1) addresses the solid blades.
    """
    def point(self,p,c,w,u,v,chart,variation):
        return self.pt(p,c,w,u,(chart+1)*2+v*.999,variation)

    def spray(self,origin,a,length,width,reach,fall,chart,c0,c1,n=4,
              roll=0.,offset=.0,fluted=False,w0=.0,w1=1.,lay=False):
        """A curved tuft or seed spray. Root, midrib and tip are in 3D.
        Culms and panicles may switch chart independently in the shader.
        """
        d=flat(a)
        side=flat(a+pi*.5)
        color,tip=map(colour,(c0,c1))
        seed=self.r.random()
        rows=3 if fluted else 2
        for j in range(n+1):
            t=j/n
            span=width
            if chart<16:
                span*=.714+.34*sin(t*pi*.691)
                forward=reach*(.243*t+.757*t*t)
                h=t*length-fall*t**2.284
            elif chart<24:
                forward=reach*t
                h=length*t-fall*t*t
            else:
                forward=reach*t
                h=length*t+fall*sin(t*pi)
            bend=side*offset*t*t*(2.-t)
            center=origin+d*forward+bend+up*h
            tangent=(d*(reach*(.243+1.514*t) if chart<16 else reach)+
                     up*(length-2.*t*fall if chart<24 else length+fall*pi*cos(pi*t))).normalized()
            axis=Quaternion(tangent,roll*t)@side
            facing=tangent.cross(axis)
            if lay:facing=up
            c=color.lerp(tip,t**.756)
            b=len(self.v)
            for i in range(rows):
                u=i/(rows-1)
                x=2.*u-1.
                q=center+axis*span*x
                if rows==3:
                    q+=facing*(span*(.146*abs(x)-.11))
                self.point(q,c*(.948+.094*u),mix(w0,w1,t),u,t,chart,seed)
            if j:self.strip(b-rows,rows)
        return center

    def tiller(self,o,a,length,width,lean,droop,dark,tip,
               n,folded=False,wind=1.,phase=.0,curl=.0):
        """Individually folded and twisted blade. A broken white tip or a
        hooked old sheath often returns towards the centre of the plant.
        """
        r=self.r.uniform
        seed=r(.0,1.)
        dark,tip=map(colour,(dark,tip))
        d=flat(a)
        side=flat(a+pi*.5)
        turn=r(-1.377,1.561)
        curve=r(.43,.76)
        torq=r(-.135,.148)
        rows=3 if folded else 2
        for j in range(n+1):
            t=j/n
            k=sat((t-curve)/(1.-curve))
            distance=length*(lean*(.142*t+.858*t*t)+curl*k*k)
            y=length*(t-droop*t*t-.083*k*k)
            mid=o+up*y+d*distance+side*(length*torq*t*t)
            derivative=lean*(.142+1.716*t)+2.*curl*k/(1.-curve)
            tangent=(d*derivative+up*(1.-2.*t*droop-.166*k/(1.-curve))+
                     side*(2.*torq*t)).normalized()
            axis=(side-tangent*side.dot(tangent)).normalized()
            axis=Quaternion(tangent,turn*t+phase)@axis
            face=tangent.cross(axis)
            edge=width*(.873+.193*sin(t*pi))*(1.-t**2.173)**.749
            c=dark.lerp(tip,t**.837)
            w=wind*t
            if j==n:
                last=self.point(mid,c,w,.5,t,-1,seed)
                for i in range(rows-1):self.tri.extend((b+i,b+i+1,last))
                continue
            b=len(self.v)
            for i in range(rows):
                u=i/(rows-1)
                x=2.*u-1.
                p=mid+axis*(edge*x)+face*(.538*edge*abs(x))
                self.point(p,c*(.893+.071*x+.172*(1.-abs(x))),w,u,t,-1,seed)
            if j:self.strip(b-rows,rows)

    def pasture(self,spare=False):
        """Three fans from a common node. One bowed face and two shorter,
        canted skirts leave room for a full hillside of fringing grasses.
        """
        for i,(h,w,drift,rise,a,profile) in enumerate([
            (.946,.362,.194,.093,.19,2),(.896,.413,.31,.184,2.16,7),
            (.669,.421,.283,.174,4.837,12)]):
            if i==2 and spare:continue
            p=flat(a)*.021
            self.spray(p,a,h,w,drift,rise,profile,
                       '293520','818447',1 if spare or i else 2,
                       (.181,-.277,.249)[i],.051*(1-i))
        return self.data()

    def hillside(self,kind):
        """Broad interlocked banks sit along the local gradient. The
        shader forms a run of three or five different plants per face.
        """
        wide=kind=='upland'
        for i,(a,height,w,tilt,profile) in enumerate([
            (1.14,.906,.961 if wide else .751,.079,7),
            (2.832,.767,.864 if wide else .684,.143,13)]):
            p=flat(a)*(.017-.043*i)
            self.spray(p,a,height,w,tilt,.023,profile,
                       '2b321e','7b8247',1,.057*(1-2*i),.043*(1-i))
        return self.data()

    def close(self,kind):
        """High detail founders include an old skirt of wiry grass, broad
        wet blades and thinner erect leaves with a folded transverse ridge.
        """
        r=self.r.uniform
        dry=kind=='hay'
        wet=kind=='rush'
        count=12 if wet else 13 if dry else 11
        for j in range(count):
            q=j/count
            a=gold*j+r(-.218,.217)
            p=flat(a)*r(.013,.081)
            height=r(.517,1.081)
            width=r(.0048,.0084) if dry else r(.0063,.0128) if wet else r(.0061,.0118)
            lean=r(.109,.427)+.573*q
            droop=r(.042,.291)+q*.329
            curl=r(-.191,.173)
            dark='372f1c' if dry else '263524'
            if dry or j in (7,11):light=self.r.choice(['ac8d52','a48246','927d46','8d743d'])
            elif wet:light=self.r.choice(['729240','78914d','608149','758949'])
            else:light=self.r.choice(['868b3e','94944e','7c8639','656f36'])
            if j%5==0:
                height*=.89
                droop+=.319
                curl+=.173
                light='8c7041'
            n=5 if j%3 else 7
            self.tiller(p,a,height,width,lean,droop,dark,light,n,
                        j%6==0,.959,r(-.321,.393),curl)
        return self.data()

    def flowering(self,kind):
        """Dry sheaths, arching stems and a pair of crossed flower sprays
        share one quadratic trajectory. Joined forks keep the same bend
        weight and colour variation while the flowering end moves freely.
        """
        r=self.r.uniform
        dry=kind=='oat'
        count=2 if dry else 3
        for j in range(count):
            a=gold*j+r(-.147,.214)
            reach=r(.147,.384) if dry else r(.083,.296)
            turn=flat(a)
            h=r(.907,1.294)
            hinge=r(.716,.789) if dry else r(.757,.812)
            arch=r(.031,.122) if dry else r(.004,.051)
            base=turn*.02
            chart=([18,16] if dry else [17,22,21])[j]
            ca='414023' if dry else '2a341f'
            cb='83723f' if dry else '73733e'
            tip='977849' if dry else '8c7c4f'
            seed=r(0.,1.)
            def point(t):
                return base+turn*(reach*t*t)+up*(h*t-arch*t**5)
            for side in (0,1):
                normal=flat(a+pi*.57+1.47*side)
                for k in range(6):
                    t=hinge*k/5
                    o=point(t)
                    radius=.00331-.00237*t+.00052*(k in (2,4))
                    b=len(self.v)
                    for e in (-1.,1.):
                        q=o+normal*(radius*e)
                        self.point(q,mix(colour(ca),colour(cb),k/5),t,.5+.5*e,1.-radius*50.,-1,seed)
                    if k:self.strip(b-2,2)
            for i in range(2):
                direction=a+i*pi+.633
                length=.293 if dry else .349
                t=.317+.227*i
                self.tiller(point(t),direction,length,.0064,.624,.663,ca,cb,5,False,.531,.317)
                for k in range(len(self.v)-11,len(self.v)):
                    row=self.v[k]
                    self.v[k]=(*row[:9],seed,t+row[10]*.539,*row[11:])
            for side in (0,1):
                half_width=(.079 if dry else .062)*(1.-.284*side)
                for k in range(4):
                    s=k/3.
                    t=hinge+(1.-hinge)*s
                    u=point(t)
                    tangent=(turn*(2.*reach*t)+up*(h-5.*arch*t**4)).normalized()
                    rim=Quaternion(tangent,side*pi*.5+.317*s)@flat(a+pi*.5)
                    b=len(self.v)
                    for e in (-1.,1.):
                        q=u+rim*(half_width*e)
                        self.point(q,mix(colour(cb),colour(tip),s),t,.5+.5*e,s,chart,seed)
                    if k:self.strip(b-2,2)
        return self.data()

    def ground(self,kind):
        """Detached leaves, moss rosettes and three heart-shaped leaflets
        on one low creeping stem. Only the upper ranks move in the wind.
        """
        r=self.r.uniform
        if kind=='moss':
            for j in range(5):
                a=j*gold
                o=flat(a)*r(.007,.059)-up*.004
                h=r(.013,.043)
                self.spray(o,a,h,r(.071,.146),.149,.013,24+j%4,
                           '394324','8a8b42',2,r(-.27,.164),.0,True,.0,.13,True)
            for j in range(5):
                a=gold*j
                self.tiller(flat(a)*r(.017,.091),a,r(.083,.112),.0029,.487,.201,
                            '37411d','867b32',3,False,.173)
        elif kind=='litter':
            for j in range(3):
                a=gold*j
                origin=flat(a)*r(.029,.119)+up*.0012
                self.spray(origin,a,r(-.006,.005),r(.018,.043),
                           r(.071,.146),r(.004,.016),28+j%3,
                           '453721',self.r.choice(['97753d','886033','67522a','644327']),
                           3,r(-.321,.287),.014,True,.0,.026,True)
            for j in range(6):
                a=j*gold
                self.tiller(flat(a)*.071+up*.006,a,r(.033,.097),
                            .0023,2.674,1.068,'524120','8b6d38',3,False,.056)
        else:
            for i in range(2):
                a=gold*i
                p=flat(a)*r(.041,.121)+up*.019
                h=r(.014,.052)
                for j in range(3):
                    yaw=a+j*tau/3
                    self.spray(p+up*h,yaw,.019,.031,.071,.014,31,
                               '35441f','749048',3,.44,.0,True,.0,.142,True)
                self.spray(p-up*.056,a,h+.056,.0019,.0007,.0,
                           -1,'33411d','697733',2,.0,.0,False,.0,.12,True)
        return self.data()

def profile(mesh,rows):
    # All 32 plant cards use the same atlas gutters as leaves. The
    # bindings retain a separate coordinate for untextured stem geometry.
    uv=rows[:,11:13]
    x,y=uv.T
    cut=y>=1.99
    chart=np.floor(y*.5)-1.
    U=(256.*(chart%8)+8.+240.*x)/2048.
    V=1.-(512.*np.floor(chart/8)+8.+496.*(y%1.))/2048.
    data=np.stack([U,V,cut],axis=-1).astype('<f4')
    data[~cut]=0.
    mesh.attributes.new('Lamina','FLOAT_VECTOR','POINT').data.foreach_set('vector',data.ravel())

def write():
    scene,mat=archive.setup('Bloomwild • Wild grasses and mosses')
    archive.sc=scene
    archive.mat=mat
    if not sward_atlas.OUTPUT.is_file() or '--atlas' in sys.argv:sward_atlas.bake()
    leaf_atlas.OUTPUT=sward_atlas.OUTPUT
    leaf_atlas.preview_material(mat)
    for src in ('tussocks.py','sward_atlas.py','botany.py','leaf_atlas.py'):
        bpy.data.texts.load(str(here/src))
    folder=here.parent/'Godot/art/botany'
    folder.mkdir(parents=True,exist_ok=True)
    groups=[archive.collection(name) for name in
            ('01 • Meadow','02 • Tussocks','03 • Culms','04 • Litter and moss')]
    rows=('meadow','lite','bent','rush','hay','oat','spike','moss','litter','sorrel','fringe','upland')
    for j,kind in enumerate(rows):
        g=Turf('tussock '+kind)
        group=0 if j<2 else 1 if j<5 else 2 if j<7 else 3
        if j>=10:
            group=0
            v,ix=g.hillside(kind)
        elif not group:v,ix=g.pasture(kind=='lite')
        elif group==1:v,ix=g.close(kind)
        elif group==2:v,ix=g.flowering(kind)
        else:v,ix=g.ground(kind)
        key='tussock_'+kind
        row,col=divmod(j,5) if j<10 else (2,1+(j-10)*2)
        loc=((col-2)*1.141,(1.-row)*1.36,0)
        obj=archive.mesh_object(key,loc,v,ix,groups[group],section='botany')
        profile(obj.data,v)
        obj['species']=kind
        obj['export_exact']=True
        export_assets.export_component(obj,folder)
        print(key,len(v),'vertices',len(ix)//3,'triangles',flush=True)
    archive.finish('Meadows.blend',(0,0,.34),(2.21,-6.83,2.89),(0,0,.33),4.17)

if __name__=='__main__':write()
