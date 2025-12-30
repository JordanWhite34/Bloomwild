"""Grass, litter and flowering culms for Bloomwild.

The atlas stores blade relief, local reflectance, dryness and coverage. Each
of its 32 profiles is sampled on a curved surface anchored in world space. Geometry supplies the sweep, twist and weight of a living tiller.
Run from Blender or with Python and NumPy to rebuild the material.
"""
from pathlib import Path
import numpy as np
from random import Random
from math import pi,tau,sin,cos,sqrt
from leaf_atlas import write_png,noise,smooth,draw_leaf,W,H,X,Y,XU,YV,STEP_X,STEP_Y

OUTPUT=Path(__file__).resolve().parents[1]/'Godot/assets/materials/tussocks.png'

class Sheet:
    def __init__(self,index):
        self.name=index
        self.rand=Random(271767+index*781)
        self.r=self.rand.uniform
        self.image=np.zeros((H,W,4),np.float32)
        # Continue the material slightly under its cut edge in the mips.
        self.image[:,:,:3]=(.48,.42,.36)
        rng=np.random.default_rng(492301+index*1987)
        self.cloud=noise(rng,XU,YV,9,21)
        self.tint=noise(rng,XU,YV,34,92)
        self.crumb=noise(rng,XU,YV,240,456)

    def ribbon(self,path,radius,light,stain,seed=False):
        """Radius is in pixels. A central rib divides the two rolled faces,
        with a narrow pale seam down the sunward fold.
        """
        shade=self.r(-.09,.09)
        for i in range(1,len(path)):
            x0,y0=path[i-1]
            x1,y1=path[i]
            w0,w1=radius[i-1],radius[i]
            w=max(w0,w1)+1.3
            x0=x0*STEP_X+8
            y0=y0*STEP_Y+8
            x1=x1*STEP_X+8
            y1=y1*STEP_Y+8
            xlo=max(1,int(min(x0,x1)-w))
            ylo=max(1,int(min(y0,y1)-w))
            xhi=min(W-1,int(max(x0,x1)+w+1.))
            yhi=min(H-1,int(max(y0,y1)+w+1.))
            if xlo>=xhi or ylo>=yhi:continue
            rect=np.s_[ylo:yhi,xlo:xhi]
            y,x=np.indices((yhi-ylo,xhi-xlo),dtype=np.float32)
            x+=xlo+.5-x0
            y+=ylo+.5-y0
            vx=x1-x0
            vy=y1-y0
            length=max(.0001,vx*vx+vy*vy)
            t=((x*vx+y*vy)/length).clip(.0,1.)
            q=((i-1)+t)/(len(path)-1)
            radius_at=w0+(w1-w0)*t
            along=(x*vy-y*vx)/sqrt(length)
            dist=np.hypot(x-vx*t,y-vy*t)
            shape=along/np.maximum(.451,radius_at)
            off=dist/np.maximum(.451,radius_at)
            mark=self.cloud[rect]*.04+self.tint[rect]*.049+self.crumb[rect]*.022
            alpha=(.5+.88*(radius_at-dist+.31*mark)).clip(.0,1.)
            rib=smooth(.315,.067,off)
            edge=smooth(.667,.961,off)
            wave=np.sin(16.3*shape+mark*1.611)
            relief=.431+.212*rib+.116*(1.-off)+.088*shape+.099*wave+.261*mark
            dense=1. if seed else .712+.241*q
            reflected=light*dense+.126*rib+.048*wave+.077*edge+mark+.092*shape
            if seed:
                reflected+=.133*np.cos(shape*6.2+q*4.6)-.181*(q-.47)**2
                relief+=.146*np.sin(q*pi)
            dry=stain+.07*edge+.053*wave+shade+.097*self.cloud[rect]
            # Avoid a dark band where two pieces of the same awn overlap.
            under=self.image[rect]
            under[:,:,0]+=alpha*(relief-under[:,:,0])
            under[:,:,1]+=alpha*(reflected-under[:,:,1])
            under[:,:,2]+=alpha*(dry-under[:,:,2])
            under[:,:,3]=np.maximum(under[:,:,3],alpha)

    def grass(self,index):
        """Meadow fescue, brittle oat, marsh whip and bent hill grass."""
        r=self.r
        dry=8<=index<12
        bog=index>=12
        broad=index%4==3
        count=10 if broad else 15 if bog else 17 if dry else 19
        for j in range(count):
            spread=(j+.37)/count
            tall=j%5<2
            x0=r(.239,.761) if broad else r(.257,.733)
            x1=r(.089,.937)
            if j%3==1:x1=r(.21,.814)
            base=r(-.083,.027)
            tip=r(.587,.962) if tall else r(.312,.794)
            bend=r(-.148,.117)
            lean=(x1-x0)*r(.671,1.287)
            curl=r(-.263,.246) if dry else r(-.129,.153)
            kink=r(.277,.773)
            wide=r(2.57,4.13) if broad else r(.97,2.31) if dry else r(1.73,3.163) if bog else r(1.36,2.59)
            phase=r(0,tau)
            freq=r(3.,8.3)
            path=[]
            radius=[]
            for i in range(14):
                t=i/13
                q=max(.0,t-kink)/(1.-kink)
                u=x0+(x1-x0)*(.32*t+.68*t*t)+bend*sin(pi*t)+curl*q*q
                u+=.011*sin(freq*t+phase)*sin(pi*t)
                v=base+(tip-base)*(1.116*t-.116*t*t)+abs(curl)*sin(pi*t)
                v-=.246*abs(lean)*q**3
                path.append((u,v))
                w=.797+.163*cos(freq*t+phase)+.068*sin(t*17.13+phase)
                radius.append(wide*(.76+.267*sin(t*pi))*(1.-t**3.9)**.711*w+.043)
            light=r(.329,.619)
            stain=r(.604,.861) if dry else r(.044,.276) if bog else r(.096,.584)
            if j%7==2:stain=r(.733,.926)
            self.ribbon(path,radius,light,stain)
        # Threadlike old sheaths soften the boundary with the basal leaves.
        for j in range(8):
            side=-1. if j%2 else 1.
            tip=r(.17,.58)
            start=r(.37,.66)
            width=r(.137,.279)
            path=[(start+side*width*t*t,tip*(1.471*t-.846*t*t)) for t in (0.,.24,.47,.66,.849,1.)]
            self.ribbon(path,[1.3,1.18,1.,.781,.473,.16],r(.321,.533),r(.627,.941))

    def panicle(self,index):
        """Flowering branches join the rachis at alternating nodes.
        Each spikelet has two glumes and, where ripe, an attenuated awn.
        """
        r=self.r
        dense=index in (17,21,22)
        droop=index in (18,19,23)
        straw=index in (16,18,21,23)
        total=21 if dense else 11 if droop else 15
        phase=r(0.,tau)
        def stalk(t):
            return (.5+.041*sin(t*4.+phase)*t+.017*t*t,.913*t)
        path=[stalk(j/12) for j in range(13)]
        self.ribbon(path,[2.93-.141*j for j in range(13)],.448,.508)
        for j in range(total):
            t=(j+.37)/total
            point=.117+.814*t
            origin=stalk(point)
            side=-1. if j%2 else 1.
            taper=.726+.284*sin(pi*t)-.538*t*t
            span=r(.134,.211) if dense else r(.195,.433) if droop else r(.099,.358)
            span*=taper
            reach=r(.062,.147)*taper*(1.136 if droop else 1.)
            if dense:span*=.53
            x,y=origin
            end=(x+side*span,y+reach)
            mid=(x+side*span*r(.346,.671),y+reach*.574)
            if droop:end=(end[0],end[1]-r(.027,.096))
            if not dense:self.ribbon([origin,mid,end],[1.581,1.136,.58],.448,.617)
            count=1 if dense else 2 if droop else 3
            for k in range(count):
                if dense:seed_base=origin
                elif not k:seed_base=end
                else:seed_base=mid
                x,y=seed_base
                roll=side if k!=2 else -side
                displacement=roll*r(.013,.127)*(.571 if dense else .776)
                length=r(.067,.117)*(.716+.29*taper)
                if droop:length*=-1.
                width=r(2.61,4.72) if straw else r(2.07,4.41)
                grain=r(.593,.876) if straw else r(.347,.631)
                path=[]
                radius=[]
                for h in range(7):
                    v=h/6
                    path.append((x+displacement*v+side*.013*sin(pi*v),y+length*v))
                    radius.append((.043+sin(pi*v)**.713)*width*(1.21-.466*v))
                self.ribbon(path,radius,r(.317,.584),grain,True)
                end=path[-1]
                tip=(end[0]+side*r(.018,.083),end[1]+length*r(.376,1.186))
                self.ribbon([path[-2],end,tip],[.943,.728,.083],r(.452,.627),grain)
        self.ribbon([stalk(.91),stalk(.99),(.51,.983)],[2.31,3.53,.21],.593,.71,True)

    def cushion(self,index):
        """Starry feather moss, forked haircap and ground clubmoss."""
        r=self.r
        many=index%2==1
        for j in range(19 if many else 14):
            a=j*2.399963
            x=r(.112,.887)
            y=r(.129,.826)
            scale=r(.084,.211)
            rise=r(.027,.121)
            stem=(x+scale*.318*cos(a),y+rise)
            self.ribbon([(x,y),stem],[2.71,1.093],.287,.318)
            for k in range(10 if many else 14):
                angle=k*2.399963+a
                u=scale*cos(angle)
                v=scale*sin(angle)
                tip=(stem[0]+u,stem[1]+v)
                mid=(stem[0]+u*.618+v*.121,stem[1]+v*.618-u*.117)
                w=r(1.223,3.329) if many else r(1.91,4.813)
                self.ribbon([stem,mid,tip],[.843,w,.119],r(.376,.637),r(.026,.429))
        if index>=26:
            for k in range(5):
                x=r(.163,.872)
                y=r(.099,.33)
                end=(x+r(-.146,.181),y+r(.413,.611))
                self.ribbon([(x,y),(x+.046,y+.173),end],[.912,.791,.462],.416,.768)
                tip=(end[0]+.034,end[1]+.063)
                self.ribbon([end,((end[0]+tip[0])*.5,end[1]+.047),tip],[.513,5.127,.361],.547,.867,True)

    def finish(self):
        image=self.image
        image[:,:,3]*=smooth(-.002,.03,XU)*smooth(1.,.969,XU)*smooth(1.,.968,YV)
        # Extend pigment into empty pixels before reducing this texture.
        for _ in range(4):
            alpha=image[:,:,3:4]
            fringe=sum(np.roll(image,shift,axis=(0,1))[:,:,:3] for shift in ((1,0),(-1,0),(0,1),(0,-1)))
            image[:,:,:3]+=(1.-alpha)*(fringe*.25-image[:,:,:3])
        return image.clip(.0,1.)

def bake(path=OUTPUT):
    atlas=np.empty((Y*H,X*W,4),np.uint8)
    for i in range(X*Y):
        if i<28:
            plate=Sheet(i)
            if i<16:plate.grass(i)
            elif i<24:plate.panicle(i)
            else:plate.cushion(i)
            tissue=plate.finish()
        else:
            tissue=draw_leaf([2,7,0,12][i-28],17491+i)
            tissue[:,:,2]=tissue[:,:,2]*.647+(.31 if i!=31 else .013)
        y,x=divmod(i,X)
        pixels=(tissue.clip(0.,1.)*255.+.5).astype(np.uint8)
        pixels[:,:,:3]&=np.array([252,252,252],dtype=np.uint8)
        atlas[y*H:(y+1)*H,x*W:(x+1)*W]=pixels
        print('profile',i,'coverage',round(float(tissue[:,:,3].mean()),3),flush=True)
    write_png(path,atlas)
    print('Baked',path,flush=True)

if __name__=='__main__':bake()

