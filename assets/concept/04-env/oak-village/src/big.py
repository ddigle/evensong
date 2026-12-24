# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow","numpy"]
# ///
import sys,math
sys.path.insert(0,__file__.rsplit('/',1)[0])
from mock import *
B=Path(__file__).resolve().parent.parent
for n in('chapel','inn','smithy','mill','cottage','small'): P['n_'+n]=op(B/f'{n}_o01.png')
def oak2(t):
    m=Map(58,40,8); cx,cy=29,23
    m.oval('d',cx,cy,16.5,10); m.oval('g',cx,cy,13,7); m.oval('c',cx,cy+1.5,6.6,3.8)
    m.path('d',[(cx,31),(cx,40)],2); m.path('d',[(0,24),(14,24)],1); m.path('d',[(44,22),(58,21)],1); m.path('d',[(cx,27),(cx,33)],1)
    m.put('oak',cx,21.2); m.put(('altar','altar2','altar2')[t],cx,26)
    m.path('d',[(43.5,12),(43.5,18)],1); m.put('n_chapel',43.5,13); m.win(42.6,10,34)
    m.put('n_cottage',12.5,34); m.win(12.5,32.3,26); m.path('d',[(12.5,34),(16,30)],1)
    m.put('bench_l',22.4,29.4); m.put('bench_l',35.6,29.4); m.put('wood_chapel',39.6,13.2); m.put('crate_l',17.2,34.4)
    m.put('well',39.6,25); m.put('merchant',35,25.6)
    m.field(19,35,6,3)
    if t>=1:
        m.path('d',[(13,14),(17,17)],1); m.put('n_inn',13.5,15); m.win(13,13,36)
        m.path('d',[(45,34),(41,31)],1); m.put('n_smithy',45,35); m.win(46.5,33.5,34)
    else:
        for x,y in((12,14),(15,13),(44,34),(47,33.4)): m.put('stump',x,y)
    if t>=2:
        m.put('n_mill',52,31.4) if False else m.put('n_mill',28.4,10.8); m.win(29.5,8.6,18); m.path('d',[(28,11),(28,14)],1)
        m.put('n_small',7,21.6); m.win(7,20,20); m.put('n_small',51.6,19.6); m.win(51.6,18,20); m.field(33,35,5,3,1)
    n=(3,6,9)[t]
    for i in range(min(n,8)):
        a=math.radians(90+(-1 if i%2 else 1)*(20+38*(i//2))); m.put('lantern_post',cx+15*math.cos(a),cy+.6+9*math.sin(a))
    if n==9: m.put('lantern_post',47.2,14.6)
    ppl=[(25,27,1,1,1),(15,25,2,1,3),(41,19.4,0,4,4),(31,35,2,2,2)][:2+t]
    for a in ppl: m.put(person(a[2],a[3],a[4]),a[0],a[1])
    m.forest(lambda x,y:((x-cx)/27)**2+((y-22)/19)**2>1.0 and abs(x-cx)>3 and not(x<6 and abs(y-24)<2.6) and not (x>51 and abs(y-21)<2.6)); return m
t=int(sys.argv[1]); im=oak2(t).render(.12); im.save(B/f'mock_tier{t}_v01.png'); print(im.size)
