"""Original editable pixel art source; no generated AI imagery. Python stdlib only."""
import json, math, struct, zlib, wave, colorsys
from pathlib import Path
from chaos_enemies import NAMES as CHAOS_NAMES, silhouette as chaos_enemy_grid, color as chaos_enemy_color
ROOT=Path(__file__).resolve().parents[1]
PALETTES=[[(0,0,0,0),(235,245,232,255)],[(0,0,0,0),(235,245,232,255),(76,226,208,255),(244,159,87,255)]]
PALETTES.append([(0,0,0,0),(12,18,36,255),(34,49,78,255),(65,101,133,255),(126,175,199,255),(232,245,241,255),(73,223,229,255),(22,132,159,255),(158,115,221,255),(77,60,126,255),(245,174,82,255),(210,97,61,255),(236,91,112,255),(160,49,83,255),(247,219,117,255),(24,35,57,255)])
PALETTES.append([(0,0,0,0),(11,16,32,255),(25,36,59,255),(48,66,93,255),(83,110,137,255),(158,195,209,255),(239,251,246,255),(117,244,192,255),(53,182,158,255),(25,92,102,255),(183,154,247,255),(121,91,186,255),(68,57,94,255),(255,189,114,255),(230,128,78,255),(164,72,66,255),(255,125,140,255),(182,75,106,255),(239,219,151,255),(71,97,131,255),(37,56,75,255),(23,40,58,255),(16,32,48,255),(212,247,229,255),(186,208,239,255),(102,139,194,255),(54,83,131,255),(241,166,208,255),(145,75,137,255),(103,66,87,255),(148,164,186,255),(41,51,69,255)])
PATTERNS={
'player':['.......##.......','......####......','......####......','.....######.....','.....######.....','..#..######..#..','..############..','.##############.','.#####.##.#####.','..####.##.####..','...###....###...','....##....##....'],
'guardian':['....########....','..############..','.###........###.','###..######..###','###.########.###','###.##....##.###','###.##....##.###','###.########.###','###..######..###','.###........###.','..############..','....########....'],
'splitter':['...####..####...','..#####..#####..','.######..######.','#######..#######','#######..#######','.######..######.','..#####..#####..','...####..####...','....###..###....','.....##..##.....'],
'fragment':['................','................','......####......','.....######.....','....########....','.....######.....','......####......'],
'lancer':['..##...##...##..','..###..##..###..','...##########...','....########....','.....######.....','......####......','......####......','.......##.......','.......##.......','.......##.......','.......##.......','.......##.......'],
'weapon':['.......##.......','.......##.......','.......##.......','.......##.......','.......##.......'],
'engine':['................','................','................','................','................','................','................','................','................','................','......#..#......','......#..#......','......#..#......'],
'bullet':['.......##.......','.......##.......','.......##.......','.......##.......'],
}
# Preserve family order and publish editable canonical silhouettes with the source.
for index, name in enumerate(CHAOS_NAMES, 1):
 items=list(PATTERNS.items())
 points=chaos_enemy_grid(name,0,0)
 items.insert(index,(name,[''.join('#' if (x,y) in points else '.' for x in range(32)) for y in range(32)]))
 PATTERNS=dict(items)
def mother_pixels(frame):
 """Native 96-pixel carrier silhouette with empty core and twin launch bays."""
 grid=set()
 for y in range(21,77):
  for x in range(10,86):
   dx=abs(x-47.5)
   body=(dx<17 and 24<=y<=66) or (dx<36 and 31+dx*.22<=y<=65-dx*.2) or (22<dx<34 and 48<=y<=72)
   if not body:continue
   if (x-48)**2+(y-52)**2<12**2:continue
   if 23<dx<31 and 52<y<66:continue
   if y in (34,35) and 19<dx<32:continue
   if 14<dx<19 and y>55:continue
   grid.add((x,y))
 for side in (-1,1):
  for y in range(23-frame,40):
   for x in range(3):grid.add((48+side*25+x,y))
 return grid
def warden_pixels(frame):
 """Faceted diamond hull, four crystal fins and an empty central core."""
 grid=set()
 for y in range(6,90):
  for x in range(6,90):
   dx=abs(x-48);dy=abs(y-48);dist=dx+dy
   body=(16<=dist<=36) or (dx<5 and 32<dy<43) or (dy<5 and 32<dx<43)
   if not body:continue
   if 22<dist<26 and min(dx,dy)>4:continue
   if dx==dy and dist>28 and frame==1:continue
   grid.add((x,y))
 return grid
def colossus_pixels(frame):
 """Salvaged central armor and shoulder frame; live pods are drawn separately."""
 grid=set()
 for y in range(20,79):
  for x in range(8,89):
   dx=abs(x-48)
   body=(dx<16 and 24<=y<=77) or (dx<25 and 26<=y<=36) or (34<=y<=42)
   if not body:continue
   if abs(x-48)<11 and abs(y-52)<12:continue
   if y in (28,29,69,70) and dx<9:continue
   if y==37 and 23<dx<34:continue
   if frame and y==76 and dx<5:continue
   grid.add((x,y))
 return grid
def chaos_pixels(frame):
 """Circular reactor with three radial spokes, segmented rings and empty core."""
 grid=set()
 for y in range(5,91):
  for x in range(5,91):
   dx=x-48;dy=y-48;dist=math.hypot(dx,dy);angle=math.atan2(dy,dx)
   ring=27<=dist<=34 and int((angle+math.pi)*12/math.pi)%4!=frame
   spokes=14<=dist<=41 and abs(math.sin(3*angle))<0.15
   inner=12<=dist<=16
   if ring or spokes or inner:grid.add((x,y))
 return grid
def png(path,w,h,pixels):
 def chunk(t,d):return struct.pack('!I',len(d))+t+d+struct.pack('!I',zlib.crc32(t+d)&0xffffffff)
 raw=b''.join(b'\0'+bytes(sum(pixels[y*w:(y+1)*w],())) for y in range(h))
 path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('!2I5B',w,h,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b''))

def arcade_grid(name,frame,grid,size):
 """Additional silhouette detail on the same grid and stable collision centers."""
 grid=set(grid)
 if size==96:
  # Native plates, carrier nacelles, crystal tips and reactor fins.
  for side in (-1,1):
   if name=='swarm_mother':
    for y in range(38,70):
     for x in range(35,39):grid.add((48+side*x,y))
   elif name=='prism_warden':
    for t in range(7):
     for w in range(-2,3):grid.add((48+side*(34+t),48+w));grid.add((48+w,48+side*(34+t)))
    for other in (-1,1):
     for t in range(4):
      for w in range(-1,2):grid.add((48+side*(20+t)+w,48+other*(20+t)))
   elif name=='scrap_colossus':
    for x in range(20,34):
     for y in range(23,29):grid.add((48+side*x,y))
   else:
    for t in range(5):
     for w in range(-2,3):grid.add((48+side*(35+t),48+w))
 elif name in PATTERNS and name not in ['weapon','engine','bullet','fragment']:
  # Bordered winglets and inset hull shapes, not a recolor of the first era.
  for side in (-1,1):
   for t in range(5):
    x=16+side*(8+t)
    y=(16+t//2 if name in ['player','drone'] else 10+t if name in ['diver','lancer'] else 14+t//2)
    for dy in range(3):grid.add((x,y+dy))
  if name=='player':
   for y in range(8,22):
    for x in range(13,19):grid.add((x,y))
  if name=='guardian':
   for x in range(10,23):grid.add((x,7));grid.add((x,21))
 elif name=='engine':
  for x in [11,12,19,20]:
   for y in range(20,27-frame*2):grid.add((x,y))
 elif name=='weapon':
  for y in range(5,16):
   for x in [14,15,16,17]:grid.add((x,y))
 elif name=='bullet':
  grid={(x,y) for y in range(7,17) for x in range(14,18) if y not in (7,16) or x in (15,16)}
 else:
  # Segmented rings and sparks distinguish portal, pulse and impact families.
  if name in ['portal','pulse']:
   for y in range(3,29):
    for x in range(3,29):
     r=math.hypot(x-15.5,y-15.5)
     if abs(r-(8+frame))<.7 and (x+y)%4: grid.add((x,y))
  if name=='explosion':
   for t in range(8):
    a=t*math.pi/4
    for r in range(4,12-frame*2):grid.add((round(16+math.cos(a)*r),round(16+math.sin(a)*r)))
 return {(x,y) for x,y in grid if 0<x<size-1 and 0<y<size-1}

def upgrade_grid(family,tier,frame,base):
 """Each tier includes earlier detail; three layers compose independently."""
 grid=set(base)
 for side in (-1,1):
  if family=='player':
   for x in range(10,13):
    for y in range(17,24):grid.add((16+side*(x-4),y))
   if tier>=2:
    for x in range(5,11):grid.add((16+side*x,14));grid.add((16+side*x,15))
   if tier>=3:
    for t in range(6):grid.add((16+side*(7+t),22-t//2));grid.add((16+side*(7+t),23-t//2))
   if tier>=4:
    for y in range(15,25):grid.add((16+side*13,y))
  elif family=='weapon':
   for y in range(7,19):grid.add((16+side*6,y))
   if tier>=2:
    for y in range(5,17):grid.add((16+side*7,y));grid.add((16+side*5,y))
   if tier>=3:
    for y in range(4,15):grid.add((16+side*10,y));grid.add((16+side*9,y))
   if tier>=4:
    for x in range(4,12):grid.add((16+side*x,17));grid.add((16+side*x,18))
  else:
   for y in range(23,27-frame):grid.add((16+side*5,y))
   if tier>=2:
    for y in range(19,27-frame):grid.add((16+side*8,y))
   if tier>=3:
    for y in range(24,29-frame):grid.add((16+side*9,y));grid.add((16+side*10,y))
   if tier>=4:
    for t in range(20):
     a=t*math.pi/10
     grid.add((round(16+math.cos(a)*10),round(19+math.sin(a)*7)))
 return {(x,y) for x,y in grid if 0<x<31 and 0<y<31}

def arcade_color(name,x,y,frame,grid,size):
 """Symmetric material bands keep lighting readable after quarter turns."""
 cool=name in ['player','weapon','engine','bullet','portal','pulse','prism_warden','chaos_engine']
 light,mid,shade=(6,3,7) if cool else (10,11,13)
 if name=='engine':return 5 if y==25-frame else 6 if y>22 else 7
 if name=='bullet':return 5 if x in (15,16) else 6
 if name in ['pulse','portal']:return 6 if math.hypot(x-15.5,y-15.5)>10 else 14
 if name=='explosion':return 14 if math.hypot(x-16,y-16)<6 else 10 if frame==0 else 11
 if name in ['guardian','splitter','fragment']:light,mid,shade=8,9,3
 if name=='prism_warden':light,mid,shade=8,9,7
 edge=any((x+dx,y+dy) not in grid for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)])
 if edge:return shade
 bevel=any((x+dx,y+dy) not in grid for dx,dy in [(2,0),(-2,0),(0,2),(0,-2)])
 if bevel:return light
 center=abs(x-size/2)
 if name=='player' and center<3 and 10<=y<=16:return 5 if y<13 else 14
 if name=='weapon':return 6 if y<9 else 4
 if name=='prism_warden':return 6 if abs(y-48)<9 else 8 if center<16 else 4
 if center<2 and size*.25<y<size*.65:return 14 if cool else 5
 if abs(y-size*.42)<2:return light
 return 4 if center<size*.20 else mid

def chaos_grid(name,frame,grid,size):
 """Four readable poses, with new armor, vents and fixed-frame engine motion."""
 grid=set(grid)
 beat=[0,1,2,1][frame]
 if size==96:
  for side in (-1,1):
   if name=='swarm_mother':
    for x in range(40,44):
     for y in range(37+beat,66):grid.add((48+side*x,y))
    for x in range(24,36):
     if x%4<2:
      for y in range(66,71):grid.add((48+side*x,y))
   elif name=='prism_warden':
    for other in (-1,1):
     for t in range(8):
      for w in range(2):grid.add((48+side*(30+t),48+other*(10+t//2+w)))
   elif name=='scrap_colossus':
    for y in range(54,69):
     if y%5<3:
      for x in range(18,23):grid.add((48+side*x,y))
    for x in range(25,39):grid.add((48+side*x,29+beat))
   else:
    for y in range(4,92):
     for x in range(4,92):
      r=math.hypot(x-48,y-48);a=math.atan2(y-48,x-48)
      if 39<=r<=41 and int((a+math.pi)*12/math.pi+frame)%6 not in (0,1):grid.add((x,y))
  # Cooling ports are cavities, never a change to collision or weapon sections.
  if name in ['swarm_mother','scrap_colossus']:
   for x in range(35,62):
    if x%6<2:
     for y in range(28,31):grid.discard((x,y))
 elif name in ['player','drone','diver','weaver','guardian','splitter','lancer']:
  for side in (-1,1):
   if name=='player':
    for y in range(5,9):grid.add((16+side,y))
    for y in range(21,25):grid.add((16+side*11,y))
   elif name in ['drone','diver','weaver']:
    for y in range(11+beat,15+beat):grid.add((16+side*9,y));grid.add((16+side*10,y))
   elif name=='guardian':
    for t in range(4):grid.add((16+side*(10+t//2),9+t));grid.add((16+side*(10+t//2),20-t))
   elif name=='splitter':
    for y in range(19,23):grid.add((16+side*10,y))
   else:
    for y in range(5,10):grid.add((16+side*3,y))
 elif name=='fragment':
  grid={(x,y) for y in range(11,21) for x in range(11,21) if abs(x-16)+abs(y-16)<5}
 elif name=='weapon':
  for side in (-1,1):
   for y in range(6,17):grid.add((16+side*3,y))
 elif name=='engine':
  for side in (-1,1):
   for y in range(21,28-beat):grid.add((16+side*6,y));grid.add((16+side*7,y))
 elif name=='bullet':
  for y in range(15,22-beat):grid.add((15,y));grid.add((16,y))
 elif name in ['portal','pulse']:
  for y in range(2,30):
   for x in range(2,30):
    r=math.hypot(x-15.5,y-15.5);a=math.atan2(y-15.5,x-15.5)
    if abs(r-(12+beat*.4))<.8 and int((a+math.pi)*8/math.pi+frame)%4!=0:grid.add((x,y))
  for side in (-1,1):
   for t in range(3,8):grid.add((16+side*t,16));grid.add((16,16+side*t))
 else:
  grid=set()
  for t in range(12):
   a=t*math.pi/6
   for r in range(2+frame*2,9+frame):
    grid.add((round(16+math.cos(a)*r),round(16+math.sin(a)*r)))
 return {(x,y) for x,y in grid if 0<x<size-1 and 0<y<size-1}

def spectrum_grid(name,frame,grid,size):
 """Ceramic armor, swept fins and six reactor poses on the existing pivots."""
 grid=chaos_grid(name,frame%4,grid,size)
 beat=[0,1,2,1,0,2][frame]
 if size==96:
  for side in (-1,1):
   if name=='swarm_mother':
    for t in range(15):
     for w in range(3):grid.add((48+side*(34+t//3+w),30+t))
    for y in range(47,61):
     for x in range(16,21):
      if frame in (4,5):grid.discard((48+side*x,y))
      else:grid.add((48+side*x,y))
   elif name=='prism_warden':
    for t in range(10):
     for w in range(3):grid.add((48+side*(12+t),48-30+t//2+w));grid.add((48+side*(12+t),48+30-t//2-w))
    if frame in (4,5):
     for t in range(16,23):
      for w in range(-2,3):grid.discard((48+side*t,48+w))
   elif name=='scrap_colossus':
    for t in range(15):
     for w in range(3):grid.add((48+side*(24+t),21+t//4+w))
    for y in range(44,66):
     for x in range(12,16):
      if frame in (4,5):grid.discard((48+side*x,y))
      else:grid.add((48+side*x,y))
   else:
    for y in range(4,92):
     for x in range(4,92):
      r=math.hypot(x-48,y-48);a=math.atan2(y-48,x-48)
      if 42<=r<=44 and int((a+math.pi)*18/math.pi+frame)%9<5:grid.add((x,y))
  # Six discrete cooling-port openings; these never become live weapons.
  for x in range(35,62):
   if (x+frame)%7<2:
    for y in range(32,35):grid.discard((x,y))
 elif name in ['player','drone','diver','weaver','guardian','splitter','lancer']:
  for side in (-1,1):
   for t in range(6):
    y=18+t//2 if name=='player' else 7+t if name in ['diver','lancer'] else 14+t//2
    grid.add((16+side*(11+t//2),y));grid.add((16+side*(11+t//2),y+1))
   if name=='player':
    for y in range(9,19):grid.add((16+side*4,y))
  # Moving vents stay within the hull rather than changing collision bounds.
  for side in (-1,1):grid.discard((16+side*7,14+frame))
 elif name=='fragment':
  for side in (-1,1):grid.add((16+side*5,16));grid.add((16,16+side*5))
 elif name=='weapon':
  for side in (-1,1):
   for y in range(9,19):grid.add((16+side*4,y))
 elif name=='engine':
  for side in (-1,1):
   for y in range(20,29-beat):grid.add((16+side*3,y))
 elif name=='bullet':
  for y in range(8,19):grid.add((13,y));grid.add((18,y))
 elif name in ['portal','pulse']:
  for t in range(6):
   a=t*math.pi/3+frame*math.pi/18
   for r in range(10,15):grid.add((round(16+math.cos(a)*r),round(16+math.sin(a)*r)))
 else:
  grid=set()
  for t in range(16):
   a=t*math.pi/8
   for r in range(2+frame,7+frame):grid.add((round(16+math.cos(a)*r),round(16+math.sin(a)*r)))
 return {(x,y) for x,y in grid if 0<x<size-1 and 0<y<size-1}

def spectrum_color(name,x,y,frame,grid,size):
 friendly=name in ['player','weapon','engine','bullet','portal','pulse']
 if name=='engine':return 37 if y>25-frame%3 else 32 if y>22 else 33
 if name=='bullet':return 37 if x in (15,16) else 32
 if name in ['portal','pulse']:return 32 if math.hypot(x-15.5,y-15.5)>10 else 40 if (x+y)%2 else 36
 if name=='explosion':return [56,40,44,45,46,47][frame] if math.hypot(x-16,y-16)>5 else 37
 edge=any((x+dx,y+dy) not in grid for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)])
 if edge:return 34 if friendly else 47
 bevel=any((x+dx,y+dy) not in grid for dx,dy in [(2,0),(-2,0),(0,2),(0,-2)])
 if bevel:return 36 if friendly else 44
 center=abs(x-size/2)
 if name=='player' and center<3 and 10<=y<=16:return 32 if y<14 else 40
 if name=='weapon':return 32 if y<10 else 40 if y in (13,14) else 38
 if size==96:
  # State-lit channels: gold marks exposure, coral marks attack pressure.
  if y%14 in (0,1) and center>8:return 40 if frame==4 else 37 if frame==5 else 44 if frame in (2,3) else 33
  if name=='prism_warden':return 48 if center<20 else 36 if abs(y-48)<7 else 49
  if center<2:return 40 if frame==4 else 32
  return 38 if center<size*.19 else 39 if y<48 else 59
 if center<2 and size*.25<y<size*.65:return 40 if friendly else 56
 if (x+y+frame)%11==0:return 40 if friendly else 44
 return 38 if friendly else 48 if name in ['guardian','splitter','fragment'] else 45

def chaos_color(name,x,y,frame,grid,size):
 cool=name in ['player','weapon','engine','bullet','portal','pulse','prism_warden','chaos_engine']
 if name=='engine':return 23 if y==25-[0,1,2,1][frame] else 7 if y>22 else 8
 if name=='bullet':return 6 if y<16 else 7 if y<19 else 8
 if name in ['portal','pulse']:return 7 if math.hypot(x-15.5,y-15.5)>10 else 10 if (x+y)%2 else 23
 if name=='explosion':return [18,13,16,17][frame] if math.hypot(x-16,y-16)>5 else 6
 if name in ['guardian','splitter','fragment']:light,mid,shade=10,11,12
 else:light,mid,shade=(7,4,9) if cool else (13,14,15)
 edge=any((x+dx,y+dy) not in grid for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)])
 if edge:return shade if size==32 else 8 if cool else 16
 if any((x+dx,y+dy) not in grid for dx,dy in [(2,0),(-2,0),(0,2),(0,-2)]):return 5 if cool else light
 center=abs(x-size/2)
 if name=='player' and center<3 and 10<=y<=16:return 23 if y<13 else [7,10,23,10][frame]
 if name=='weapon':return [7,23,6,23][frame] if y<9 else 24 if y<14 else 4
 if name=='prism_warden':return [24,7,27,18][frame] if abs(y-48)<6 else 10 if center<20 else 11
 if size==96 and (y%14 in (0,1)) and center>8:return 27 if frame==2 else 18 if frame==3 else light
 if center<2 and size*.25<y<size*.65:return 23 if cool else 18
 return 5 if center<size*.18 else mid

PALETTES.append(PALETTES[3]+[tuple(bytes.fromhex(c))+(255,) for c in ['8de3ff','3bafcc','216b91','163f62','d9f3ff','f3fbff','98b5cb','6d88a6','ffd17e','d69c4f','986c3e','624635','ff8b87','d45e71','903e5b','562f49','c7b3ff','9284d8','62569a','39345d','b7ffe0','79d6c0','42998d','275d64','ffe9c4','c5d0e2','8e9eb7','5a6985','0a1020','142238','20324a','314765']])
def ascended_palette(era):
 palette=[(0,0,0,0)]
 for red,green,blue,alpha in PALETTES[4][1:]:
  h,s,v=colorsys.rgb_to_hsv(red/255,green/255,blue/255)
  h=(h+(0.10 if era==5 else 0.23))%1
  palette.append(tuple(round(c*255) for c in colorsys.hsv_to_rgb(h,min(1,s*1.12),v))+(alpha,))
 # Consistent friendly circuits, hostile accents and exposed-core materials.
 for index,color in {32:'73ffdf' if era==5 else 'd6b8ff',40:'ff83ed' if era==5 else 'fff0aa',44:'ff827c' if era==5 else 'ff749f',46:'903652' if era==5 else '9c345f'}.items():
  palette[index]=tuple(bytes.fromhex(color))+(255,)
 return palette
PALETTES.extend([ascended_palette(5),ascended_palette(6)])

def advanced_grid(name,era,frame,grid,size):
 """Neon circuit outriggers / detached ascendant facets; fixed grids and pivots.

 The last three eras deliberately change construction, not only palette.  Keep the
 weak-point gaps readable at the 96px portrait scale while staying inside the
 existing sprite pivot and collision envelope.
 """
 grid=set(grid)
 center=size//2
 if size==96:
  if name=='swarm_mother' and era==5:
   # Neon brood bays: two framed openings and conductive rails.
   for side in (-1,1):
    for y in range(36,64):
     for x in range(12,18): grid.discard((center+side*x,y))
    for y in range(34,66,3):
     for x in range(20,35): grid.add((center+side*x,y))
  elif name=='swarm_mother' and era==6:
   # Ascendant carrier: detached brood pods leave deliberate negative space.
   for side in (-1,1):
    for y in range(30,70):
     for x in range(22,31): grid.discard((center+side*x,y))
    for x in range(34,44):
     for y in range(24,34): grid.add((center+side*x,y))
     for y in range(62,72): grid.add((center+side*x,y))
  elif name=='prism_warden' and era==5:
   # Swept neon vanes frame a clean central gap.
   for side in (-1,1):
    for t in range(23):
     for w in range(3): grid.add((center+side*(20+t),center-28+t//2+w))
    for x in range(40,57):
     for y in range(40,57): grid.discard((x,y))
  elif name=='prism_warden' and era==6:
   # Split ascendant crystals: four separated facets around the core.
   for x in range(37,60):
    for y in range(37,60): grid.discard((x,y))
   for side in (-1,1):
    for t in range(26):
     for w in range(3):
      grid.add((center+side*(18+t),center-34+t//2+w))
      grid.add((center+side*(18+t),center+34-t//2-w))
  elif name=='scrap_colossus' and era==5:
   # Neon pods become separate shoulder modules with visible cabling.
   for side in (-1,1):
    for y in range(20,44):
     for x in range(28,38): grid.add((center+side*x,y))
    for t in range(18): grid.add((center+side*(30+t//3),45+t//2))
  elif name=='scrap_colossus' and era==6:
   # The chassis is recessed between two detached, breakable pod silhouettes.
   for side in (-1,1):
    for y in range(20,48):
     for x in range(20,34): grid.discard((center+side*x,y))
    for x in range(35,45):
     for y in range(19,34): grid.add((center+side*x,y))
  elif name=='chaos_engine' and era==5:
   # Conductive twin rings with four open windows.
   for y in range(4,92):
    for x in range(4,92):
     r=math.hypot(x-center,y-center)
     if 32<=r<=36 and int((math.atan2(y-center,x-center)+math.pi)*8/math.pi+frame)%4==0: grid.discard((x,y))
     if 43<=r<=45 and int((math.atan2(y-center,x-center)+math.pi)*8/math.pi+frame)%3==0: grid.add((x,y))
  elif name=='chaos_engine' and era==6:
   # Segmented outer ring, suspended inner ring, and an unmistakable empty core.
   for x in range(34,63):
    for y in range(34,63): grid.discard((x,y))
   for ring in [18,31,42]:
    for t in range(24):
     angle=t*math.pi/12+frame*math.pi/24
     if t%4 not in (0,1):
      grid.add((round(center+math.cos(angle)*ring),round(center+math.sin(angle)*ring)))
  else:
   for side in (-1,1):
    for t in range(9):
     grid.add((center+side*(39+t//3),17+t+frame%2))
     if era==6:grid.add((center+side*(35+t//3),73+t-frame%2))
 elif name in ['portal','pulse','explosion']:
  for side in (-1,1):
   for t in range(3):
    grid.add((16+side*(10+t),7+frame%3))
    if era==6:grid.add((16+side*(10+t),25-frame%3))
 elif name=='engine':
  for side in (-1,1):
   for t in range(4):grid.add((16+side*(8+t//2),23+t))
 elif name=='weapon':
  for side in (-1,1):
   for t in range(5):grid.add((16+side*5,6+t))
 elif name=='bullet':
  for t in range(4):grid.add((14,12+t));grid.add((17,12+t))
 else:
  for side in (-1,1):
   for t in range(4):
    grid.add((16+side*(11+t//2),5+t+frame%2))
    if era==6:grid.add((16+side*(10+t//2),25-t-frame%2))
 return {(x,y) for x,y in grid if 0<x<size-1 and 0<y<size-1}

manifest=[]
for era in range(7):
 families=[(name,name,0) for name in list(PATTERNS)+['portal','explosion','pulse','swarm_mother','prism_warden','scrap_colossus','chaos_engine']]
 families += [(f'{name}_{tier}',name,tier) for name in ['player','weapon','engine'] for tier in range(1,5)]
 for asset_id,name,tier in families:
  size=96 if name in ['swarm_mother','prism_warden','scrap_colossus','chaos_engine'] else 32
  frames=6 if era>=4 else 4 if era==3 else 2
  pixels=[(0,0,0,0)]*(size*size*frames)
  for frame in range(frames):
   grid=set()
   source_frame=frame%4 if era>=4 else frame
   if name in CHAOS_NAMES:grid=chaos_enemy_grid(name,era,frame)
   elif name=='swarm_mother':grid=mother_pixels(source_frame)
   elif name=='prism_warden':grid=warden_pixels(source_frame)
   elif name=='scrap_colossus':grid=colossus_pixels(source_frame)
   elif name=='chaos_engine':grid=chaos_pixels(source_frame)
   elif name in PATTERNS:
    lines=PATTERNS[name]
    for y,row in enumerate(lines):
     for x,c in enumerate(row):
      if c=='#':grid.add((x+8,y+8))
    if era and name in ['player','drone','diver','weaver']:
     for x,y in list(grid):
      if x in [10,21] and y%2==0:grid.add((x-1 if x<16 else x+1,y))
    if era and name in ['player','drone','diver','weaver']:
     for side in [-1,1]:
      for step in range(4):
       xx=16+side*(8+step)
       yy=17+step//2 if name=='player' else 11+step if name=='drone' else 18-step if name=='diver' else 13+(step%2)*3
       grid.add((xx,yy));grid.add((xx,yy+1))
     if name=='player':grid.discard((15,15));grid.discard((16,15))
   else:
    r=10+(frame*2 if name!='explosion' else -3)
    for y in range(32):
     for x in range(32):
      dist=math.hypot(x-15.5,y-15.5)
      if abs(dist-r)<1.2 and (name!='explosion' or (x+y)%3):grid.add((x,y))
   if name not in CHAOS_NAMES:
    if era>=2:grid=arcade_grid(name,frame%2,grid,size)
    if era==3:grid=chaos_grid(name,frame,grid,size)
    if era>=4:grid=spectrum_grid(name,frame,grid,size)
   if era>=5:grid=advanced_grid(name,era,frame,grid,size)
   if tier:grid=upgrade_grid(name,tier,source_frame,grid)
   for x,y in grid:
    color=1
    if era==1:
     color=2 if name in ['engine','portal','pulse'] or (x+y+frame)%5==0 else 3 if name in ['diver','bullet','explosion'] and y%3==0 else 1
    if frame and name=='engine' and y>18 and era<2 and not tier:continue
    if era==2:color=arcade_color(name,x,y,frame,grid,size)
    if era==3:color=chaos_color(name,x,y,frame,grid,size)
    if era>=4:color=spectrum_color(name,x,y,frame,grid,size)
    if name in CHAOS_NAMES:color=chaos_enemy_color(era,x,y,grid)
    pixels[y*size*frames+x+frame*size]=PALETTES[era][color]
  path=ROOT/f'assets/sprites/era_{era:02}/{asset_id}.png';path.parent.mkdir(parents=True,exist_ok=True);png(path,size*frames,size,pixels)
  manifest.append(dict(id=asset_id,era=era,path=str(path.relative_to(ROOT)),frame_size=[size,size],grid=[frames,1],pivot=[size//2,size//2],animations={('idle' if name in PATTERNS or name in ['swarm_mother','prism_warden','scrap_colossus','chaos_engine'] else 'loop'):{'frames':list(range(frames)),'fps':10 if era>=4 else 8 if era==3 else 6}},palette=[list(c) for c in PALETTES[era]],source='tools/make_art.py + tools/chaos_enemies.py' if name in CHAOS_NAMES else 'tools/make_art.py + assets/source/patterns.json',creator='Original code-authored pixel art',ai_generation=None,status='development art',component=name if tier else None,detail_rank=[0,1,3,6,10][tier]))
for entry in manifest:
 if entry['id'] in CHAOS_NAMES:
  entry['display_name']=CHAOS_NAMES[entry['id']]
  entry['identity']='Broken machines held together by Chaos energy'
  entry['pose_driver']='shot_timer' if entry['id']=='drone' else 'dive_age' if entry['id']=='diver' else 'simulation_age'
(ROOT/'assets/source/patterns.json').write_text(json.dumps(PATTERNS,indent=2))
(ROOT/'assets/manifest.json').write_text(json.dumps(manifest,indent=2))
for name,hz in [('shot',640),('pulse',140),('clear',880),('hit',80)]:
 with wave.open(str(ROOT/f'assets/audio/{name}.wav'),'w') as f:
  f.setparams((1,2,22050,0,'NONE','not compressed'))
  f.writeframes(b''.join(struct.pack('<h',int(4000*(1-i/3300)*math.sin(2*math.pi*hz*i/22050))) for i in range(3300)))
print('Created',len(manifest),'transparent sheets (two/four/six frames) and 4 original cues')
