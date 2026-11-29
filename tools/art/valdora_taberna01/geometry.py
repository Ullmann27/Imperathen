import bpy, math, random, json
from mathutils import Vector
from math import sin,cos,pi
random.seed(58101)
s=bpy.context.scene
assert not list(s.objects)
s.unit_settings.system="METRIC";s.unit_settings.scale_length=1
collections={}
for name in ["01_Foundation","02_Front","03_Back","04_Left","05_Right","06_Partitions","07_Roof","08_Dining","09_Counter","10_Kitchen","11_Guest_A","12_Guest_B","13_Exterior","14_Decor","15_Lighting"]:
 c=bpy.data.collections.new(name);s.collection.children.link(c);collections[name]=c
palette={
"plaster":((.53,.39,.25),.87,0),"stone":((.29,.25,.19),.92,0),"mortar":((.17,.145,.11),.96,0),
"oak":((.23,.105,.038),.78,0),"endgrain":((.14,.066,.025),.85,0),"tile":((.38,.115,.049),.84,0),
"brick":((.33,.102,.049),.90,0),"iron":((.065,.058,.047),.57,.82),"bronze":((.35,.20,.075),.56,.74),
"clay":((.43,.17,.073),.72,0),"cream":((.58,.44,.28),.75,0),"linen":((.56,.47,.32),.92,0),
"redcloth":((.26,.051,.035),.89,0),"greencloth":((.13,.19,.09),.90,0),"pigment":((.27,.065,.037),.90,0),
"coal":((.029,.025,.02),.95,0),"bread":((.43,.24,.085),.94,0),"olive":((.15,.18,.045),.76,0),
"wax":((.56,.38,.16),.80,0),"glassdark":((.11,.22,.15),.40,0)}
mats={}
for k,(c,r,m) in palette.items():
 mat=bpy.data.materials.new("TAB_"+k);mat.use_nodes=True;mat.diffuse_color=(*c,1)
 bs=mat.node_tree.nodes.get("Principled BSDF");bs.inputs["Base Color"].default_value=(*c,1);bs.inputs["Roughness"].default_value=r;bs.inputs["Metallic"].default_value=m
 mats[k]=mat
# Batch by semantic assembly, not by entire building.
groups={}
def append_geo(col,label,mat,verts,faces,uvs=None,smooth=False):
 key=(col,label)
 g=groups.setdefault(key,{"v":[],"f":[],"m":[],"uv":[],"smooth":[]})
 off=len(g["v"]);g["v"].extend(verts)
 for i,f in enumerate(faces):
  g["f"].append(tuple(off+j for j in f));g["m"].append(mat);g["smooth"].append(smooth)
  if uvs is not None:g["uv"].append(uvs[i])
  else:
   p=[Vector(verts[j]) for j in f];n=(p[1]-p[0]).cross(p[2]-p[0]);ax=max(range(3),key=lambda j:abs(n[j]))
   uv=[(v[(ax+1)%3],v[(ax+2)%3]) for v in p];g["uv"].append(uv)
def box(col,label,mat,c,d,rot=0,grain=None):
 x,y,z=d;cx,cy,cz=c
 raw=[(-x/2,-y/2,-z/2),(x/2,-y/2,-z/2),(x/2,y/2,-z/2),(-x/2,y/2,-z/2),(-x/2,-y/2,z/2),(x/2,-y/2,z/2),(x/2,y/2,z/2),(-x/2,y/2,z/2)]
 v=[(cx+a*cos(rot)-b*sin(rot),cy+a*sin(rot)+b*cos(rot),cz+q) for a,b,q in raw]
 f=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
 # Continuous metric UVs on each planar face. Wood grain U follows longest visible dimension.
 uv=[]
 for face in f:
  p=[raw[j] for j in face];n=(Vector(p[1])-Vector(p[0])).cross(Vector(p[2])-Vector(p[0]))
  ax=max(range(3),key=lambda j:abs(n[j]));a,b=[j for j in range(3) if j!=ax]
  if grain is not None and b==grain:a,b=b,a
  elif grain is None and d[b]>d[a]:a,b=b,a
  u0=random.random()*2;v0=random.random()*2
  uv.append([(pnt[a]+u0,pnt[b]+v0) for pnt in p])
 append_geo(col,label,mat,v,f,uv)
def loft(col,label,mat,profile,at,n=24,axis="z",sx=1,sy=1):
 cx,cy,cz=at
 def mappt(a,b,z):
  return (cx+a,cy+b,cz+z) if axis=="z" else (cx+z,cy+a,cz+b)
 v=[mappt(r*sx*cos(2*pi*i/n),r*sy*sin(2*pi*i/n),z) for r,z in profile for i in range(n)]
 f=[];uv=[]
 for j in range(len(profile)-1):
  r1,z1=profile[j];r2,z2=profile[j+1]
  for i in range(n):
   k=(i+1)%n;f.append((j*n+i,j*n+k,(j+1)*n+k,(j+1)*n+i))
   u=i/n;un=(i+1)/n
   uv.append([(u,z1),(un,z1),(un,z2),(u,z2)])
 f.extend((tuple(reversed(range(n))),tuple((len(profile)-1)*n+i for i in range(n))))
 for face in f[-2:]:uv.append([(cos(2*pi*(i%n)/n)*.12+.4,sin(2*pi*(i%n)/n)*.12+.4) for i in face])
 append_geo(col,label,mat,v,f,uv,True)
def tube(col,label,mat,points,r,n=8):
 pts=[Vector(p) for p in points];v=[];f=[];uv=[]
 for j,p in enumerate(pts):
  t=(pts[min(j+1,len(pts)-1)]-pts[max(0,j-1)]).normalized()
  ref=Vector((0,0,1)) if abs(t.z)<.9 else Vector((0,1,0))
  u=t.cross(ref).normalized();w=t.cross(u).normalized()
  for i in range(n):v.append(tuple(p+r*(u*cos(2*pi*i/n)+w*sin(2*pi*i/n))))
 for j in range(len(pts)-1):
  for i in range(n):
   k=(i+1)%n;f.append((j*n+i,j*n+k,(j+1)*n+k,(j+1)*n+i))
   uv.append([(i/n,j*.05),((i+1)/n,j*.05),((i+1)/n,(j+1)*.05),(i/n,(j+1)*.05)])
 f.extend((tuple(reversed(range(n))),tuple((len(pts)-1)*n+i for i in range(n))))
 uv.extend([[(cos(2*pi*i/n)*.1,sin(2*pi*i/n)*.1) for i in range(n)]]*2)
 append_geo(col,label,mat,v,f,uv,True)
def wedge(col,label,mat,v,f):
 append_geo(col,label,mat,v,f)
def make_floor():
 box("01_Foundation","Foundation","stone",(0,0,-.17),(10.9,8.9,.34))
 box("01_Foundation","Mortar_bed","mortar",(0,0,.005),(10.3,8.1,.07))
 for j in range(15):
  y=-3.88+j*.55
  if y>3.9:break
  for i in range(20):
   x=-4.89+i*.515
   if x>4.9:break
   z=.044+random.uniform(-.002,.002)
   box("01_Foundation","Stone_floor","stone",(x,y,z),(.497,.534,.045),random.uniform(-.009,.009))
make_floor()
# Wall segments around real openings, bottom of the openings measured from floor.
def wall_x(col,y,x0,x1,openings):
 cur=x0
 for a,b,z0,z1 in sorted(openings):
  if a>cur:box(col,"Wall_plaster","plaster",((cur+a)/2,y,1.58),(a-cur,.34,3.0))
  if z0>.08:box(col,"Wall_plaster","plaster",((a+b)/2,y,(z0+.08)/2),(b-a,.34,z0-.08))
  if z1<3.08:box(col,"Wall_plaster","plaster",((a+b)/2,y,(z1+3.08)/2),(b-a,.34,3.08-z1))
  cur=b
 if cur<x1:box(col,"Wall_plaster","plaster",((cur+x1)/2,y,1.58),(x1-cur,.34,3.0))
 for a,b,z0,z1 in openings:
  for x in (a-.045,b+.045):
   box(col,"Door_window_reveals","oak",(x,y,(z0+z1)/2),(.09,.40,z1-z0+.04),grain=2)
  box(col,"Door_window_reveals","oak",((a+b)/2,y,z1+.045),(b-a+.18,.40,.09),grain=0)
  if z0>.10:box(col,"Sills","stone",((a+b)/2,y,z0-.04),(b-a+.13,.53,.08))
def wall_y(col,x,y0,y1,openings):
 cur=y0
 for a,b,z0,z1 in sorted(openings):
  if a>cur:box(col,"Wall_plaster","plaster",(x,(cur+a)/2,1.58),(.34,a-cur,3.0))
  if z0>.08:box(col,"Wall_plaster","plaster",(x,(a+b)/2,(z0+.08)/2),(.34,b-a,z0-.08))
  if z1<3.08:box(col,"Wall_plaster","plaster",(x,(a+b)/2,(z1+3.08)/2),(.34,b-a,3.08-z1))
  cur=b
 if cur<y1:box(col,"Wall_plaster","plaster",(x,(cur+y1)/2,1.58),(.34,y1-cur,3.0))
 for a,b,z0,z1 in openings:
  for y in (a-.045,b+.045):box(col,"Window_frames","oak",(x,y,(z0+z1)/2),(.40,.09,z1-z0+.04),grain=2)
  box(col,"Window_frames","oak",(x,(a+b)/2,z1+.045),(.40,b-a+.18,.09))
  if z0>.10:box(col,"Sills","stone",(x,(a+b)/2,z0-.04),(.53,b-a+.13,.08))
front=[(-3.85,-2.35,1.15,2.38),(-.78,.78,.08,2.38),(2.35,3.85,1.15,2.38)]
wall_x("02_Front",-4.2,-5.35,5.35,front)
wall_x("03_Back",4.2,-5.35,5.35,[(-4.2,-3.15,.08,2.23),(-.65,.45,1.25,2.20),(2.85,3.95,1.25,2.20)])
wall_y("04_Left",-5.2,-4.03,4.03,[(-2.2,-1.15,1.23,2.28),(2.2,3.2,1.38,2.22)])
wall_y("05_Right",5.2,-4.03,4.03,[(-2.2,-1.15,1.23,2.28),(2.2,3.2,1.38,2.22)])
# Separate structural partitions; three doors from the public dining hall.
wall_x("06_Partitions",1.24,-5.02,5.02,[(-3.5,-2.40,.08,2.19),(-.62,.50,.08,2.19),(2.78,3.85,.08,2.19)])
for x in (-1.71,1.69):box("06_Partitions","Room_dividers","plaster",(x,2.71,1.58),(.22,2.59,3.0))
# Stone lower courses on exterior walls only, with clearance at doors.
# The bottom course reaches foundation Z=0; no 81 mm floating black slit.
for col,y,intervals in [("02_Front",-4.385,[(-5.3,-.82),(.82,5.3)]),("03_Back",4.385,[(-5.3,-4.24),(-3.11,5.3)])]:
 for a,b in intervals:
  for j in range(3):
   start=a
   while start<b-.06:
    w=min(random.uniform(.23,.48),b-start)
    box(col,"Weathered_base_masonry","stone",(start+w/2,y,.16+j*.17-(.0405 if j==0 else 0)),(w-.013,.09,.239 if j==0 else .158))
    start+=w
for col,x in [("04_Left",-5.385),("05_Right",5.385)]:
 for j in range(3):
  start=-4.03
  while start<3.98:
   w=min(random.uniform(.24,.48),4.03-start)
   box(col,"Weathered_base_masonry","stone",(x,start+w/2,.16+j*.17-(.0405 if j==0 else 0)),(.09,w-.012,.239 if j==0 else .158));start+=w
# Pigment bands on interior walls; bounded away from door openings.
for x0,x1 in [(-5.0,-3.54),(-2.36,-.66),(.54,2.74),(3.89,5.0)]:
 for z in (.69,2.65):
  box("06_Partitions","Red_ochre_fresco_band","pigment",((x0+x1)/2,1.059,z),(x1-x0,.008,.075))
# Front window shutters fixed open on adjacent walls; doorway unobstructed.
for a,b in [(-3.85,-2.35),(2.35,3.85)]:
 for x,sign in [(a-.31,-1),(b+.31,1)]:
  for k in range(4):box("02_Front","Open_shutters","oak",(x+(k-1.5)*.136,-4.43,1.77),(.132,.043,1.12),grain=2)
  for z in (1.36,2.17):box("02_Front","Shutter_braces","endgrain",(x,-4.46,z),(.55,.048,.077))
  for z in (1.37,2.17):box("02_Front","Shutter_hardware","iron",(x-sign*.23,-4.494,z),(.09,.022,.035))
# Roof: timber frame, separate gable ends and ceramic tegula roof slopes.
for x in (-4.65,-3.1,-1.55,0,1.55,3.1,4.65):
 for sign in (-1,1):
  a=Vector((x,0,4.77));b=Vector((x,sign*4.68,3.12))
  # beam oriented in YZ plane
  mid=(a+b)*.5;dy=b.y-a.y;dz=b.z-a.z;length=math.hypot(dy,dz)
  v=[(-.085,-.075),(.085,-.075),(.085,.075),(-.085,.075)]
  axis=(b-a).normalized();perp=Vector((0,-axis.z,axis.y))
  vs=[tuple(p+Vector((u,0,0))+perp*w) for p in (a,b) for u,w in v]
  wedge("07_Roof","Rafters","oak",vs,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
 box("07_Roof","Tie_beams","oak",(x,0,3.15),(.18,8.7,.20))
box("07_Roof","Ridge_beam","oak",(0,0,4.66),(11.1,.20,.22))
for sign in (-1,1):
 # Triangular gables, each 0.30 m thick.
 x=sign*5.2;a=x-.15;b=x+.15
 v=[(a,-4.2,3.08),(a,4.2,3.08),(a,0,4.68),(b,-4.2,3.08),(b,4.2,3.08),(b,0,4.68)]
 wedge("07_Roof","Gable_plaster","plaster",v,[(2,1,0),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)])
 for side in (-1,1):
  # Roof underlay without gaps.
  ya,yb=0,side*4.72;za,zb=4.83,3.14
  if sign==-1:
   v=[(-5.65,ya,za), (5.65,ya,za),(5.65,yb,zb),(-5.65,yb,zb),(-5.65,ya,za-.06),(5.65,ya,za-.06),(5.65,yb,zb-.06),(-5.65,yb,zb-.06)]
   wedge("07_Roof","Roof_underlay","oak",v,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
for side in (-1,1):
 for j in range(12):
  y0=j*.394;y1=min(4.72,y0+.43)
  for i in range(28):
   x0=-5.60+i*.40;x1=x0+.385
   def p(x,y,raise_z=0):return (x,side*y,4.86-y*1.69/4.72+raise_z)
   v=[p(x0,y0),p(x1,y0),p(x1,y1),p(x0,y1),p(x0,y0,-.035),p(x1,y0,-.035),p(x1,y1,-.035),p(x0,y1,-.035)]
   wedge("07_Roof","Tegulae","tile",v,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
   # Raised imbrex cover seam with arched cross section.
   xx=x0+.392
   vs=[p(xx+.052*cos(pi*k/6),y,.042+.052*sin(pi*k/6)) for y in (y0,y1) for k in range(7)]
   fs=[(k,k+1,7+k+1,7+k) for k in range(6)]
   wedge("07_Roof","Imbrices","tile",vs,fs)
# Ridge covers.
for i in range(28):
 x=-5.6+i*.4
 vs=[(xx,.11*cos(pi*k/8),4.88+.09*sin(pi*k/8)) for xx in (x,x+.42) for k in range(9)]
 wedge("07_Roof","Ridge_tiles","tile",vs,[(k,k+1,9+k+1,9+k) for k in range(8)])
# Dining furniture: carved, lathed legs with profiled collars and decorative apron medallions.
def table(col,label,x,y,z=.08,length=1.36,width=.78):
 for i in range(5):box(col,label,"oak",(x,y+(i-2)*width/5,z+.75),(length,width/5-.004,.068),grain=0)
 for xx in (-length/2+.11,length/2-.11):
  for yy in (-width/2+.09,width/2-.09):
   profile=[(.045,0),(.055,.014),(.055,.062),(.041,.08),(.043,.13),(.029,.17),(.037,.24),(.028,.37),(.042,.49),(.053,.56),(.046,.64),(.049,.715)]
   loft(col,label,"oak",profile,(x+xx,y+yy,z),16)
 for yy in (-width/2+.08,width/2-.08):
  box(col,label,"endgrain",(x,y+yy,z+.64),(length-.14,.052,.13),grain=0)
  # Small relief rosettes fixed to the front of the apron.
  for xx in (-.38,0,.38):
   face_y=y+yy+(-.032 if yy<0 else .032)
   for k in range(8):
    a=2*pi*k/8
    box(col,label+"_carving","oak",(x+xx+.024*cos(a),face_y,z+.64+.024*sin(a)),(.022,.014,.026),grain=2)
 for xx in (-length/2+.11,length/2-.11):box(col,label,"oak",(x+xx,y,z+.25),(.05,width-.12,.07))
 return z+.784
def bench(col,label,x,y,z=.08,length=1.4):
 for j in range(2):box(col,label,"oak",(x,y+(j-.5)*.17,z+.43),(length,.165,.062),grain=0)
 for xx in (-length/2+.13,length/2-.13):
  for yy in (-.11,.11):box(col,label,"oak",(x+xx,y+yy,z+.20),(.069,.07,.40),grain=2)
 box(col,label,"endgrain",(x,y,z+.18),(length-.15,.065,.074),grain=0)
def bowl(col,label,x,y,z,r=.10):
 loft(col,label,"clay",[(r*.44,0),(r*.55,.008),(r*.82,.026),(r,.067),(r,.076),(r*.90,.077),(r*.77,.037),(r*.40,.013)],(x,y,z),24)
def cup(col,label,x,y,z,r=.052):
 loft(col,label,"cream",[(r*.68,0),(r*.81,.012),(r*.91,.06),(r,.105),(r,.111),(r*.79,.111),(r*.76,.096),(r*.60,.022)],(x,y,z),20)
 pts=[(x+r+.035*sin(pi*i/12),y,z+.035+.060*i/12) for i in range(13)]
 tube(col,label,"cream",pts,.006,8)
def jug(col,label,x,y,z,size=1,mat="clay"):
 profile=[(.075,0),(.092,.012),(.136,.082),(.141,.16),(.119,.23),(.070,.272),(.045,.30),(.052,.325),(.063,.333),(.055,.345),(.038,.343),(.034,.32),(.036,.295)]
 loft(col,label,mat,[(r*size,h*size) for r,h in profile],(x,y,z),28)
 pts=[(x+size*(.055+.103*sin(pi*i/16)),y,z+size*(.13+.176*i/16)) for i in range(17)]
 tube(col,label,mat,pts,.014*size,9)
 # Thin contrasting ceramic bands on the vessel shoulder.
 for h,r in ((.233,.116),(.25,.095)):
  loft(col,label+"_painted_band","pigment",[(r*size,h*size),(r*size,(h+.009)*size)],(x,y,z),28)
def bread(col,label,x,y,z,scale=1):
 loft(col,label,"bread",[(.075*scale,0),(.11*scale,.012),(.12*scale,.05),(.083*scale,.085),(.012*scale,.095)],(x,y,z),20)
 for k in range(4):
  xx=x+(k-1.5)*.041*scale
  box(col,label,"endgrain",(xx,y,z+.084*scale),(.009*scale,.091*scale,.006*scale),.38)
def statuette(col,label,x,y,z,kind=0):
 # Small domestic votive figure: profiled base, draped body, arms and head.
 loft(col,label,"bronze",[(.047,0),(.052,.007),(.052,.018),(.039,.023),(.035,.035)],(x,y,z),24)
 loft(col,label,"bronze",[(.030,.035),(.028,.067),(.025,.104),(.034,.145),(.027,.178),(.017,.187)],(x,y,z),24,sx=.91,sy=.72)
 for i in range(7):
  a=2*pi*i/7
  tube(col,label,"bronze",[(x+.030*cos(a),y+.023*sin(a),z+.04),(x+.025*cos(a+.18),y+.019*sin(a+.18),z+.09),(x+.028*cos(a),y+.021*sin(a),z+.145)],.0035,6)
 loft(col,label,"bronze",[(.009,.178),(.014,.19),(.018,.203),(.017,.222),(.011,.231),(.003,.234)],(x,y,z),20)
 for side in (-1,1):
  tube(col,label,"bronze",[(x+side*.025,y,z+.16),(x+side*.041,y-.007,z+.126),(x+side*.031,y-.018,z+.105)],.008,8)
for i,(x,y) in enumerate([(-2.65,-2.70),(2.77,-2.70),(2.77,-.56)]):
 col="08_Dining";label="Table_%02d"%i
 top=table(col,label,x,y)
 for sign in (-1,1):bench(col,"Bench_%02d_%d"%(i,sign),x,y+sign*.82)
 bowl(col,label+"_dishes",x-.33,y+.09,top);cup(col,label+"_dishes",x+.39,y-.13,top)
 jug(col,label+"_jug",x+.21,y+.18,top,.79)
 bread(col,label+"_food",x-.34,y-.15,top,.79)
 for q in range(6):
  a=q*2.399
  loft(col,label+"_olives","olive",[(.012,0),(.018,.012),(.011,.022)],(x-.33+.05*cos(a),y+.09+.045*sin(a),top+.018),10)
 if i==0:statuette(col,"Table_votive_bronze",x-.05,y+.22,top)
# Counter with paneled front, recessed storage, stone and timber top.
col="09_Counter"
for y in (-1.02,-.31,.40):
 box(col,"Counter_panels","oak",(-4.05,y,.52),(.70,.68,.88),grain=2)
 for k in range(3):box(col,"Counter_recessed_insets","endgrain",(-3.68,y+(k-1)*.20,.52),(.025,.168,.63),grain=2)
box(col,"Counter_top","oak",(-4.05,-.31,.995),(.91,2.18,.083),grain=1)
box(col,"Counter_footrail","endgrain",(-3.62,-.31,.22),(.13,2.05,.08))
for i,y in enumerate((-1.03,-.36,.40)):
 jug(col,"Wine_service", -4.10,y,1.038,1.02 if i==1 else .82)
 cup(col,"Wine_service",-3.87,y+.12,1.038)
statuette(col,"Counter_lar", -4.30,-.70,1.038)
def shelf(col,label,x,y,z,width=.90,depth=.34):
 for xx in (-width/2+.045,width/2-.045):
  box(col,label,"oak",(x+xx,y,z+.76),(.075,depth,1.52),grain=2)
 for level in (.14,.58,1.00,1.45):box(col,label,"oak",(x,y,z+level),(width,depth,.052),grain=0)
def barrel(col,label,x,y,z,size=1):
 profile=[(.175,0),(.187,.018),(.218,.16),(.231,.34),(.215,.51),(.185,.65),(.175,.665)]
 loft(col,label,"oak",[(r*size,h*size) for r,h in profile],(x,y,z),32)
 for h,r in ((.07,.197),(.245,.224),(.445,.222),(.594,.198)):
  loft(col,label,"iron",[(r*size,(h-.015)*size),((r+.005)*size,(h-.015)*size),((r+.005)*size,(h+.015)*size),(r*size,(h+.015)*size)],(x,y,z),32)
# Storage behind counter on clear wall, away from kitchen doorway.
shelf(col,"Service_shelf",-4.61,.91,.08,.72,.28)
for z in (.246,.686,1.106,1.556):
 for i in range(2):cup(col,"Stored_cups",-4.79+i*.31,.91,z)
for y in (-2.70,-2.10):barrel(col,"Wine_barrels",-4.55,y,.08,.86)
# Kitchen.
col="10_Kitchen"
box(col,"Hearth_base","stone",(-4.28,3.48,.39),(1.23,.99,.62))
box(col,"Hearth_worktop","stone",(-4.28,3.48,.735),(1.31,1.07,.13))
box(col,"Hearth_back","brick",(-4.28,3.91,.99),(1.17,.18,.47))
for x in (-4.81,-3.75):box(col,"Hearth_side","brick",(x,3.48,.93),(.18,.79,.27))
for j in range(4):
 for i in range(5):
  x=-4.67+i*.19+random.uniform(-.025,.025);y=3.19+j*.15
  loft(col,"Charcoal_bed","coal",[(.056,0),(.063,.022),(.041,.052),(.015,.071)],(x,y,.80),7)
loft(col,"Cooking_cauldrons","iron",[(.14,0),(.21,.02),(.25,.12),(.23,.25),(.22,.27),(.20,.27),(.21,.24),(.22,.11),(.14,.02)],(-4.28,3.47,.86),32)
for xx in (-.245,.245):
 tube(col,"Cauldron_handles","iron",[(-4.28+xx*(1+.18*sin(pi*i/12)),3.47,.98+.11*i/12) for i in range(13)],.013,8)
# Preparation surface and ingredients.
top=table(col,"Preparation_table",-2.48,2.52,length=1.0,width=.62)
bowl(col,"Kitchen_pottery",-2.73,2.53,top,.13);jug(col,"Kitchen_pottery",-2.24,2.65,top,.74)
bread(col,"Bread_dough",-2.30,2.29,top,.9)
shelf(col,"Kitchen_storage",-2.37,3.77,.08,1.12,.34)
for z in (.246,.686,1.106,1.556):
 jug(col,"Stored_jars",-2.60,3.77,z,.63)
 bowl(col,"Stored_bowls",-2.19,3.77,z,.11)
barrel(col,"Kitchen_water_barrel",-4.75,1.93,.08,.79)
# Guest rooms: bed frame, woven mattress with draped blanket, pillow, chest and bedside lamp.
def bed(col,label,x,y):
 z=.08
 for xx in (-.48,.48):
  for yy in (-.91,.91):box(col,label,"oak",(x+xx,y+yy,z+.31),(.10,.10,.62),grain=2)
 for xx in (-.48,.48):box(col,label,"oak",(x+xx,y,z+.36),(.09,1.94,.17),grain=1)
 for yy in (-.91,.91):box(col,label,"oak",(x,y+yy,z+.36),(1.04,.09,.17),grain=0)
 for j in range(10):box(col,label,"endgrain",(x,y+(j-4.5)*.18,z+.43),(.91,.12,.038))
 box(col,label,"linen",(x,y,z+.52),(.94,1.81,.145))
 box(col,label,"linen",(x,y+.64,z+.655),(.78,.32,.115))
 # Draped cover: grid with small longitudinal folds, over mattress sides.
 v=[];f=[]
 for j in range(17):
  yy=-.87+j*.074
  for i in range(17):
   xx=-.54+i*.0675;droop=max(0,abs(xx)-.44)*.94
   zz=.605-droop+.007*sin(xx*62+yy*6)+.006*sin(yy*19)
   v.append((x+xx,y+yy,z+zz))
 for j in range(16):
  for i in range(16):
   k=j*17+i;f.append((k,k+1,k+18,k+17))
 append_geo(col,label+"_woven_blanket","redcloth" if col=="11_Guest_A" else "greencloth",v,f,[[ (v[k][0]-x,v[k][1]-y) for k in face] for face in f],True)
def chest(col,label,x,y,z=.08):
 box(col,label,"oak",(x,y,z+.235),(.62,.39,.42))
 for i in range(4):box(col,label,"oak",(x,y+(i-1.5)*.10,z+.46),(.66,.096,.065))
 for xx in (-.24,.24):
  box(col,label,"iron",(x+xx,y-.203,z+.25),(.037,.022,.40))
  box(col,label,"iron",(x+xx,y,z+.503),(.037,.42,.019))
 box(col,label,"bronze",(x,y-.208,z+.32),(.087,.025,.085))
for col,x in [("11_Guest_A",-.82),("12_Guest_B",2.63)]:
 bed(col,"Bed",x,2.95)
 chest(col,"Travel_chest",x+1.15,3.60)
 bench(col,"Guest_seat",x+1.18,2.35,length=.62)
 box(col,"Bedside_shelf","oak",(x+1.12,3.06,.77),(.58,.42,.075))
 for xx in (-.20,.20):box(col,"Bedside_shelf","oak",(x+1.12+xx,3.06,.38),(.07,.07,.73))
 bowl(col,"Personal_bowl",x+1.12,3.06,.808,.08);cup(col,"Guest_cup",x+1.30,2.98,.808)
# Wall-mounted shrine with votive figure; miniature decorative objects give scale.
col="14_Decor"
box(col,"Lararium_shelf","oak",(1.38,1.00,1.45),(.55,.33,.06))
for xx in (1.18,1.58):
 box(col,"Lararium_frame","oak",(xx,1.06,1.76),(.065,.17,.55),grain=2)
box(col,"Lararium_pediment","oak",(1.38,1.06,2.055),(.57,.20,.09))
statuette(col,"Lararium_votive_figure",1.38,.93,1.48)
bowl(col,"Offering_bowl",1.22,.91,1.48,.055)
# Exterior threshold, timber awning and painted tavern emblem.
box("13_Exterior","Threshold","stone",(0,-4.38,.075),(1.62,.62,.15))
for xx in (-2.05,2.05):
 box("13_Exterior","Porch_posts","oak",(xx,-5.11,1.33),(.15,.15,2.66),grain=2)
 box("13_Exterior","Post_stone_base","stone",(xx,-5.11,.11),(.27,.27,.22))
box("13_Exterior","Porch_header","oak",(0,-5.11,2.60),(4.33,.16,.22),grain=0)
# Sloped little roof with ceramic overlap.
for i in range(11):
 x=-2.15+i*.39
 v=[(x,-4.35,2.94),(x+.38,-4.35,2.94),(x+.38,-5.35,2.70),(x,-5.35,2.70),(x,-4.35,2.90),(x+.38,-4.35,2.90),(x+.38,-5.35,2.66),(x,-5.35,2.66)]
 wedge("13_Exterior","Porch_tiles","tile",v,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
box("13_Exterior","Hanging_sign","oak",(1.62,-4.64,2.47),(.54,.075,.36),grain=0)
# Emblem: an amphora silhouette in contrasting ceramic, no modern lettering.
loft("13_Exterior","Sign_emblem","bronze",[(.038,0),(.054,.025),(.074,.10),(.061,.155),(.032,.19),(.041,.22)],(1.62,-4.70,2.35),20,sy=.12)
for side in (-1,1):
 tube("13_Exterior","Sign_emblem","bronze",[(1.62+side*(.04+.045*sin(pi*i/10)),-4.70,2.43+.115*i/10) for i in range(11)],.008,6)
for x in (1.40,1.84):tube("13_Exterior","Sign_hangers","iron",[(x,-4.64,2.64),(x,-4.56,2.82)],.009,8)
# Build individual editable assembly meshes, with packed UVs.
for (col,label),g in groups.items():
 me=bpy.data.meshes.new("TAB_"+label+"_mesh");me.from_pydata(g["v"],[],g["f"]);me.update()
 ob=bpy.data.objects.new("TAB_"+label,me);collections[col].objects.link(ob)
 used=list(dict.fromkeys(g["m"]))
 for ma in used:me.materials.append(mats[ma])
 uv=me.uv_layers.new(name="UVMap")
 for j,p in enumerate(me.polygons):
  p.material_index=used.index(g["m"][j]);p.use_smooth=g["smooth"][j]
  for li,coord in zip(p.loop_indices,g["uv"][j]):uv.data[li].uv=coord
 # Origin to bottom centre, preserving world coordinates and UVs.
 mn=Vector(tuple(min(v.co[i] for v in me.vertices) for i in range(3)))
 mx=Vector(tuple(max(v.co[i] for v in me.vertices) for i in range(3)))
 pivot=Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))
 for v in me.vertices:v.co-=pivot
 ob.location=pivot;ob["assembly"]=label;ob["building_id"]="valdora_taberna_01";me.update()
 # Preserve furniture-to-content offsets while resting feet on the actual
 # highest authored paving elevation (0.0685 m instead of floating at 0.08 m).
 if col in {"08_Dining","09_Counter","10_Kitchen","11_Guest_A","12_Guest_B"}:
  ob.location.z-=.0115
  ob["floor_contact_revision"]="paving_contact_v1"
 # Actual CharacterCore capsule traversal found that the historical placement
 # blocked the back kitchen door although the structural-only rays were clear.
 # Move the entire hearth, cookware and charcoal together, keeping local pivots,
 # UVs and assembly identity intact and a walkable corridor behind the hearth.
 if col=="10_Kitchen" and label in {"Hearth_base","Hearth_worktop","Hearth_back","Hearth_side","Charcoal_bed","Cooking_cauldrons","Cauldron_handles"}:
  ob.location.y-=.65
  ob["placement_revision"]="rear_kitchen_access_v1"
# Camera and light rig.
world=bpy.data.worlds.new("Taberna warm daylight");world.use_nodes=True;world.node_tree.nodes["Background"].inputs[0].default_value=(.35,.42,.50,1);world.node_tree.nodes["Background"].inputs[1].default_value=.32;s.world=world
def camera(name,at,target,lens=45,ortho=None):
 d=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,d);collections["15_Lighting"].objects.link(o);o.location=at;o.rotation_euler=(Vector(target)-o.location).to_track_quat("-Z","Y").to_euler();d.lens=lens
 if ortho:d.type="ORTHO";d.ortho_scale=ortho
 return o
s.camera=camera("CAM_Exterior",(15,-18,11),(0,-.25,2.0),ortho=17.8)
camera("CAM_Cutaway",(12,-15,14),(0,0,1.15),ortho=15.8)
camera("CAM_Gaststube",(0,-3.83,1.72),(-1.0,.38,1.10),lens=24)
def light(name,typ,at,energy,color,target=None,radius=.8):
 d=bpy.data.lights.new(name,typ);d.energy=energy;d.color=color
 if typ=="POINT":d.shadow_soft_size=radius
 if typ=="SUN":d.angle=.10
 o=bpy.data.objects.new(name,d);collections["15_Lighting"].objects.link(o);o.location=at
 if target:o.rotation_euler=(Vector(target)-o.location).to_track_quat("-Z","Y").to_euler()
light("LGT_Sun","SUN",(-6,-8,10),2.3,(1,.84,.66),(0,0,0))
light("LGT_Sky_fill","POINT",(2,-7,7),1100,(.72,.83,1),radius=2)
light("LGT_Hall_fill","POINT",(0,-1.5,2.75),140,(1,.82,.59),radius=1.2)
light("LGT_Kitchen_fill","POINT",(-3.5,3.0,2.65),105,(1,.66,.37),radius=.6)
# Rendering is owned by the version-checked reproduction wrapper.
render_stage(s, "blockout")
stats={}
for c in collections.values():
 objs=[o for o in c.objects if o.type=="MESH"]
 for o in objs:o.data.calc_loop_triangles()
 stats[c.name]={"assemblies":len(objs),"triangles":sum(len(o.data.loop_triangles) for o in objs)}
textblock=bpy.data.texts.new("IMPERATHEN_TABERNA01_SOURCE.py");textblock.write(SOURCE);textblock.use_fake_user=True
result={"building_id":"valdora_taberna_01","floor_plan_m":[10.7,8.7],"entry_clear_width_m":1.56,"room_doors_clear_width_m":[1.10,1.12,1.07],"static_assemblies":sum(v["assemblies"] for v in stats.values()),"triangles":sum(v["triangles"] for v in stats.values()),"collections":stats,"rooms":["dining","counter","kitchen","guest_a","guest_b"],"materials":len(mats),"texture_status":"flat material blockout; texture phase separate","runtime_acceptance":"NOT_PERFORMED","layout_adjustments":[{"id":"rear_kitchen_access_v1","affected":"complete hearth assembly","blender_translation_m":[0,-.65,0],"reason":"real CharacterCore capsule route blocked by original hearth"},{"id":"foundation_contact_v1","affected":"lowest exterior masonry course","reason":"extend existing stones to Z=0 to close observed 81 mm gap"},{"id":"paving_contact_v1","affected":"complete indoor furniture groups and contents","blender_translation_m":[0,0,-.0115],"reason":"rest authored furniture on the highest actual paving surface"}]}
