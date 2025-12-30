"""Coastal willow, rime pine, marsh fan and windthorn in world units.
Run blender -b --factory-startup --python Blender/thickets.py. All tiers
share a deterministic set of branches with detail-specific terminal sprays.
"""
from pathlib import Path
import sys
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
import bpy,numpy as np
import build_library as archive
import export_assets,leaf_atlas,crown_atlas
from botany import Field,Vector,Random,up,right,front,zero,flat,dirs,gold
from botany import colour,mix,sat,fernlet,shelf,pi,sin,cos,sqrt,tau
from titans import SUFFIX,location,branch_path

TREES={
    'sough':(10.6,.56,4.17),
    'rimepine':(14.9,.47,3.51),
    'reedfan':(5.72,.337,2.26),
    'windthorn':(6.41,.538,3.12)
}
# Regional ecotypes use the same root and collision envelope as rimepine.
ECOTYPES={'cragpine':'rimepine','rainfir':'rimepine'}
PALETTES={
    'sough':('242720','5c5041','253522','465a3a','7a8551','8c6736'),
    'rimepine':('29241d','594c3b','212d25','394b37','5e704d','725939'),
    'cragpine':('302621','62513d','232d21','394632','5d6943','7a5b38'),
    'rainfir':('29251f','594e41','23332e','375043','587058','686342'),
    'reedfan':('262820','574e3d','1e3026','465a37','7c8751','966642'),
    'windthorn':('222120','5e5343','343928','6a603d','a97f49','875638')
}


class Grove(Field):
    def __init__(self,name,level):
        super().__init__(name,True)
        self.level=level
        self.growing=True
        self.woody=False
        self.species=ECOTYPES.get(name,name)
        self.h,self.w,self.rim=TREES[self.species]
        self.dark,self.wood,self.deep,self.leaf,self.light,self.rust=map(colour,PALETTES[name])
        self.pine=self.species=='rimepine'
        self.willow=name=='sough'
        self.fan=name=='reedfan'
        self.thorn=name=='windthorn'
        self.seed=179+sum((i+51)*ord(c) for i,c in enumerate(name))

    def rng(self,part):
        return Random(self.seed+29311*part).uniform

    def leader(self,j,t):
        # Hairline terminal twigs lean first under the prevailing wind.
        # Older wood follows a much wider arc. Every level samples one
        # continuous axis so that no fork or leaf cluster changes side.
        axis=flat(j*gold+1.21)
        lean=right*(t*t*(2.-t))
        if self.willow:
            spread=axis*(1.112+.586*j)*t*(.692+.308*t)
            elbow=flat(.869+j)*t*(.39*sin(6.37*t+j)+.087*sin(t*11.31))
            grain=flat(2.247+j)*(.074*sin(13.1*t+j*.46)*min(1.,4.*t))
            p=up*self.h*t*(.852-.092*j)+spread+elbow+grain
            p+=front*(.432*t*sin(4.71*t+j))+lean*.741
            # Older shoots hand the crown over to the two forked shoulders.
            p-=up*((.363-.151*j)*max(.0,(t-.77)/.23)**2)
            r=self.w*(.913-.236*j)*(.978-.963*t**.953)
        else:
            # The seaward fork bows out of the wind. Its two smaller
            # leaders fan across the old wood instead of tracing it.
            angle=(1.04,3.31,5.019)[j]
            spread=flat(angle)*(1.371+j*.164)*t*(1.62-.62*t)
            bow=right*t*(1.657-.209*j+.233*sin(6.7*t+.79*j))
            curl=flat(1.936+j*.814)*sin(8.37*t)*(.147+.069*j)
            p=up*self.h*(.843-j*.089)*(t+.026*sin(5.16*t))
            p+=spread+bow+lean*.991+curl
            p+=axis*(.073*sin(12.9*t)*sin(pi*t))-.291*up*t*t
            r=self.w*(.987-.24*j)*(1.-.972*t**.937)
        foot=1.-min(1.,t*7.)
        return p,max(.008,r*(1.+.251*foot*foot+.061*sin(14.37*t+j)*sin(pi*t)))

    def split_bole(self,j):
        level=self.level
        count=(24,14,7,6,4)[level]
        points=[self.leader(j,i/count) for i in range(count+1)]
        path,radii=map(list,zip(*points))
        flared=self.dark.lerp(self.wood,.284)
        n=(16,9,5,4,3)[level]
        self.cane([path[0]-up*.541]+path,[radii[0]*.963]+radii,flared,
                  self.wood,n,.0,.121,True,.124,3.+self.h/5.3,.639)
        # Keep the sculpture's knots on their original age scale.
        samples=[self.leader(j,i/12.) for i in range(13)]
        self.leaders.append([s[0] for s in samples])
        self.radii.append([s[1] for s in samples])

    def terminal(self,tip,j,w0,heading=0.,leader=False):
        """A tapered plume of tip growth, not a sawn-off branch."""
        level=self.level
        f=self.rng(7348+j)
        count=(7,6,5,4,3)[level] if leader else (5,4,3,2,1)[level]
        for k in range(count):
            yaw=heading+gold*k+f(-.39,.28)
            direction=flat(yaw)
            size=f(.581,1.141)*(1.236 if leader else .916)
            leaf=self.leaf.lerp(self.light,f(.144,.983))
            if self.willow:
                branch=direction*.741+up*(f(.097,.576) if leader else f(-.516,.193))
                color=leaf
                chart=34+k%2
                bend=size*.196
            else:
                branch=direction*.793+right*.577+up*f(.019,.672)
                color=leaf.lerp(self.rust,.186 if k%3 else .547)
                chart=38+k%2
                bend=-size*.097
            end=tip+branch.normalized()*size
            radius=size*(.191+.016*min(level,3))
            self.spray(tip,end,radius,color,chart,yaw,w0,w0+.067,
                       3 if not level else 2 if level<2 or leader else 1,bend,size*.074)
            if self.willow and (k%2 or leader) and (level<3 or leader):
                # A light, arching top followed by the heavy older shoots.
                tail=end+direction*size*.116-up*size*f(.714,1.393)
                self.spray(end,tail,size*.213,color,35-k%2,yaw*.597,w0+.067,w0+.137,
                           2 if not level else 1,.0,size*.091)


    def trunk(self):
        level=self.level
        h=self.h
        w=self.w
        self.leaders=[]
        self.radii=[]
        if self.pine:count=1
        elif self.fan:count=3
        elif self.willow:count=2
        else:count=3
        for j in range(count):
            if self.thorn or self.willow:
                self.split_bole(j)
                continue
            f=self.rng(318+j)
            line=[]
            radii=[]
            axis=flat(j*gold+1.21)
            for i in range(13):
                t=i/12
                growth=t*t*.37+t*.63
                if self.pine:
                    p,r=self.fir_axis(t)
                elif self.fan:
                    p=up*h*t*(.766-j*.114)+axis*(.823+j*.179)*growth
                    p+=flat(.716+j)*.196*sin(t*5.71)
                    p+=axis*.139*sin(14.9*t+j)*t
                    r=w*(.626-.116*j)*(.971-.461*t+.093*cos(24.1*t))
                radii.append(max(.009 if self.pine else .023,r*(1.+.231*max(.0,1.-t*8.))))
                line.append(p)
            self.leaders.append(line)
            self.radii.append(radii)
            line=[line[0]-up*.541]+line
            radii=[radii[0]*.983]+radii
            subset=(range(14),[0,1,2,3,5,6,8,10,13],[0,1,4,6,9,13],[0,3,6,9,13],[0,5,9,13])[level]
            n=(17,9,4,4,3)[level]
            self.cane([line[i] for i in subset],[radii[i] for i in subset],
                      self.dark,self.wood,n,.0,.121,level<2 or self.pine,.136 if self.pine else .181,
                      3.+h/4.71 if self.pine else 3.+h/5.3 if level<2 else .073,.816)
            if level==0 and self.fan:
                for i in range(3,13):
                    k=i*gold
                    p=line[i]
                    d=dirs(k,-.311)
                    q=p+d*radii[i]
                    self.cane([p,q,q+d*.083-up*.073],[radii[i]*.761,.057,.011],
                              self.dark,self.wood,5,.01*i,.011*i,True,.216)
        if level>=2:return
        if not level:self.knots()
        for j in range(8):
            f=self.rng(721+j)
            a=j*gold
            d=flat(a)
            length=w*f(1.293,2.438)
            line=[up*w*1.231+d*w*.537,up*w*.553+d*w*.697,
                  d*length*.597+up*w*.137,d*length*.831-up*.019,d*length-up*.177]
            # Roots still fill a large part of the frame when a tall
            # specimen changes tier. Carry the near bark coordinates,
            # broad shoulder and tapered tips across that transition.
            self.cane(line,[w*.089,w*.207,w*.283,w*.177,w*.031],self.wood,self.dark,
                      7 if not level else 4 if self.willow and j%2 else 5,bark=True,groove=.144)
            if level==0 and j%2==0:
                fernlet(self,line[2]+up*.038,a,f(.347,.724),'273323','78813e',5,False)
        if level==0 and (self.willow or self.thorn):
            for i in range(5):
                a=i*.381-.917
                p=self.leaders[0][2]+flat(a)*w*.672+up*(i*.113)
                shelf(self,p,a,w*(.594+.147*sin(i*5.11)))

    def knots(self):
        """Raised bark shoulders and healed branch collars. Their roots
        overlap the load-bearing bole below the surface. Each broken limb
        ends with splintered earlywood and its own old lateral shoots.
        """
        f=self.rng(1722)
        axis=self.leaders[0]
        radii=self.radii[0]
        for j in range(6 if self.willow else 9):
            a=j*gold+f(-.213,.237)
            direction=flat(a)
            side=flat(a+.5*pi)
            age=f(.093,.783)
            length=self.w*f(.437,1.236)
            t=age*12.
            radius=mix(radii[int(t)],radii[int(t)+1],t-int(t))
            q=location(axis,age)+direction*radius*.682
            shoulder=q+direction*radius*.347
            end=q+direction*(radius*.491+length)+up*f(-.19,.284)
            w=min(self.w*.167,radius*.264)
            weight=.121*age
            tip=end+direction*w*.213+up*w*.376
            path=[q,shoulder,shoulder.lerp(end,.447)+side*w*.413+up*w,end,tip]
            self.cane(path,[w*2.17,w*1.74,w*1.14,w*.64,w*.013],self.dark,self.wood*1.173,
                      6,weight,weight+.009,True,.191,.031,.459)
            for i in range(1+j%2):
                p=path[2]
                d=dirs(a+(.814 if i else -.673),f(.083,.957))
                s=p+d*length*.681
                self.cane([p,s+up*.052,s+d*.089],[w*.54,w*.31,w*.016],
                          self.wood*.771,self.wood,3,weight,weight+.016)
                if j%3==0:
                    self.spray(s,s+d*f(.241,.387)-up*.123,.087,self.leaf,
                               28+i if self.pine else 18+i,a,weight+.013,weight+.051,2,-.018)
        # An old furrow follows the bole and curls over a buttress.
        for i in range(4 if self.willow else 7):
            origin=i*gold
            length=4+i%3
            path=[]
            widths=[]
            for k in range(length+1):
                t=k/length
                a=origin+.619*t+.188*sin(k*.933+origin)
                radius=radii[k]*f(.863,1.018)
                path.append(axis[k]+flat(a)*radius)
                widths.append(max(.001,self.w*.132*(1.-t*t)))
            self.cane(path,widths,self.dark,self.wood*.791,
                      5,.0,.093*length/12.,True,.221,.043,.391)

    def spray(self,origin,tip,radius,green,chart,roll,w0,w1,n=1,bend=0.,sweep=.0):
        """Carry the whole branching profile from shoulder to terminal
        bud. Both sides of a folded shoot follow a curved rachis. Sample
        the same continuous atlas only once across the entire branch.
        """
        stem=tip-origin
        axis=stem.normalized()
        side=axis.cross(up if abs(axis.y)<.984 else right).normalized()
        first=len(self.v)
        for i in range(n+1):
            t=i/n
            mid=origin+stem*t+(up*bend+side*sweep)*sin(t*pi)
            tangent=(stem+(up*bend+side*sweep)*pi*cos(t*pi)).normalized()
            across=(side-tangent*side.dot(tangent)).normalized()
            normal=across.cross(tangent)
            twist=roll+.376*t+.194*sin(t*pi)
            reach=across*cos(twist)+normal*sin(twist)
            tone=self.deep.lerp(green,.319+.609*t**.93)
            for j in (-1,1):
                # The chart shapes the edge. Keeping a full-width panel
                # avoids truncating the innermost and outermost leaflets.
                q=mid+reach*(j*radius*(1.111-.184*t))
                c=tone*(.953+.067*j+.056*sin(7.37*t))
                self.pt(q,c,mix(w0,w1,t),chart*2.+2.5+.5*j,2.+.999*t,.117)
            if i:self.strip(first+2*i-2,2)

    def fir_axis(self,t):
        """Spiral grain below a broken canopy, long wind bends above.
        The stems share their root envelope and turn only above eye level.
        """
        crag=self.kind=='cragpine'
        narrow=self.kind=='rainfir'
        angle=3.713 if crag else 1.731 if narrow else .173
        s=max(.0,(t-.083)/.917)
        bow=s*s*(.784 if crag else -.316 if narrow else .126)
        bow+=sin(s*7.631)*s*(.329 if crag else .124)
        sweep=s*(.143*sin(s*6.26+angle)-.071*sin(s*11.327+.816))
        if crag:
            # The lee side has grown through, leaving the old axis bent
            # towards the prevailing wind behind the upper crown.
            bow+=1.44*max(.0,s-.43)+.441*s*sin(s*11.69)
            sweep+=.446*s*sin(9.731*s)
        p=up*(self.h*t)+flat(angle)*bow+flat(angle+pi*.5)*sweep
        radius=self.w*(1.-t**(.788 if crag else .581 if narrow else .672))
        radius*=.713+.287*(1.-min(1.,6.*t))
        return p,max(.008,radius*(1.+.061*sin(t*17.18)+.031*sin(t*31.57)))

    def whorls(self):
        """Uneven lengths of a year's growth. Broken and shaded limbs
        leave holes in the skirts before the open crown closes up again.
        """
        crag=self.kind=='cragpine'
        narrow=self.kind=='rainfir'
        years=(16 if narrow else 14 if crag else 16)
        low=.243 if crag else .102 if narrow else .149
        heading=.491 if crag else .0
        for year in range(years):
            f=self.rng(176+year)
            number=3+int(f(.0,2.041))
            if year%4==2:number+=1
            if crag and year in (3,7,9):number-=1
            if narrow:number=min(4,number)
            heading+=gold+f(-.541,.43)
            stage=(year+f(.114,.781))/years
            health=f(.837,1.116)
            if (year+(1 if crag else 0))%7==1:health*=.718 if crag else .922
            for radial in range(number):
                index=year*7+radial
                g=self.rng(2128+index)
                a=heading+(radial+g(-.176,.167))*tau/number
                s=min(.989,max(.0,stage+g(-.44,.394)/years))
                age=mix(low,.978,s)
                if crag:
                    cover=(.439+.78*sin(pi*(.058+.849*s)))*(1.-.114*s)
                    cover*=.769+.477*cos(a-3.833)
                    if year in (0,2,3):cover*=.716
                    if s>.831:cover*=(1.-s)**.53*2.583
                elif narrow:
                    cover=(1.-.95*s**1.133)*(.691+.083*sin(pi*s))
                else:
                    cover=(1.-.941*s**1.203)*(.942+.116*sin(3.27*s))
                # Smaller interleaved growth interrupts the silhouette
                # between two strong years of larger lateral branches.
                if (year+radial)%7==3:cover*=.62
                cover*=1.+.113*sin(a*2.33+1.98*s)+.052*cos(3.61*a+year)
                length=max(.184,self.rim*cover*health*g(.917,1.213))
                pitch=(g(-.263,.041)+.368*s)
                if narrow:pitch-=.463*(1.-s)
                if crag:pitch+=.324-.224*s
                yield index,age,a,length,pitch

    def conifer(self):
        """Boughs bear paired drooping sprays, rising candles and worn
        interior twigs. All tiers use the same season and terminal buds.
        """
        level=self.level
        crag=self.kind=='cragpine'
        narrow=self.kind=='rainfir'
        fruits=0
        for j,age,a,size,pitch in self.whorls():
            f=self.rng(23041+j)
            p=location(self.leaders[0],age)
            turn=f(-.137,.121)+(.303*sin(3.747-a) if crag else .0)
            end=p+dirs(a,pitch)*size
            fold=f(.071,.227)*(.923-.277*age)
            if narrow:fold*=1.673
            sag=flat(a+pi*.5)*(turn*size)-up*(size*fold)
            path=branch_path(p,end,sag,6,.027)
            w0=.121*age
            ripe=self.leaf.lerp(self.light,f(.193,.667)+.273*age)
            ripe*=f(.893,1.136)
            if j%9==0:ripe=ripe.lerp(self.rust,.317)
            # Keep an unbroken centreline of needles around every load
            # bearing limb. The leading tip grows clear of the support.
            across=f(-.519,.621)
            crown=32+j%2
            bulge=(.211,.271,.361,.394,.513)[level]
            center=(end-path[-2]).normalized()
            reach=size*(.237+.081*age)
            size2=size+.392*(age**1.9)
            fore=end+center*reach
            self.spray(p,fore,size2*bulge,ripe,crown,across,w0,w0+.071,
                       (4,3,2,2,1)[level],-size*fold*1.231,size*turn)
            if level<2:
                subset=([0,1,2,3,5,6],[0,3,6])[level]
                basal=min(.145,.017+size*.023)*(1.077-.46*age)
                widths=[basal*(1.047,.823,.649,.467,.283,.146,.061)[i] for i in subset]
                self.cane([path[i] for i in subset],widths,self.dark,self.wood,
                          4 if not level else 3,w0,w0+.047,True,.131,.086)
            if not level and 1.12<path[4].y<5.376 and fruits<9 and j%2:
                # Old seed cones hang clear of the bough. Each scale
                # catches a narrow sunlit rim on the side facing away.
                g=self.rng(1612+j)
                anchor=path[4]
                axis=dirs(a+g(-.931,.731),g(-1.51,-1.03))
                size_cone=g(.071,.119)*(.83 if narrow else 1.13 if crag else 1.)
                radius=size_cone*(.472 if narrow else .601)
                weight=w0+.047*.724
                q=anchor+axis*size_cone*.437
                self.cane([anchor,q],[.009,.005],self.wood,self.rust,3,weight,weight+.004)
                self.pod(q+axis*size_cone,(radius,size_cone,radius),self.dark.lerp(self.rust,.513),
                         self.rust*1.273,6,4,.073,weight+.004,axis,5,34,.213,a)
                fruits+=1
            # Layers turn through each other instead of lying on the
            # upper surface. The oldest skirt hangs past the live tips.
            for i in range(7):
                if level==2 and i in (1,4):continue
                if level==3 and i in (0,4,6):continue
                if level==1 and i==5 and age>.54:continue
                if level==1 and i==0:continue
                if level==4 and (i not in (2,5) or i==2 and j%5==1):continue
                g=self.rng(1138+j*329+i)
                t=(i+g(.461,1.294))/7.918
                q=location(path,t)
                side=-1 if i%2 else 1
                a2=a+side*(1.311-.79*t+g(-.264,.246))
                opening=.614-.307*t+.073*age
                if crag:opening*=1.108
                amount=size2*opening*g(.759,1.147)
                lift=.373*age+g(-.461,.112)-.119
                weight=g(.107,.494)+(.491 if narrow else -.113 if crag else .0)
                tip=q+dirs(a2,lift)*amount-up*(amount*weight*.598)
                root=w0+.047*t
                arch=(.064 if crag else .171)*amount
                elbow=q.lerp(tip,.517)+up*arch+flat(a)*amount*.058
                if not level:
                    radius=min(.028,amount*.016)
                    self.cane([q,elbow,tip],[radius,radius*.53,radius*.044],self.wood,self.deep,
                              3,root,root+.03)
                green=ripe.lerp(self.light,g(.071,.532))
                twist=side*g(-.591,.721)
                # Primary fork and final candle, retained even on the
                # skyline to soften the edge and hide the branch end.
                tip2=tip+dirs(a2+g(-.28,.18),lift+g(-.167,.364))*amount*.191
                increase=(1.,1.089,1.116,1.318,1.741)[level]
                finish=q.lerp(tip2,increase)
                self.spray(q,finish,amount*(.241+.053*level),green,32+(i+j)%2,twist,
                           root,root+.067,3 if not level else 1,arch,amount*.038)
                if level>2:continue
                sprays=(3,2 if age<.47 else 1,1)[level]
                for k in range(sprays):
                    step=g(.126,.311)+.241*k
                    base=location([q,elbow,tip],step)
                    yaw=a2+side*(-1 if k%2 else 1)*g(.164,.939)
                    pitch2=lift+g(-.298,.411)+(.127 if crag else .0)
                    length=amount*g(.437,.826)*(1.244 if level else 1.)
                    tone=green*g(.791,1.146)
                    if (j+i+k)%18==3:tone=tone.lerp(self.rust,.493)
                    hang=weight if k!=1 else .073
                    aim=base+dirs(yaw,pitch2)*length-up*length*hang
                    roll=(g(.718,1.492) if k!=1 else g(-.171,.536))*side
                    chart=28+(i+j+k)%2 if not level and k else 32+(i+j+k)%2
                    broad=(.238 if not level else .292)*length
                    self.spray(base,aim,broad,tone,chart,roll,root+.03*step,root+.076,
                               2 if not level else 1,.137*length,length*.044)
            if level==4 or (level==3 and (j%3==0 or age<.33)):continue
            # Short, rising inner shoots break the silhouette of the
            # exposed trunk and face the light near the crown.
            for i in range((5,2,2,1,0)[level]):
                g=self.rng(4410+j*27+i)
                t=g(.024,.347) if i!=2 else .843
                origin=location(path,t)
                fan=dirs(a+g(-.967,.918),g(.137,.947)+age*.29)
                length=size2*g(.231,.454)+.107*age
                tip=origin+fan*length
                self.spray(origin,tip,length*(.216+.031*level),ripe*1.113,
                           28+i%2 if not level else 32+i%2,
                           i*gold+.419*a,w0+.047*t,w0+.081,2 if not level else 1,-.091*length)
        # Thin leaders put on short internodes late in the year. Between
        # the heavier whorls the newest shoots form an irregular spire.
        count=(51,37,19,24,19)[level]
        for i in range(count):
            g=self.rng(9811+i*117)
            u=(i+.147)/count
            age=.553+.428*u
            p=location(self.leaders[0],age)
            length=g(.549,1.127)*(1.063-.61*u)
            if narrow:length*=.894
            axis=dirs(gold*i+g(-.477,.813),g(.037,.68)+.311*u)
            tip=p+axis*length
            tone=self.leaf.lerp(self.light,g(.233,.897))
            self.spray(p,tip,length*(.277+.043*level),tone,32+i%2,gold*i,
                       .121*age,.183,2 if not level else 1,-.174*length)
        for j in range(13 if level<2 else 9 if level<4 else 7):
            a=j*gold
            g=self.rng(j+413)
            t=.915+.0069*j
            p=location(self.leaders[0],t)
            q=p+dirs(a,g(.424,1.217)+.028*j)*g(.351,.738)
            self.spray(p,q,.104+.013*level,self.light*.987,32+j%2,
                       a*.967,.121*t,.162,2 if level<2 else 1,-.066)
        # The terminal leader extends well beyond last year's growth.
        # Cross two sets of tapering buds around its live tip.
        p=location(self.leaders[0],.96)
        q=self.leaders[0][-1]+up*(.064 if crag else .328)
        for i in range(3):
            self.spray(p,q,.107+.009*level,self.light,32+i%2,
                       i*1.047,.117,.143,2 if not level else 1,.0)
        if level>0:return
        for j in range(8):
            g=self.rng(j+421)
            a=j*gold
            t=g(.051,.243)
            p=location(self.leaders[0],t)
            d=dirs(a,g(-.497,.213))
            q=p+d*g(.381,.836)-up*.094
            self.cane([p,q,q+d*.227+up*.087],[.069,.038,.006],
                      self.dark,self.wood,5,.113*t,.024,True,.273)


    def swamp(self):
        """The split blades of each weathered frond leave a gap along
        the midrib. Broad hanging leaves overlap around the older stems.
        """
        level=self.level
        for j,stem in enumerate(self.leaders):
            top=stem[-1]
            for i in range(17):
                # Alternate the retained pinnae on adjacent stems. Keep a
                # folded terminal rosette without piling crowns together.
                if level==4 and i%3==1 and i!=13:continue
                f=self.rng(7011+37*j+i)
                age=(i+.464)/17
                a=gold*i+.74*j+f(-.198,.176)
                reach=self.rim*f(.763,1.14)*(1.-.076*j)
                spread=.138+1.024*age
                height=reach*(.951-.172*age+.076*sin(12.*age+j))
                bend=reach*(.246+1.246*age+.098*cos(8.69*age+i))
                path=[]
                for k in range(11):
                    t=k/10
                    path.append(top+flat(a+.163*t)*reach*spread*(t*.761+t*t*.278)
                                +up*(height*t-bend*t*t))
                color=self.light.lerp(self.rust,sat(2.56*age-1.777))
                color=color.lerp(self.leaf,f(.063,.698))
                if level==0:
                    self.cane(path,.043,self.wood,self.leaf,4,.12,.227)
                if level==1:
                    self.cane([path[k] for k in (0,3,6,9,10)],.043,self.wood,self.leaf,3,.12,.227)
                if i%2==0 or level!=4:
                    # Newly unfurled terminal pair around each split rib.
                    axis=(path[10]-path[8]).normalized()
                    start=path[8]
                    size=reach*f(.147,.247)
                    middle=start.lerp(path[10],.636)
                    for side in (-1,1):
                        end=path[10]+axis*size+flat(a+.791*side)*size*.516
                        self.spray(middle,end,size*.447,color,
                                   22+(i+side)%2 if not level else 36+i%2,
                                   side*.671,.211,.264,2 if not level else 1,.053)
                if level>=2:
                    # The shape of the full rachis is visible from above
                    # and below. Preserve the long outer reach of each fan.
                    n=4 if level==2 else 3 if level==3 else 2
                    b=len(self.v)
                    for k in range(n+1):
                        t=k/n
                        q=location(path,t)
                        width=reach*(.126+.191*sin(pi*t))*(1.611 if level==4 else 1.313 if level==3 else 1.137)
                        across=flat(a+pi*.5+.17*t)
                        for side in (-1,1):
                            p=q+across*width*side+up*width*((.374*t+.192*sin(i*.749))*side-.213)
                            self.pt(p,self.deep.lerp(color,.231+.769*t),.12+.133*t,
                                    2.5+2.*(36+i%2)+.5*side,2.+.999*t,.087)
                        if k:self.strip(b+2*k-2,2)
                    count=6 if level==2 else 4 if level==3 else 2
                    for k in range(count):
                        t=(k+.49)/count
                        d=location(path,t)
                        side=1 if (i+k)%2==1 else -1
                        axis=flat(a+side*(1.146-.641*t+.181*sin(3.713*i+t)))
                        length=reach*(.271+.166*sin(t*pi))*(1.343 if level==4 else 1.148 if level==3 else 1.)
                        end=d+axis*length-up*(length*f(.203,.667))
                        self.spray(d,end,length*(.337 if level==4 else .286),color,36+(k+i)%2,side*.521,
                                   .12+.133*t,.179+.133*t,1,.041)
                    continue
                for k in range(2,11,1 if not level else 2):
                    t=k/10
                    for side in (-1,1):
                        start=path[k-1].lerp(path[k],.6 if side<0 else .191)
                        axis=flat(a+side*(1.278-.671*t))+(path[k]-path[k-1]).normalized()*.561
                        size=reach*(.197+.222*sin(t*pi))*f(.749,1.237)
                        if level:
                            end=start+axis.normalized()*size-up*(.263+.377*t)*size
                            self.spray(start,end,size*.349,color,36+(k+i)%2,side*.492,
                                       .12+.104*t,.16+.091*t,2,.046)
                        else:
                            self.blade(start,axis,size,size*.241,self.deep,color,
                                       side*.429,-size*(.397+.227*t),3,.174,.12+.104*t,.16+.091*t,
                                       chart=26+(k+i)%2 if i%3!=1 else 22+(k%2))
            if not level:
                for i in range(8):
                    a=gold*i
                    p=top-flat(a)*.021-up*.091
                    self.falling(p,.219,.731+.223*i,.109,self.deep,self.rust,9,.121,False,a)
            else:
                for i in range(5 if level<3 else 3):
                    a=gold*i
                    q=top+flat(a)*.217
                    d=q+flat(a)*.139-up*(.926+i*.264)
                    self.spray(q,d,.241,self.rust*.817,34+i%2,a,.116,.238,
                               2 if level<=2 else 1,.0,.119)

    def willow_crown(self,j):
        """Bend leading shoots over a shallow arch into hanging catkins.
        Each tip uses one curved, tapered blade to support its many leaves.
        Retain the longest, widely spaced shoots when viewed at distance.
        """
        level=self.level
        leader=self.leaders[j][-1]
        count=(11,10,10,9,9)[level]
        for i in range(count):
            f=self.rng(123114+j*193+i*31)
            age=(i%5+.194)/5
            t=1.-.153*age
            root=leader if not i else self.leader(j,t)[0]
            a=gold*i+1.79*j-.11+f(-.33,.29)
            d=flat(a)
            side=flat(a+pi/2)
            h=f(.817,1.159)
            crease=f(-.187,.294)
            shoulder=f(.497,.923)*h*(1.046-.257*age)
            reach=f(.98,1.947)*h*(.917+.72*age)
            fall=f(.819,1.963)*h*(.91+.397*age)
            color=self.leaf.lerp(self.light,f(.1,.831))
            def tip(u):
                # Extend the soft upper arc, slowing the horizontal growth
                # before the pendulous, light-seeking end of the shoot.
                arc=1.-(1.-u)**2.39
                y=shoulder*(1.-(1.-u)**5.11)-fall*(u**2.031)
                return root+d*reach*arc+side*crease*sin(4.336*u)+up*y
            width=f(.123,.184)*h*(1.23 if level==0 else 1.53 if level==1 else 2.05)
            steps=(7,3 if i%3 else 4,3,3,3 if i%3 else 2)[level]
            row=len(self.v)
            wind=.121*t
            roll=f(-.464,.312)
            for k in range(steps+1):
                u=k/steps
                center=tip(u)
                tangent=(tip(min(1.,u+.022))-tip(max(.0,u-.022))).normalized()
                across=(side-tangent*side.dot(tangent)).normalized()
                angle=roll+.779*u+.631*sin(4.19*u+.776*i)
                axis=across*cos(angle)+tangent.cross(across)*sin(angle)
                span=width*(.684+.56*sin(pi*u)+.097*sin(i+u*4.671))
                tone=self.deep.lerp(color,.521+.421*sin(u*2.37))
                for sign in (-1,1):
                    self.pt(center+axis*span*sign,tone*(1.+.067*sign),wind+.109*u,
                            (34+(i+j)%2)*2.+2.5+.5*sign,2.+.999*u,.116)
                if k:self.strip(row+2*k-2,2)
            for k in range((3,1 if i%3 else 2,1,1,0)[level]):
                u=.16+.451*((i*2+k*3)%7)/6.
                offset=1 if (i+k)%2 else -1
                spread=d*.17+side*offset*f(.296,.633)
                start=tip(u)
                end=start+spread*(.79+.317*age)-up*f(.447,1.219)
                w=wind+.109*u
                self.spray(start,end,width*f(.487,.843),color,18+(k+i)%2,a*.473,
                           w,w+.084,2 if not level else 1,.127,.091)
                if not level:
                    self.spray(start,end+side*.157-up*.447,width*.599,color*.941,
                               18+(k+i+1)%2,a*.531-.741,w,w+.13,2,.213,-.119)

    def cap_leader(self,j):
        """A broken hawthorn sends short spurs along the prevailing wind."""
        level=self.level
        for i in range((8,5,6,5,3)[level]):
            f=self.rng(56111+j*193+i*31)
            t=f(.811,.976)
            angle=gold*i+.671*j
            p=self.leader(j,t)[0]
            h=f(.827,1.263)
            direction=flat(angle)*.529+right*.816+up*f(.234,1.072)
            p2=p+direction*h
            color=self.light.lerp(self.rust,f(.174,.748))
            self.spray(p,p2,h*.203,color,38+i%2,angle,.121*t,.191,2 if not level else 1,-.171*h)

    def shrub(self):
        level=self.level
        for j,line in enumerate(self.leaders):
            if self.willow:
                self.willow_crown(j)
            else:
                self.cap_leader(j)
                self.terminal(line[-1],98+j,.121,j*.536,True)
            for i in range(8):
                if level==4 and (i in (1,4) if self.willow else i in (3,7)):continue
                f=self.rng(11029+j*317+i)
                t=(i+.461)/8
                age=(.148+.771*t) if self.thorn else (.209+.716*t)
                p=self.leader(j,age)[0]
                a=gold*i+.863*j+f(-.437,.466)
                d=flat(a)
                if self.thorn:
                    # Each windward branch first escapes its own fork.
                    # Only the fine shoots of the crown all point inland.
                    d=d.lerp(right,.243+.111*t).normalized()
                size=self.rim*(1.-.413*t)*f(.792,1.197)
                if i+j in (3,7):size*=.793
                spring=f(.291,.789) if self.willow else f(.279,.774)
                lift=f(.237,.412) if self.willow else f(-.221,.098)
                arc=f(.033,.079)
                sweep=flat(a+pi*.5)
                path=[]
                for k in range(13):
                    u=k/12
                    lobe=sin(pi*u)
                    stem=p+size*(d*(u*(.807+.193*u))+up*(u*spring+lobe*lift))
                    stem+=sweep*size*(lobe*arc*sin(2.12*pi*u+.724*i))
                    stem+=up*size*(.037*lobe*sin(2.78*pi*u+1.446*i))
                    if self.thorn:stem+=right*size*(.537*u*u)
                    path.append(stem)
                end=path[-1]
                age_w=.121*age
                if level<2:
                    thickness=self.w*(.288-.167*t)
                    # The lowest arms stay in profile against the sky from
                    # ground level. Preserve their curved shoulder and elbow.
                    subset=range(13) if not level else (0,2,4,6,8,10,12)
                    if self.willow and level==1 and i<2:subset=(0,1,2,3,4,6,8,10,12)
                    widths=[thickness*(.073+.927*(1.-k/12.)**1.248)*
                            (1.+.137*cos(k*1.13)+.14*(1.-k/12.)**6) for k in subset]
                    self.cane([path[k] for k in subset],widths,self.dark.lerp(self.wood,.326),self.wood,
                              7 if not level else (5 if self.thorn else 4),age_w,age_w+.079,True,.109,.039,.327)
                elif level in (2,3):
                    self.cane([path[k] for k in ((0,4,8,12) if level==2 else (0,6,12))],
                              self.w*(.283-.167*t),self.dark,self.wood,3,age_w,age_w+.079,True)
                if level<3 or i%2==0:
                    self.terminal(end,8*j+i,age_w+.079,a)
                if level==4:
                    self.spray(p,end,size*(.374 if self.willow else .261),self.leaf,(34 if self.willow else 38)+(i+j)%2,
                               j*gold+.487*i,age_w,age_w+.117,1,.0,.137)
                for k in range(7):
                    if level==4 and k not in (2,5,6):continue
                    if level>=2 and k in (0,4):continue
                    if level>=3 and k==1:continue
                    if level==1 and k==3:continue
                    g=self.rng(63317+j*712+i*31+k)
                    side=1. if k%2 else -1.
                    s=.211+.764*k/6
                    q=location(path,s)
                    root=age_w+.079*s
                    if (i*5+j*7)%4==2 and k in (1,2,3):continue
                    yaw=a+side*g(.617,1.441)
                    axis=dirs(yaw,g(-.29,.457) if self.willow else g(.28,.921))
                    if self.thorn:axis=axis.lerp(dirs(.0,.361),.312).normalized()
                    length=size*g(.241,.557)
                    tip=q+axis*length
                    color=self.leaf.lerp(self.light,g(.168,.937))
                    if not level:
                        sprig=branch_path(q,tip,up*length*.081,2 if self.thorn else 3,.044)
                        self.cane(sprig,.033*length,self.wood*.821,self.wood,3,root,root+.047)
                    elif level==1:
                        # Round the longer stems so their silhouettes keep a
                        # continuous outline from oblique viewing angles.
                        if k in (1,5) or (self.willow and k==4):
                            self.cane([q,tip],[.034*length,.009*length],
                                      self.wood*.851,self.wood,3,root,root+.047)
                        else:
                            self.awn([q,tip],.037*length,self.wood*.816,self.wood,root,root+.047,sweep)
                    if self.willow:
                        self.wisp(index=71*j+8*i+k,base=q,end=tip,a=yaw,size=length,green=color,w0=root)
                    else:
                        self.briar(index=71*j+8*i+k,base=q,end=tip,a=yaw,size=length,green=color,w0=root)


    def wisp(self,index,base,end,a,size,green,w0):
        level=self.level
        f=self.rng(67431+index)
        low=self.deep
        height=f(1.071,2.814)*(.644+.293*size)
        if level>=2:
            count=3
            for k in range(count):
                origin=base.lerp(end,k/(count-1))
                axis=dirs(a+k*gold,f(-1.482,-.831))
                length=height*(1.327 if k==0 else 1.021)*f(.726,1.23)
                tip=origin+axis*length
                radius=min(.647,length*.254) if level==4 else min(.418,length*.189)
                self.spray(origin,tip,radius*(.916 if level==2 else 1.),green,34+(k+index)%2,k*1.311,
                           w0,w0+.108,2 if level==2 else 1,.0,length*.091)
            self.spray(base,end+up*.169,size*.296,green,34+index%2,.19,w0,w0+.081,1)
            return
        if level==1:
            # Keep several intact drooping boughs under the closer shoots.
            for k in range(2):
                origin=base.lerp(end,k*.68)
                axis=dirs(a+gold*k,f(-1.447,-.976))
                length=height*f(.817,1.13)
                tip=origin+axis*length
                # A single broad sheet of willow lets no light through.
                # Two thinner tilted folds leave a ragged, hanging edge.
                narrow=min(.283,length*.139)
                side=1 if k==0 else -1
                self.spray(origin,tip,narrow,green,34+(k+index)%2,
                           a+gold*k,w0,w0+.107,1,.0,length*.08)
                caught=origin.lerp(tip,.214)
                target=tip+flat(a+side*1.117)*narrow*1.233-up*length*.156
                self.spray(caught,target,narrow*.663,green*.963,18+(index+k)%2,
                           a+side*.691,w0+.024,w0+.131,1,.0,length*.05)
        amount=2 if not level else 1
        for i in range(amount):
            origin=end if i==0 else base.lerp(end,.43)
            length=height if not i else height*f(.37,.824)
            curve=f(-.136,.218)
            path=[origin-up*length*t+flat(a+.134)*length*(curve*t+.089*sin(4.07*t))
                  for t in (.0,.217,.446,.684,.889,1.)]
            if not level:
                if i:self.awn(path,.016,self.wood,low,w0+.041,w0+.113,flat(a))
                else:self.cane(path,.014,self.wood,low,3,w0+.041,w0+.113)
            else:
                # At this distance each fine drooping twig is one
                # tapered strip interleaved with the remaining round ones.
                if index%17:
                    self.awn([path[0],path[2],path[-1]],.036,self.wood,low,w0+.041,w0+.113,flat(a))
                else:
                    self.cane([path[0],path[2],path[-1]],[.041,.026,.013],
                              self.wood,low,3,w0+.041,w0+.113)
            count=7 if not level else 3
            for k in range(count):
                t=(k+.27)/count
                start=location(path,t)
                d=dirs(a+gold*k,f(-1.421,-.482))
                size_leaf=min(.531,length*f(.263,.511))
                self.blade(start,d,size_leaf,size_leaf*(.206 if not level else .261),low,green,
                           f(-1.218,1.284),-size_leaf*.46,1,.221,w0+.041+.072*t,w0+.066+.071*t,
                           chart=18+k%2)
        for k in range(6 if not level else 3):
            origin=base.lerp(end,k/(5 if not level else 2))
            d=dirs(a+k*gold,f(-.113,.617))
            reach=size*f(.526,1.054)
            self.blade(origin,d,reach,reach*.267,low,green,f(-1.,1.),
                       -reach*.32,1 if level else 2,.177,w0+.021,w0+.063,chart=18+k%2)

    def briar(self,index,base,end,a,size,green,w0):
        level=self.level
        f=self.rng(99881+index)
        if not level and index%3==1:
            for k in range(4):
                origin=base.lerp(end,.22+.243*k)
                d=dirs(a+gold*k,f(-.672,.59))
                length=f(.087,.193)
                self.cane([origin,origin+d*length],[.021,.001],self.dark,'a08663',4,w0+.027,w0+.051)
                if index%7==1:
                    tip=origin+d*length*.571
                    self.pod(tip,(.021,.026,.021),self.rust*.741,'874538',5,3,.139,w0+.049,d,4)
        if index%7==0 and level>0:return
        count=(6,4,3,3,2 if index%3==0 else 3)[level]
        for k in range(count):
            t=(k+.337)/count
            p=base.lerp(end,t)
            reach=size*f(.518,.886)*(1.+.181*level)
            d=dirs(a+k*gold,f(-.428,.861)).lerp(dirs(.0,.061),.293)
            if not level:
                self.blade(p,d,reach,reach*.219,self.deep,green if k%3 else self.rust,
                           f(-1.214,1.213),-reach*.189,2,.161,w0+.047*t,w0+.076,
                           chart=30+k%2)
            else:
                tip=p+d.normalized()*reach-up*.191*reach
                self.spray(p,tip,reach*(.261 if level==1 else .296),green if k%3 else self.rust,
                           38+(k+index)%2,f(-1.214,1.213),w0+.047*t,w0+.076,
                           2 if level==2 or (level==1 and (index+k)%4==1) else 1,.091*reach)

    def grow(self):
        self.trunk()
        if self.pine:self.conifer()
        elif self.fan:self.swamp()
        else:self.shrub()
        rows,faces=self.data()
        # The authored heights, root flares and maximum spreads are also
        # used to set collision clearances. Preserve those values on every
        # tier of the same tree, including the upright spring shoots.
        height,radius={'sough':(10.32,6.819),'rimepine':(14.9,4.216),
                       'windthorn':(7.186,5.995),'reedfan':(5.799,3.404)}[self.species]
        cap=float(rows[:,1].max())
        crown=rows[:,1]>.0
        rows[crown,1]*=height/cap
        if self.pine:
            # Standing branches bend under their own weight. Needles at
            # the lowest skirt rest against the forest floor.
            needles=rows[:,11]>1.5
            rows[needles,1]=np.maximum(.038,rows[needles,1])
        d=np.linalg.norm(rows[:,(0,2)],axis=1)
        distant=d>.686*radius
        if distant.any():
            # Taper the longest horizontal sprays towards the outer tips.
            extent=float(d.max())
            lean=.686*radius
            ratio=(lean+(d[distant]-lean)*((radius-lean)/(extent-lean)))/d[distant]
            rows[distant,0]*=ratio
            rows[distant,2]*=ratio
        return rows,faces


def write():
    import json
    scene,material=archive.setup("Bloomwild • Highland and coastal trees")
    archive.sc=scene
    archive.mat=material
    if not crown_atlas.DEST.exists():crown_atlas.bake()
    leaf_atlas.preview_material(material)
    crown_atlas.preview_material(material)
    for src in ('thickets.py','titans.py','botany.py','leaf_atlas.py','crown_atlas.py'):
        bpy.data.texts.load(str(here/src))
    folder=here.parent/'Godot/art/botany'
    levels=[archive.collection(name) for name in
            ('01 • Trees','02 • Distant forest','03 • Sun silhouettes','04 • Ridgeline','05 • Skyline')]
    catalogue={}
    for j,name in enumerate((*TREES,*ECOTYPES)):
        for level,suffix in enumerate(SUFFIX):
            key=name+suffix
            tree=Grove(name,level)
            verts,indices=tree.grow()
            obj=archive.mesh_object(key,((j-1.5)*13,level*17,0),verts,indices,levels[level],section='botany')
            crown_atlas.preview_charts(obj.data,verts)
            obj['species']=tree.species
            obj['tier']=level
            obj['export_exact']=True
            export_assets.export_component(obj,folder)
            pos=verts[:,:3]
            height=float(np.max(pos[:,1]))
            radius=float(np.max(np.linalg.norm(pos[:,[0,2]],axis=1)))
            print(key,len(verts),'verts',len(indices)//3,'triangles',
                  round(radius,2),'radius',round(height,2),'height',flush=True)
            if not level and name in TREES:
                catalogue[name]={'roots':[[.0,.0,round(tree.w*1.173,3)]],'height':round(height,3),
                                 'radius':round(radius,3),'base':round(float(np.min(pos[:,1])),3)}
    dest=here.parent/'Godot/assets/catalog/stand.json'
    dest.write_text(json.dumps(catalogue,indent=2)+'\n')
    for col in levels[1:]:
        col.hide_viewport=True
        col.hide_render=True
    archive.finish('Thickets.blend',(0,0,7),(7,-61,14),(0,0,7),34.)


if __name__=='__main__':write()

