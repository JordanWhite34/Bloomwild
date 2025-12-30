"""Old-growth trees and coastal endemics in world units.
Run blender -b --factory-startup --python Blender/titans.py from the project
root. Every camera distance has a separately grown scaffold. The central
stem, wind at the forks and ground contact points are common to all.
"""
from pathlib import Path
import sys,math
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
import bpy
import numpy as np
import build_library as archive
import export_assets
import leaf_atlas,crown_atlas
from botany import Field,Vector,Quaternion,Random,up,right,front,zero,flat,dirs,gold
from botany import colour,mix,ease,sat,fernlet,shelf,pi,sin,cos,sqrt,tau

# mature height, bole radius, crown radius and first living branches
FORMS={
    'redvault': (117.,5.72,17.7,.321),
    'mistwood': (174.,7.11,34.6,.446),
    'mossdrake': (90.,4.61,19.41,.387),
}
HUES={
    'redvault': ('30221d','745343','1f2c21','3b4e34','717a45','79543b'),
    'mistwood': ('222829','695d50','162a22','3b5344','758262','94794c'),
    'mossdrake': ('24231a','63503d','27291d','564f34','887244','81533b')
}
# The fourth (shadow) variant is never visible. It groups the densest leaf
# fans without turning the entire crown into an opaque mass.
SUFFIX=('', '_far', '_shade','_vista','_sky')


def location(path,t):
    u=sat(t)*(len(path)-1)
    i=min(len(path)-2,int(u))
    return path[i].lerp(path[i+1],u-i)


def branch_path(a,b,bend,n,turn=0.):
    """Spline between exact attachment points in a local vertical plane."""
    path=[]
    tangent=(b-a).normalized()
    side=tangent.cross(up if abs(tangent.y)<.96 else front).normalized()
    size=(b-a).length
    for i in range(n+1):
        u=i/n
        p=a.lerp(b,u)
        p+=bend*sin(pi*u)+side*(turn*size*sin(pi*u)*sin(2.71*pi*u+.571))
        path.append(p)
    return path


class Stand(Field):
    def __init__(self,name,level):
        super().__init__(name,True)
        self.level=level
        self.growing=True
        self.woody=False
        self.skyward=True
        self.h,self.w,self.rim,self.start=FORMS[name]
        self.dark,self.wood,self.deep,self.leaf,self.light,self.rust=map(colour,HUES[name])
        self.conifer=name=='redvault'
        self.table=name=='mistwood'
        self.spur=name=='mossdrake'
        # Material charts use the same seed across tiers. Branch, leaflet,
        # deadwood and ground detail streams are intentionally independent.
        self.seed=177+sum((i+33)*ord(k) for i,k in enumerate(name))
        self.cold=Vector((1.,.921,.781))

    def rng(self,part):
        return Random(self.seed+84631*part).uniform

    def bole(self,t):
        t=max(t,.0)
        direction=flat(self.seed)
        sway=flat(self.seed+.73)
        breath=.023 if self.conifer else .056 if self.table else .091
        shift=(direction*t*t+sway*t*sin(t*8.34)*.493)*self.h*breath
        return up*(t*self.h)+shift

    def radius(self,t):
        base=max(.0,1.-t)
        swell=.14*math.exp(-t*21.4)
        return self.w*(base**(.76 if self.conifer else .87))*(.831+swell+.034*sin(21.*t))

    def timber(self,path,radii,low,high,n,w0=.0,w1=.0,groove=.132,turn=.0):
        if len(path)<2:return
        if isinstance(radii,(int,float)):
            radius=radii
            radii=[radius*(1.-.937*(i/(len(path)-1))**.86) for i in range(len(path))]
        # The joins keep a common bark direction even when the drawing
        # collapses to three triangular faces around a very slender shoot.
        full=(self.level==0 and radii[0]>.084) or (self.level==1 and radii[0]>.483)
        circumference=max(1,round(radii[0]*1.577))
        length=sum((b-a).length for a,b in zip(path,path[1:]))
        repeat=max(.34,length/5.86)
        mark=len(self.v)
        self.cane(path,radii,low,high,n,w0,w1,full,groove,
                  repeat+3 if full else .051,turn)
        if full:
            for i in range(mark,len(self.v)):
                row=self.v[i]
                self.v[i]=(*row[:11],row[11]*circumference,row[12])

    def trunk(self):
        level=self.level
        n=(47,18,11,8,5)[level]
        # More cross sections just above the cathedral of roots. Furrows
        # twist slowly around the living cambium and fade higher up.
        ages=[-.029,.0,.012,.031,.06,.093,.148,.215,.299,.388,
              .467,.536,.607,.671,.751,.836,.915,.967,1.]
        if level:ages=[ages[i] for i in (0,1,4,7,9,12,14,16,18)]
        if level>=3:ages=[-.029,.041,.334,.696,.934,1.]
        q=2 if level==0 else 1
        rows=[]
        for a,b in zip(ages,ages[1:]):
            for j in range(q):rows.append(mix(a,b,j/q))
        rows.append(1.)
        span=max(1,round(self.w*1.7))
        deep=self.dark*.791
        for j,t in enumerate(rows):
            b=len(self.v)
            ctr=self.bole(t) if t>=0 else up*t*self.h
            radius=max(.039,self.radius(max(.0,t)))
            if t<0:radius*=1.043
            wind=.31*max(.0,t)**1.52
            for k in range(n+1):
                a=k*tau/n
                roll=a+.277*t+.126*sin(9.2*t+a)
                flute=.61*sin(9*a+.681*t)+.28*cos(5*a-.662*t)+.32*cos(17*a+.192)
                fissure=.422*sin(13*a+.43+t*11.6)+.368*cos(26*a-.861*t)+.19*sin(3.19*t+31*a)
                factor=(.117+.123*math.exp(-t*12.) if t>.0 else .24)
                rad=radius*(1.+flute*factor+fissure*.037)
                col=deep.lerp(self.wood,sat(.46+.367*t+.225*flute+.143*fissure))
                if j%9==0:col*=.942
                position=ctr+flat(roll)*rad
                position+=up*self.w*(.021*sin(a*4.916+j*.641))*sin(sat(t)*pi)**.811
                self.pt(position,col,wind,k/n*span,4.+.999*max(.0,t+.024)/1.024,3.+self.h/5.63)
            if j:self.strip(b-n-1,n+1)
        if level>1:return
        for i in range(13 if level==0 else 7):
            a=i*gold
            f=self.rng(410+i)
            h=f(.123,.426)
            path=[]
            radii=[]
            n=16 if level==0 else 5
            for j in range(n+1):
                t=j/n
                age=max(.0,t*h-.024)
                p=self.bole(age)
                angle=a+.237*sin(age*9.3)+age*.371
                d=flat(angle)
                r=self.radius(age)
                fraction=.96-.219*t**3+.109*sin(pi*t)
                p+=d*r*fraction
                if j==0:p-=up*self.w*.36
                path.append(p)
                radii.append(r*(.051+.116*(1.-t)**1.481))
            self.timber(path,radii,self.dark,self.wood*.747,7 if level==0 else 4,.0,.036,.194,.267)

    def root_info(self,j):
        # Main props alone touch the soil away from the trunk. These are
        # also the contact centres exported for the simulation.
        f=self.rng(731+j)
        amount=6 if self.table else 5 if self.conifer else 7
        a=tau*(j+.023)/amount+f(-.109,.128)
        span=self.w*f(2.114,2.749)
        width=self.w*f(.173,.229)
        return a,span,width

    def buttresses(self):
        level=self.level
        amount=6 if self.table else 5 if self.conifer else 7
        for j in range(amount):
            a,span,width=self.root_info(j)
            d=flat(a)
            side=d.cross(up)
            f=self.rng(412+j)
            sway=f(-.127,.141)*span
            root=[]
            radii=[]
            # A long clear opening below the living root. The heel at each
            # end of the arch flares before penetrating uneven ground.
            guide=[(.633,2.372,.0,.12),(.772,1.97,.089,.93),
                   (.88,1.684,.218,1.38),(1.135,1.551,.479,1.24),
                   (1.378,1.443,.639,.989),(1.616,1.31,.757,.793),
                   (1.861,1.186,.928,.731),(2.046,.983,1.,.764),
                   (2.193,.717,.881,.719),(2.254,.431,.783,.688),
                   (2.259,.284,.71,.731),(2.33,.117,.641,.984),
                   (2.368,.014,.641,1.071),(2.41,-.427,.652,.841)]
            subset=(range(len(guide)),[0,2,4,7,9,12,13],[0,2,5,7,9,13],
                    [0,3,7,10,13],[0,5,9,13])[level]
            for i in subset:
                x,y,z,k=guide[i]
                u=sat((x-1.)/1.37)
                reach=x*self.w+(span-2.368*self.w)*u
                root.append(d*reach+side*sway*(z-.64*u)+up*self.w*y)
                radii.append(width*k)
            self.timber(root,radii,self.wood*.711,self.dark,(14,7,5,4,3)[level],.0,.0,.163,.389)
            if level!=0:continue
            # Raised lignified ribs along the outer face, hooked roots and
            # short fingerlings disappear into the soil near each foot.
            for direction in (-1,1):
                for group in range(2):
                    subset=range(group,len(root)-group)
                    path=[root[i]+side*direction*radii[i]*(.87 if not group else .561)+
                          up*(.581 if group else .173)*radii[i] for i in subset]
                    widths=[radii[i]*(.162+.049*sin(i*1.813)) for i in subset]
                    self.timber(path,widths,self.dark,self.wood*.798,5,.0,.0,.153,.18*direction)
                p=root[-3]
                q=root[-2]+side*direction*width*.483+up*width*.226
                end=root[-2]+side*direction*width*1.188+d*width*.317-up*.064
                self.timber([p,q,end,end-up*.516],[width*.296,width*.247,width*.132,width*.043],
                            self.dark,self.wood,7,.0,.0,.16)
            for k in range(5):
                pos=root[3+k]+up*radii[3+k]*.857
                self.epiphytes(pos,a+f(-.419,.547),f(.726,1.291),k+j*5)
            for k in range(2):
                axis=flat(a+(-.871 if k else .826))
                pos=root[-4]+axis*width*.413
                for z in range(3):
                    size=f(.196,.469)
                    shelf(self,pos+axis*.129+up*z*.219,a+z*.438,size)

    def epiphytes(self,p,a,size,seed):
        f=self.rng(3073+seed)
        for k in range(3):
            angle=a+gold*k+f(-.381,.312)
            length=size*f(.411,.915)
            axis=dirs(angle,f(.479,1.316))
            self.blade(p,axis,length,length*.281,'18261b',
                       '69703c' if k else '937535',k*.941,-.581*length,2,.231,
                       .003,.047,2,.193,chart=24+(k+seed)%2)

    def details(self):
        if self.level!=0:return
        for j in range(19):
            f=self.rng(5337+j)
            a=j*gold+f(-.11,.17)
            n=14
            line=[]
            widths=[]
            height=f(.064,.27)
            for k in range(n+1):
                t=k/n
                age=height*t
                theta=a+.427*t+.231*sin(t*5.29+j)
                position=self.bole(age)+flat(theta)*self.radius(age)*(1.018+.035*sin(theta*5.))
                line.append(position)
                widths.append((1.-t*.916)*f(.053,.108))
            self.timber(line,widths,self.dark,'4b4b27',4,.0,.011,.134,.12)
            for k in range(2,n,2):
                p=line[k]
                axis=dirs(a+(-1 if k%4==0 else 1)*.958,f(-.619,.463))
                length=f(.381,.792)
                self.blade(p,axis,length,length*.266,'192d20','5e7037',
                           f(-1.,1.),-length*.527,2,.142,.011,.031,
                           chart=26+(k+j)%2)
        for j in range(11):
            f=self.rng(7012+j)
            a=j*gold
            age=f(.024,.221)
            radius=self.radius(age)
            origin=self.bole(age)+flat(a)*radius*.813
            aim=dirs(a,f(-.019,.717))
            size=f(.416,1.619)
            elbow=origin+aim*size
            end=elbow+aim*size*.472+up*.173
            self.timber([origin,elbow,end,end+aim*.064],
                        [size*.593,size*.38,size*.288,size*.013],
                        self.dark,self.wood*1.135,8,.0,.0,.221,.074)
            self.epiphytes(elbow+up*size*.176,a,size,j+151)


    def tower(self,j):
        # Secondary trunks start at low forks and meander independently.
        f=self.rng(61794+j)
        a=j*gold+.917
        start,finish=((.09,.866),(.168,.757),(.314,.941))[j]
        if self.spur:start*=.461
        if self.table:start+=.146
        span=(.21 if self.table else .38 if self.spur else .29)*self.rim
        spread=flat(a)*span*f(.791,1.193)
        lean=flat(a+.716)*span*f(.197,.584)
        path=[]
        for i in range(15):
            u=i/14
            p=self.bole(mix(start,finish,u))
            p+=spread*(1.407*u-.461*u*u)+lean*(sin(pi*u)*sin(4.39*u))
            p+=flat(a+1.31)*span*.218*sin(9.2*u)*u
            path.append(p)
        return start,finish,a,path

    def leaders(self):
        level=self.level
        count=1 if self.table else 3
        self.spines=[(.0,1.,.0,[self.bole(j/40.) for j in range(41)])]
        for j in range(count):
            start,finish,angle,line=self.tower(j)
            self.spines.append((start,finish,angle,line))
            if level==4:continue
            subset=(range(15),[0,1,3,6,9,11,14],[0,2,4,8,12,14],[0,4,8,14])[level]
            radii=[self.w*(.39 if self.conifer else .317)*(1.-(i/14)**.824)*(.946+.047*sin(i))+ .071 for i in subset]
            self.timber([line[i] for i in subset],radii,self.dark,self.wood,
                        (12,6,4,3)[level],.033,.287,.191,.931)

    def branches(self):
        level=self.level
        count=34 if self.conifer else 29 if self.table else 25
        for j in range(count):
            f=self.rng(39317+j)
            pct=(j+.471)/count
            age=mix(self.start,.978,pct)
            if self.table:
                age+=.037*sin(j*1.946)+.029*cos(j*.932)
                age=min(.984,max(self.start,age))
            height=age*self.h
            if self.conifer:
                # Mass at the bottom of each successive whorl, spires
                # visible between its tips and the next tier.
                span=self.rim*(1.-.773*pct**1.566)*f(.793,1.176)
                rise=span*(.133+.538*pct)*f(.714,1.137)
                sag=f(.123,.237)
            elif self.table:
                span=self.rim*(.77+.25*sin(pi*pct)-.59*pct**4)*f(.827,1.041)
                rise=span*(.214+.183*pct)*f(.796,1.113)
                sag=f(-.106,.119)
            else:
                span=self.rim*(.711+.293*sin(pi*pct)-.382*pct**4)*f(.827,1.191)
                rise=span*f(.183,.429)
                sag=f(-.217,.061)
            if level==4 and j%4==2:continue
            a=j*gold+f(-.262,.276)
            axis=flat(a)
            cross=axis.cross(up)
            root=self.bole(age)
            if j%4!=0:
                choices=[(lo,hi,line) for lo,hi,az,line in self.spines[1:]
                         if lo<age<hi and cos(a-az)>.191]
                if choices:
                    lo,hi,stem=choices[0]
                    root=location(stem,(age-lo)/(hi-lo))
            reach=self.bole(age)+axis*span+up*min(rise,.972*self.h-height)
            # Encourage upper limbs to clear the central growing point.
            reach+=cross*f(-.221,.218)*span
            bend=cross*span*f(-.221,.146)-up*span*sag
            points=branch_path(root,reach,bend,10,f(-.047,.072))
            if self.table:
                for i,p in enumerate(points):
                    t=i/10
                    points[i]=p+up*rise*(.477*sin(t*pi)+.229*sin(t*7.96))
            if self.spur:
                for i,p in enumerate(points):
                    t=i/10
                    points[i]=p+up*span*.141*sin(t*pi*1.173)
            base=self.w*f(.143,.271)*(1.-.619*pct)
            wind=.316*age**1.518
            step=.124+span*.0026
            if level<4:
                subset=(range(11),[0,2,4,6,8,10],[0,2,5,8,10],[0,4,7,10])[level]
                radii=[base*(1.-.974*(i/10)**.742)*(.97+.06*cos(4.*i)) for i in subset]
                self.timber([points[i] for i in subset],radii,self.dark,self.wood,
                            (7,4,3,3)[level],wind,wind+step,.167,.411)
            if level>=3:
                # The upper stem passes through the first cluster of
                # leaves. Two drooping shoots hide the exposed axis on
                # distant ridges, leaving light between adjacent whorls.
                profile=32 if self.conifer else 34 if self.table else 36
                sprays=2 if level==3 else 1
                for m in range(sprays):
                    root=points[0]
                    shoot=points[6 if not m else 8]
                    axis=shoot-root
                    length=axis.length*1.27
                    cap=self.leaf.lerp(self.light,f(.264,.837))
                    self.blade(root,axis,length,length*(.333 if level==3 else .417),self.deep,cap,
                               (m+.284)*1.566,-.176*length,1,.184,wind,wind+step,
                               chart=profile+(m+j)%2)
            self.forks(j,points,span,age,a,wind,step)

    def forks(self,j,points,span,age,a,wind,step):
        level=self.level
        amount=10 if self.conifer else 12
        for i in range(amount):
            if level==4 and i not in (2,3,6,7,amount-1):continue
            if level==3 and i%4==1:continue
            f=self.rng(8124+j*128+i)
            side=1. if i%2 else -1.
            t=.194+.792*(i+.26)/(amount-.58)
            t=sat(t)
            p=location(points,t)
            angle=a+side*(1.347-.716*t+f(-.237,.231))
            fraction=f(.784,1.271)*(1.01-.647*t)
            length=span*(.537 if self.spur else .421 if self.table else .529)*fraction
            final=flat(angle)*length
            if self.conifer:
                tip=p+final-up*length*(.19+f(-.141,.211))
                bend=-up*length*.149
            elif self.table:
                tip=p+final+up*length*f(.033,.316)
                bend=up*length*f(-.201,.117)
            else:
                tip=p+final-up*length*f(.321,.796)
                bend=up*length*.141
            bend+=flat(angle+side*1.571)*length*.109
            path=branch_path(p,tip,bend,4,.079)
            w0=wind+step*t
            w1=w0+.081
            if level==0:
                radius=min(length*.057,self.w*.061)
                self.timber(path,radius,self.wood*.719,self.wood,4,w0,w1,.137)
            elif level==1:
                self.timber([p,path[2],tip],length*.049,self.wood*.739,self.leaf,3,w0,w1)
            elif level==2 and i%3==0:
                self.timber([p,tip],length*.069,self.wood*.74,self.leaf,3,w0,w1)
            self.pads(path,angle,j*64+i,length,side,w0,w1,age)

    def pads(self,path,a,index,length,direction,w0,w1,age):
        level=self.level
        f=self.rng(27131+index)
        extent=max(length,.071*self.rim)
        sun=sat(.317+f(-.161,.357)+.321*age)
        base=self.deep.lerp(self.leaf,.391)
        high=self.leaf.lerp(self.light,sun)
        wilt=(index%17 in (1,3)) if not self.spur else index%4==1
        if wilt:high=high.lerp(self.rust,.443)
        if self.conifer:chart=32
        elif self.table:chart=34
        else:chart=36
        # A common low-poly folded bough under the living outer foliage.
        # These carry the branch colour through haze and shadow passes.
        if level>=2:
            groups=(0,0,8,6,4)[level]
            size=(.997 if level==2 else 1.067 if level==3 else 1.411)*extent
            spread=.397 if level==2 else (.434 if self.table else .496) if level==3 else .637
            for k in range(groups):
                yaw=a+(-1 if k%2 else 1)*f(.02,1.381)
                axis=dirs(yaw,(-.461 if self.spur else -.279 if self.conifer else .118)+f(-.354,.462))
                t=f(.047,.939) if k>=2 else .037
                start=location(path,t)
                scale=size*f(.723,1.232)
                roll=f(-1.033,.941)+(1.46 if k==groups-1 else .0)
                # Keep the same terminal sprays down to the skyline. The
                # denser profile includes a web of smaller branches.
                self.blade(start,axis,scale,scale*spread,base,high,roll,-scale*(.294 if self.spur else .164),
                           1,.221,mix(w0,w1,t),w1+.058,2,.221,chart=chart+k%2)
            return
        # Each fork has a living row of side shoots. Secondary axes lean
        # outward, tangent to the upward cupped or descending branch.
        groups=7 if level==0 else 5
        for k in range(groups):
            fraction=(.217+.743*k/(groups-1))
            start=location(path,fraction)
            sign=-1 if k%2 else 1
            yaw=a+sign*(1.239-.414*fraction+f(-.368,.237))
            elevation=-.361 if self.spur else -.198 if self.conifer else .123
            d=dirs(yaw,elevation+f(-.147,.487))
            size=(.679+.417*(1.-fraction))*extent*f(.728,1.11)
            gain=1.317 if level else 1.
            tip=start+d*size*.753-up*size*(.517 if self.spur else .184 if self.conifer else .071)
            root=mix(w0,w1,fraction)
            color=high*f(.851,1.116)
            if level==0:
                self.timber([start,tip],max(.027,size*.031),self.wood,self.deep,3,root,root+.051)
            for m in range(3 if level==0 else 2):
                distance=.427*m if level==0 else .096*m
                p=start.lerp(tip,distance)
                angle=yaw+(-1 if m%2 else 1)*f(.146,.93)
                orient=dirs(angle,elevation+f(-.262,.446))
                l=size*gain*f(.821,1.176)
                broad=.381 if self.table else .337 if self.conifer else .309
                width=broad*(1.097 if level else .821)*l
                twist=f(-1.047,1.2)+direction*.291
                sag=.591 if self.spur else .274 if self.conifer else .18
                profile=chart+(m+k+index)%2
                if self.table and (index+k+m)%4==0:profile=38+(k%2)
                if self.spur and m==1:profile=38+(k%2)
                self.blade(p,orient,l,width,base,color,twist,
                           -sag*l,1 if level else 2,.217,root+.051*distance,root+.097,
                           2,.183,skew=length*.074*sign,wave=.743,chart=profile)
        if level==0 and self.spur and index%3==1:
            self.pendant(path[-1],a,extent,index,base,high,w1)

    def pendant(self,origin,a,size,index,low,high,w0):
        f=self.rng(97133+index)
        k=f(.788,1.371)*size
        side=flat(a+.772)
        path=[origin-up*k*t+side*k*(.102*sin(t*4.361)) for t in (.0,.173,.346,.591,.833,1.)]
        self.timber(path,.037*k,low,self.wood,3,w0,w0+.11)
        for i in range(8):
            t=(i+.77)/8
            p=location(path,t)
            axis=dirs(a+i*gold,-1.147+f(-.173,.313))
            length=k*f(.187,.371)
            self.blade(p,axis,length,length*.231,low,high,i*.411,-length*.374,
                       1,.174,w0+.11*t,w0+.11*t+.047,chart=26+i%2)

    def symbionts(self):
        """A second scale of growth on the bole. Old broken limbs in the
        light below the oldest crown support scrub, fern mats, bark ridges,
        and hanging roots. None of the new shoots occludes the root gaps.
        """
        level=self.level
        count=(19,13,9,7,4)[level]
        for j in range(count):
            f=self.rng(178123+j*941)
            # A low, asymmetric crown descends along the windward side.
            age=self.start*f(.427,.929)
            if j<4:age=self.start*(.564+.097*j)
            reach=(.914+.337*sin(7.*age))*f(.344,1.191)*self.w
            if j<4:reach*=1.31
            a=gold*j+f(-.34,.61)
            d=flat(a)
            high=self.wood*1.187
            radius=self.radius(age)
            root=self.bole(age)+d*radius*.737
            tip=root+d*reach+up*reach*f(-.079,.847)
            arch=flat(a+.5*pi)*reach*f(-.173,.177)+up*reach*.117
            n=(7,4,2,2,1)[level]
            path=branch_path(root,tip,arch,n,.087)
            width=max(.061,reach*f(.057,.142))
            p=.316*age**1.518
            self.timber(path,width,self.dark,high,7 if not level else 3,p,p+.044,.216)
            if j%5==3:continue
            green=self.leaf.lerp(self.light,f(.327,.821))
            for k in range((6,4,3,2,2)[level]):
                t=.89-.093*k
                start=location(path,t)
                angle=a+(.947 if k%2 else -.831)+f(-.36,.374)
                length=reach*f(.326,.741)
                finish=start+dirs(angle,f(.237,1.179))*length
                heel=p+.044*t
                if level<2:
                    self.timber([start,start.lerp(finish,.741)+up*.173,finish],
                                width*.286,self.wood,self.dark,4 if not level else 3,heel,heel+.043)
                count2=(8,3,2,2,1)[level]
                for m in range(count2):
                    q=(m+.481)/count2
                    site=start.lerp(finish,q)
                    h=length*f(.398,.647)*(1.+.118*level)
                    direction=dirs(angle+gold*m,f(-.271,1.141))
                    profile=(32 if self.conifer else 36 if self.spur else 38)+(k+m+j)%2
                    if not level and (m+k)%3==0:profile=26+(k+j)%2
                    self.blade(site,direction,h,h*.317,self.deep,green,
                               f(-1.274,1.417),-.391*h,2 if not level else 1,.217,
                               heel+.043*q,heel+.073,chart=profile)
                if not level and k<2:
                    hang=length*f(.387,1.169)
                    line=[start+flat(a-.571)*.144*sin(4.*v)-up*hang*v for v in (.0,.273,.514,.781,1.)]
                    self.timber(line,.046,self.dark,self.wood,3,heel,heel+.117)
                    for l in range(7):
                        v=(l+.267)/7
                        g=location(line,v)
                        stem=dirs(a+gold*l,-1.136)
                        self.blade(g,stem,.416,.093,self.deep,green,l*.461,-.193,1,.142,
                                   heel+.117*v,heel+.139,chart=18+l%2)
                if level<1 and k%3==1:
                    self.epiphytes(start+up*width*.471,a,reach*.139,j+k)

    def grow(self):
        self.trunk()
        self.buttresses()
        self.details()
        self.leaders()
        self.branches()
        self.symbionts()
        # The living tip is below the top of the canopy. Avoid exposing
        # a single bare pole in the middle of a vast leafy silhouette.
        for i in range((24,19,12,11,9)[self.level]):
            f=self.rng(41627+i)
            age=f(.87,.986)
            start=self.bole(age)
            axis=dirs(gold*i,f(.019,.963) if self.conifer else f(-.421,.323))
            length=self.rim*f(.195,.397)
            height=max(.0,self.h-start.y)
            axis.y=min(height/length,axis.y)
            chart=(32 if self.conifer else 38 if self.table else 36)+i%2
            color=self.leaf.lerp(self.light,f(.364,.813))
            self.blade(start,axis,length,.363*length,self.deep,color,f(-1.427,.857),
                       -.134*length,2 if not self.level else 1,.211,.313*age,.439,chart=chart)
        rows,faces=self.data()
        # Normalize the final shoots, not the root arches or heartwood.
        # The world survey uses these physical extents for navigation.
        target,breadth={'mistwood':(177.673,44.558),'redvault':(117.,28.952),
                        'mossdrake':(90.,30.477)}[self.kind]
        top=rows[:,1]>.621*self.h
        rows[top,1]=.621*self.h+(rows[top,1]-.621*self.h)*((target-.621*self.h)/(rows[:,1].max()-.621*self.h))
        expected_base=-.029*self.h
        assert abs(float(np.min(rows[:,1]))-expected_base)<.003,(self.kind,self.level,'root envelope')
        distance=np.linalg.norm(rows[:,(0,2)],axis=1)
        outer=distance>.694*breadth
        if outer.any():
            t=(distance[outer]-.694*breadth)/(distance.max()-.694*breadth)
            gain=breadth*(.694+.306*t)/distance[outer]
            rows[outer,0]*=gain
            rows[outer,2]*=gain
        return rows,faces


def write():
    import json
    scene,material=archive.setup("Bloomwild • The old-growth forest")
    archive.sc=scene
    archive.mat=material
    if not crown_atlas.DEST.is_file() or '--crowns' in sys.argv:crown_atlas.bake()
    leaf_atlas.preview_material(material)
    crown_atlas.preview_material(material)
    for src in ('titans.py','botany.py','leaf_atlas.py','crown_atlas.py'):
        bpy.data.texts.load(str(here/src))
    folder=here.parent/'Godot/art/botany'
    folder.mkdir(parents=True,exist_ok=True)
    levels=[archive.collection(name) for name in
            ('01 • Giants','02 • Distant forest','03 • Sun silhouettes','04 • Ridgeline','05 • Skyline')]
    catalogue={}
    for j,name in enumerate(FORMS):
        for level,suffix in enumerate(SUFFIX):
            key=name+suffix
            tree=Stand(name,level)
            verts,indices=tree.grow()
            obj=archive.mesh_object(key,((j-1)*104,level*118,0),verts,indices,levels[level],section='botany')
            crown_atlas.preview_charts(obj.data,verts)
            obj['species']=name
            obj['tier']=level
            obj['export_exact']=True
            export_assets.export_component(obj,folder)
            pos=verts[:,:3]
            height=float(np.max(pos[:,1]))
            crown=float(np.max(np.linalg.norm(pos[:,[0,2]],axis=1)))
            print(key,len(verts),'verts',len(indices)//3,'triangles',
                  round(crown,2),'radius',round(height,2),'height',flush=True)
            if not level:
                contacts=[[.0,.0,round(tree.w*1.176,3)]]
                for i in range(6 if tree.table else 5 if tree.conifer else 7):
                    a,span,w=tree.root_info(i)
                    foot=flat(a)*span
                    contacts.append([round(foot.x,3),round(foot.z,3),round(w*1.29,3)])
                catalogue[name]={'roots':contacts,'height':round(height,3),
                                 'radius':round(crown,3),'base':round(float(np.min(pos[:,1])),3)}
    dest=here.parent/'Godot/assets/catalog/titans.json'
    dest.write_text(json.dumps(catalogue,indent=2)+'\n')
    for col in levels[1:]:
        col.hide_viewport=True
        col.hide_render=True
    archive.finish('Titans.blend',(0,0,88),(19,-421,114),(0,0,86),231.)


if __name__=='__main__':write()

