from kit import *
def timberwall(c,x0,y0,x1,y1,base=9,posts=(),sd="w"):
    plaster(c,x0,y0,x1,y1,sd); stone(c,x0,y1-base+1,x1,y1,sd)
    beam(c,x0,y1-base-2,x1,y1-base+1); beam(c,x0,y0,x1,y0+3)
    c.rect(x0,y0+4,x1,y0+6,PLAS[2]); c.rect(x0,y0+4,x1,y0+4,PLAS[3])
    for p in posts: beam(c,p,y0,p+3,y1-base+1)
    for p in (x0,x1-4): beam(c,p,y0,p+4,y1)
    for y in range(y0,y1+2): c.px(x0-1,y,K); c.px(x1+1,y,K)
    c.rect(x0-1,y1+1,x1+1,y1+1,K)
def gablewall(c,cx,ya,half,slope,yb):
    """plaster in a gable triangle, apex (cx,ya) down to yb"""
    for dx in range(-half,half+1):
        for y in range(ya+round(abs(dx)*slope/half),yb+1): c.px(cx+dx,y,PLAS[1] if rnd("gw",(cx+dx)//4,y//3)<.8 else PLAS[0])
def cottage(pal=HAY,kind="hay",shut=BLUE,seed="c1",ch=True):
    c=C(88,86)
    timberwall(c,12,50,75,80,9,(30,50),seed)
    window(c,18,57,11,11,shut=None); window(c,58,57,11,11,box=True)
    door(c,33,54,15,25)
    c.rect(8,48,79,50,K)
    if ch: chimney(c,58,10,10,24,seed)
    side_roof(c,6,19,81,47,pal,6,seed,kind)
    if ch: chimney(c,58,10,10,16,seed); c.rect(57,26,68,26,K)
    dormer(c,29,25,pal,17)
    return c
def longhouse():  # inn
    c=C(146,122)
    timberwall(c,10,66,125,115,10,(34,98),"inn")
    # upper floor band
    # cross gable, the middle
    window(c,20,80,12,13,box=True); window(c,104,80,12,13,box=True)
    c.rect(4,64,131,66,K)
    chimney(c,108,12,11,20,"i2")
    side_roof(c,5,22,130,63,RED,4,"inn")
    chimney(c,108,12,11,14,"i2"); c.rect(107,26,119,26,K)
    dormer(c,24,34,RED,19); dormer(c,111,38,RED,17)
    cx=67; half=28; sl=30
    gable_roof(c,cx,18,half+4,sl+4,22,RED,"ig")
    gablewall(c,cx,42,half,sl,74); 
    plaster(c,cx-half+2,72,cx+half-2,104,"ib"); stone(c,cx-half+2,106,cx+half-2,117,"ibs")
    for y in range(70,118): c.px(cx-half+1,y,K); c.px(cx+half-1,y,K)
    c.rect(cx-half+1,118,cx+half-1,118,K)
    beam(c,cx-half+2,71,cx+half-2,75); c.rect(cx-half+2,76,cx+half-2,77,PLAS[3])
    beam(c,cx-half+2,103,cx+half-2,106)
    for p in (cx-half+2,cx+half-6): beam(c,p,71,p+4,117)
    brace(c,cx-9,70,cx-19,62) if False else None
    window(c,cx-6,56,13,12); beam(c,cx-1,46,cx+1,54)
    brace(c,cx-17,70,cx-9,60); brace(c,cx+16,70,cx+8,60)
    window(c,cx-21,83,10,12); window(c,cx+12,83,10,12)
    door(c,cx-8,87,17,28,arch=False)
    barge(c,cx,40,half+3,sl+3)
    lantern(c,cx+11,98) if False else None
    # the sign on its arm at the right end
    c.rect(126,72,143,74,K); c.rect(126,73,142,73,WOOD[1]); c.px(131,75,K); c.px(140,75,K)
    c.box(129,76,142,88,WOOD[1]); c.rect(130,77,141,77,WOOD[0]); c.rect(130,87,141,87,WOOD[3])
    c.box(132,79,138,86,GLOW[1]); c.rect(133,80,137,80,H("f0dcc0")); c.rect(136,81,137,85,GLOW[3]); c.rect(139,81,140,81,K); c.px(140,82,K); c.px(140,83,K); c.rect(139,84,140,84,K)
    barrel(c,12,106); barrel(c,23,108); crate(c,110,107)
    return c
def chapel():
    c=C(100,150)
    cx=49; half=34; sl=36
    gable_roof(c,cx,30,half+5,sl+5,38,BLUE,"ch")
    # walls
    stone(c,cx-half+3,104,cx+half-3,143,"cw",9,6)
    for dx in range(-half+2,half-1):
        for y in range(72+round(abs(dx)*sl/half),106): c.px(cx+dx,y,STON[1] if rnd("cg",(cx+dx+(y//5%2)*4)//8,y//5)<.7 else STON[2])
    for y in range(76,106,5):
        for dx in range(-half+3,half-2):
            if y>74+abs(dx)*sl/half and rnd("cl",dx//3,y)<.7: c.px(cx+dx,y,STON[3])
    for y in range(104,145): c.px(cx-half+2,y,K); c.px(cx+half-2,y,K)
    c.rect(cx-half+2,144,cx+half-2,144,K)
    stone(c,cx-half+3,135,cx+half-3,143,"cb",10,5,1)
    beam(c,cx-half+3,104,cx+half-3,108); c.rect(cx-half+3,109,cx+half-3,111,STON[3])
    # buttresses
    for x in (cx-half,cx+half-7):
        stone(c,x+1,110,x+6,145,"bt"+str(x),6,5); 
        for y in range(108,147): c.px(x,y,K); c.px(x+7,y,K)
        c.rect(x,146,x+7,146,K); c.rect(x-1,106,x+8,109,K); c.rect(x,107,x+7,108,BLUE[1])
    # rose window
    r=8; wy=93
    for dy in range(-r-2,r+3):
        for dx in range(-r-2,r+3):
            d=(dx*dx+dy*dy)**.5
            if d<=r+1.4: c.px(cx+dx,wy+dy,K if d>r+.5 else STON[0] if d>r-1 and dx+dy<0 else STON[2] if d>r-1 else K if d>r-2 else GLOW[1] if d<2.2 else (GLOW[2] if (abs(dx)<1 or abs(dy)<1 or abs(dx)==abs(dy)) else (RED[2],BLUE[2])[(dx*dy>0)]))
    for sx in (cx-23,cx+16):
        door_w=8
        for y in range(114,132):
            for x in range(8):
                rr=((x-3.5)**2+(max(0,118-y))**2)**.5
                if rr<=4.3: c.px(sx+x,y,K if x in(0,7) or y==131 or rr>3.5 and y<118 else (GLOW[1] if y<124 else GLOW[2]) if x not in(3,4) and y%6 else WOOD[4])
        c.rect(sx-1,132,sx+8,132,STON[0]); c.rect(sx-1,133,sx+8,133,K)
    barge(c,cx,68,half+4,sl+4)
    # porch
    gable=13
    for dx in range(-gable+2,gable-1):
        for y in range(104+abs(dx),118): c.px(cx+dx,y,STON[1])
    door(c,cx-10,113,20,31,arch=True,frame=STON)
    for dx in range(-gable,gable+1):
        for k,col in enumerate((K,BLUE[0] if dx<0 else BLUE[2],BLUE[1] if dx<0 else BLUE[2],BLUE[2] if dx<0 else BLUE[3],BLUE[3],K)): c.px(cx+dx,99+abs(dx)+k,col)
    c.px(cx,98,K)
    # belfry on the ridge
    bx=cx-10
    stone(c,bx,46,bx+20,62,"bf",7,5); 
    for y in range(24,63): c.px(bx-1,y,K); c.px(bx+21,y,K)
    c.rect(bx-1,63,bx+21,63,K); c.rect(bx,26,bx+20,46,K); c.rect(bx+3,27,bx+17,44,H("322f39"))
    for x in (bx,bx+17): beam(c,x,24,x+3,47)
    c.rect(bx-2,46,bx+22,46,K); c.rect(bx-1,47,bx+21,48,STON[0]); c.rect(bx-2,49,bx+22,49,K)
    for y,w in ((30,1),(31,2),(32,3),(33,3),(34,3),(35,4),(36,4),(37,5),(38,6)):
        for dx in range(-w,w+1): c.px(cx+dx,y,GLOW[1] if dx<-w/3 else GLOW[2] if dx<w/2 else GLOW[3])
    c.rect(cx-6,39,cx+6,39,WOOD[4]); c.rect(cx-1,40,cx+1,41,GLOW[3]); c.rect(cx,27,cx,29,WOOD[1])
    for dx in range(-14,15):
        t=5+round(abs(dx)*1.45)
        for y in range(t,27 if abs(dx)<14 else 27): 
            c.px(cx+dx,y,tile(BLUE,y+3,abs(dx),"sp",0 if dx<0 else 1,tw=6,th=5))
        c.px(cx+dx,t-1,K); c.px(cx+dx,t-2,K if abs(dx)<14 else K); c.px(cx+dx,27,K)
    for y in range(24,28): c.px(cx-15,y,K); c.px(cx+15,y,K)
    for y,l,rr in ((0,0,0),(1,-1,1),(2,-2,1),(3,-2,2),(4,-2,2),(5,-1,1)):
        c.rect(cx+l,y,cx+rr,y,K)
    for y,l,rr in ((1,0,0),(2,-1,0),(3,-1,1),(4,-1,1)):
        for x in range(l,rr+1): c.px(cx+x,y,GLOW[0] if (x,y) in((0,3),(0,4)) else GLOW[2] if x>0 else GLOW[1])
    c.rect(cx-1,5,cx+1,5,WOOD[1])
    return c
def smithy():
    c=C(112,100)
    # house at the left, the open forge at the right
    stone(c,8,50,50,93,"sm",9,6); beam(c,8,50,50,53); c.rect(8,54,50,56,STON[3])
    for y in range(50,95): c.px(7,y,K); c.px(51,y,K)
    c.rect(7,94,51,94,K)
    window(c,36,64,11,11); door(c,14,67,16,26,frame=STON)
    # forge
    c.rect(52,58,103,88,H("322f39")); c.rect(52,58,103,62,K); stone(c,52,64,100,82,"fw",8,5,2)
    # hearth
    stone(c,64,62,88,88,"hr",7,5,0); 
    for y in range(60,90): c.px(63,y,K); c.px(89,y,K)
    c.rect(63,89,89,89,K)
    for dy in range(0,15):
        w=9 if dy>5 else 5+dy//1 if dy<4 else 9
        c.rect(76-w,70+dy,76+w,70+dy,K)
    for x in range(69,84):
        h=int(4+5*rnd("fl",x)+ (4-abs(x-76)/2))
        for k in range(h): c.px(x,84-k,GLOW[0] if k<h*.35 else GLOW[2] if k<h*.7 else RED[2])
    c.rect(68,84,84,84,RED[3])
    # floor of the forge
    c.rect(52,90,103,93,WOOD[4]); c.rect(52,94,104,94,K)
    for x in (100,): 
        beam(c,x,56,x+4,94); 
        for y in range(56,96): c.px(x-1,y,K); c.px(x+5,y,K)
        c.rect(x-1,95,x+5,95,K)
    brace(c,98,66,92,59)
    # lean-to roof
    side_roof(c,50,38,108,57,BLUE,2,"sl",ridge=False); c.rect(50,37,107,37,K)
    chimney(c,70,12,13,30,"sc"); c.rect(69,42,83,42,K)
    # main roof
    side_roof(c,3,17,55,48,BLUE,4,"sr")
    # chimney glow
    c.rect(75,6,78,6,GLOW[2])
    # anvil on a stump
    c.box(56,88,66,97,WOOD[2]); c.rect(57,89,65,89,WOOD[0]); c.rect(57,90,65,90,WOOD[1]); c.rect(60,91,60,96,WOOD[3]); c.rect(63,91,63,96,WOOD[3])
    for y,row in enumerate(("..KKKKKKKKKKKKK","KKaaaaaaaaaaaaK",".Kbbbccccccccc K".replace(" ",""),"..KKKKcccccKKKK","......KcddK....",".....KccdddK...","....KcccddddK..","....KKKKKKKKK..")):
        for x,ch in enumerate(row):
            if ch!=".": c.px(53+x,81+y,{"K":K,"a":BLUE[0],"b":BLUE[1],"c":BLUE[2],"d":BLUE[3]}[ch])
    barrel(c,88,84)
    # sign: a horseshoe
    c.box(31,57,34,60,WOOD[1]) if False else None
    return c
def mill():
    c=C(132,146)
    cx=66
    # tower: tapering
    y0,y1=52,139
    for y in range(y0,y1+1):
        w=19+round((y-y0)*8/(y1-y0))
        for dx in range(-w,w+1):
            bh=6; r=(y-y0)//bh; t=(y-y0)%bh; xx=dx+40+(5 if r%2 else 0); i=xx//10; a=xx%10; n=rnd("ml",r,i)
            if y<108:
                k=PLAS[1] if n<.6 else PLAS[0]
                if dx>w*.45: k=PLAS[2]
                if dx>w*.8: k=PLAS[3]
                if rnd("mk",(cx+dx)//5,y//4)<.05: k=STON[2]
            else:
                k=2 if n<.6 else 1
                if t==bh-1 or a==9: k=3
                elif t==0: k-=1
                if dx>w*.45: k+=1
                if dx>w*.8: k+=1
                k=STON[min(4,k)]
            c.px(cx+dx,y,k)
        c.px(cx-w-1,y,K); c.px(cx+w+1,y,K)
    c.rect(cx-28,140,cx+28,140,K)
    for y,ex in ((106,24),): 
        c.rect(cx-ex-1,y-1,cx+ex+1,y+3,K); c.rect(cx-ex,y,cx+ex,y,WOOD[1]); c.rect(cx-ex,y+1,cx+ex,y+1,WOOD[2]); c.rect(cx-ex,y+2,cx+ex,y+2,WOOD[4])
    # cap
    for dx in range(-24,25):
        t=20+round(abs(dx)**1.35*.42)
        for y in range(t,53): c.px(cx+dx,y,tile(RED,dx+40,y-14,"cap",0 if dx<4 else 1))
        c.px(cx+dx,t-1,K); c.px(cx+dx,53,K); c.px(cx+dx,52,RED[4])
    for y in range(50,54): c.px(cx-25,y,K); c.px(cx+25,y,K)
    c.rect(cx-21,54,cx+21,56,STON[3])
    window(c,cx+4,88,11,12); door(c,cx-8,113,16,26)
    # sails
    hx,hy=cx,60
    import math
    for q in range(4):
        a=math.radians(45+90*q); ux,uy=math.cos(a),math.sin(a); vx,vy=-uy,ux
        cells={}
        for L10 in range(60,570):
            L=L10/10
            for W10 in range(-10,125,5):
                W=W10/10; X=round(hx+ux*L+vx*W); Y=round(hy+uy*L+vy*W)
                if W>1 and L<14: continue
                if -1<=W<=1: k=WOOD[1] if W<0.3 else WOOD[3]; pr=3
                elif W>10.6 or L>55: k=WOOD[2]; pr=2
                elif int(L-14)%9==0: k=WOOD[2]; pr=2
                else: k=H("e9d6b4") if (q in(0,3)) == (W<6) else PLAS[0]; pr=1
                if (X,Y) not in cells or cells[(X,Y)][0]<pr: cells[(X,Y)]=(pr,k)
        for (X,Y),(p,k) in list(cells.items()):
            for dx,dy in((1,0),(-1,0),(0,1),(0,-1)):
                if (X+dx,Y+dy) not in cells: c.px(X+dx,Y+dy,K)
        for (X,Y),(p,k) in cells.items(): c.px(X,Y,k)
    for dy in range(-5,6):
        for dx in range(-5,6):
            d=(dx*dx+dy*dy)**.5
            if d<=5.3: c.px(hx+dx,hy+dy,K if d>4.2 else WOOD[0] if dx+dy<-2 else WOOD[2])
    c.px(hx,hy,K)
    return c
def small():
    c=C(74,92)
    cx=36; half=25; sl=25
    gable_roof(c,cx,14,half+5,sl+5,24,PLUM,"sg")
    gablewall(c,cx,42,half-1,sl,66); plaster(c,cx-half+2,64,cx+half-2,86,"sm"); stone(c,cx-half+2,78,cx+half-2,86,"sms")
    for y in range(64,88): c.px(cx-half+1,y,K); c.px(cx+half-1,y,K)
    c.rect(cx-half+1,87,cx+half-1,87,K)
    beam(c,cx-half+2,62,cx+half-2,65); c.rect(cx-half+2,66,cx+half-2,67,PLAS[3]); beam(c,cx-half+2,76,cx+half-2,78)
    for p in (cx-half+2,cx+half-6): beam(c,p,62,p+4,86)
    window(c,cx-4,49,9,10); door(c,cx-17,62,15,24) if False else door(c,cx-16,61,15,25); window(c,cx+6,67,11,9,box=False)
    barge(c,cx,38,half+4,sl+4)
    chimney(c,cx+14,16,8,18,"s3") 
    return c
ALL={"chapel":chapel,"inn":longhouse,"smithy":smithy,"mill":mill,"cottage":cottage,"small":small}
if __name__=="__main__":
    from pathlib import Path
    O=Path(__file__).resolve().parent.parent
    for n,f in ALL.items(): f().img().save(O/f"{n}_o01.png"); print(n)
