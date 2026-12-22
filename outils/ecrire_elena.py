import cv2,numpy as np,json
import os
D=os.path.join(os.path.dirname(__file__),'..','assets','lettres')
P=json.load(open(f'{D}/lettres.json')); pal=P['palette']
IM={k:cv2.imread(f"{D}/{v['fichier']}",-1) for k,v in P['glyphes'].items()}
AC={k:cv2.imread(f"{D}/{v}",-1) for k,v in P['accents'].items()}
ref=np.median(np.vstack([cv2.cvtColor(im[...,:3],cv2.COLOR_BGR2LAB)[im[...,3]>200] for im in IM.values()]),0)
COMPO={'é':('e','aigu'),'è':('e','grave'),'ê':('e','circonflexe'),'à':('a','grave'),'â':('a','circonflexe'),'ù':('u','grave'),
 'û':('u','circonflexe'),'ô':('o','circonflexe'),'î':('i','circonflexe'),'ç':('c','cedille'),
 'É':('E','aigu'),'È':('E','grave'),'Ê':('E','circonflexe'),'À':('A','grave'),'Ç':('C','cedille')}
def couleur(im,nom):
    r,g,b=pal[nom]; t=cv2.cvtColor(np.uint8([[[b,g,r]]]),cv2.COLOR_BGR2LAB)[0,0].astype(np.float32)
    lab=cv2.cvtColor(im[...,:3],cv2.COLOR_BGR2LAB).astype(np.float32); o=np.empty_like(lab)
    o[...,0]=np.clip(t[0]+(lab[...,0]-ref[0])*0.8,0,255); o[...,1]=t[1]+(lab[...,1]-ref[1])*0.15; o[...,2]=t[2]+(lab[...,2]-ref[2])*0.15
    return np.dstack([cv2.cvtColor(np.clip(o,0,255).astype(np.uint8),cv2.COLOR_LAB2BGR),im[...,3]])
def poser(can,im,x,y):
    h,w=im.shape[:2]; reg=can[y:y+h,x:x+w].astype(np.float32); a=im[...,3:].astype(np.float32)/255
    reg[...,:3]=im[...,:3]*a+reg[...,:3]*(1-a); reg[...,3:]=np.maximum(reg[...,3:],im[...,3:]); can[y:y+h,x:x+w]=reg.astype(np.uint8)
def encre(im):
    ys,xs=np.nonzero(im[...,3]>40); return xs.min(),ys.min(),xs.max()+1,ys.max()+1
def glyphe(c):
    """image RGBA + ligne d'écriture"""
    if c in COMPO:
        base,acc=COMPO[c]; im,ligne=glyphe(base); x0,y0,x1,y1=encre(im); lw=x1-x0
        if acc=='cedille':
            a=IM[','].copy(); s=0.6; a=cv2.resize(a,None,fx=s,fy=s,interpolation=cv2.INTER_AREA)
            h,w=im.shape[:2]; ah,aw=a.shape[:2]; H=max(h,y1+ah-6)
            can=np.zeros((H,max(w,aw),4),np.uint8); poser(can,im,0,0); poser(can,a,max(0,(x0+x1)//2-aw//2),y1-6); return can,ligne
        a=AC[acc]; s=min(1.0,0.55*lw/a.shape[1]) if base.islower() else min(1.0,0.7*lw/a.shape[1])
        a=cv2.resize(a,None,fx=s,fy=s,interpolation=cv2.INTER_AREA); ah,aw=a.shape[:2]
        if base=='i': im=im.copy(); im[:y0+int((y1-y0)*0.28),:,3]=0; x0,y0,x1,y1=encre(im)   # on enlève le point du i
        gap=8; top=ah+gap-y0; top=max(0,top); h,w=im.shape[:2]
        can=np.zeros((h+top,max(w,aw),4),np.uint8); poser(can,im,0,top); poser(can,a,max(0,(x0+x1)//2-aw//2),top+y0-gap-ah)
        return can,ligne+top
    if c=='w' and 'w' not in IM:     # pas encore de w minuscule : le W majuscule en petit
        im=IM['W']; s=P['hauteur_minuscule']/P['hauteur_majuscule']; im=cv2.resize(im,None,fx=s,fy=s,interpolation=cv2.INTER_AREA)
        return im,im.shape[0]-3
    g=P['glyphes'][c]; return IM[c],g['ligne']
def contour(im,ep):
    k=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*ep+1,2*ep+1)); A=np.pad(im,((ep,ep),(ep,ep),(0,0)))
    out=np.zeros_like(A); out[...,3]=cv2.dilate(A[...,3],k); out[...,:3]=(30,28,32); poser(out,A,0,0); return out
def ecrire(texte,couleurs='vert',bord=0,meme_hauteur=False,taille=1.0):
    if isinstance(couleurs,str): couleurs=[couleurs]
    morceaux=[];k=0
    for c in texte:
        if c==' ': morceaux.append(None); continue
        im,ligne=glyphe(c)
        if meme_hauteur and c.isupper():
            x0,y0,x1,y1=encre(im); s=P['hauteur_majuscule']/(y1-y0); im=cv2.resize(im,None,fx=s,fy=s,interpolation=cv2.INTER_AREA); ligne*=s
        im=couleur(im,couleurs[k%len(couleurs)]); k+=1
        if bord: im=contour(im,bord); ligne+=bord
        morceaux.append((im,ligne))
    asc=max(l for m in morceaux if m for _,l in [m]); desc=max(im.shape[0]-l for m in morceaux if m for im,l in [m])
    H=int(asc+desc)+4; W=sum((m[0].shape[1]-2*bord+P['interlettre']) if m else P['espace'] for m in morceaux)+2*bord+8
    can=np.zeros((H,W,4),np.uint8); x=4
    for m in morceaux:
        if m is None: x+=P['espace']; continue
        im,l=m; poser(can,im,x,int(round(asc-l))+2); x+=im.shape[1]-2*bord+P['interlettre']
    ys,xs=np.nonzero(can[...,3]>5); can=can[ys.min():ys.max()+1,xs.min():xs.max()+1]
    if taille!=1.0: can=cv2.resize(can,None,fx=taille,fy=taille,interpolation=cv2.INTER_AREA)
    return can
def fond(im,f=(236,240,244)):
    b=np.zeros(im.shape[:2]+(3,),np.uint8); b[:]=f; a=im[...,3:]/255; return (im[...,:3]*a+b*(1-a)).astype(np.uint8)
def pile(ims,f=(236,240,244),m=30):
    W=max(i.shape[1] for i in ims)+2*m; out=[]
    for i in ims:
        c=np.zeros((i.shape[0]+m,W,3),np.uint8); c[:]=f; c[m//2:m//2+i.shape[0],m:m+i.shape[1]]=fond(i,f); out.append(c)
    return np.vstack(out)


if __name__ == "__main__":
    # Exemple : python3 outils/ecrire_elena.py "Livre de potions" bleu /tmp/titre.png
    import sys
    texte = sys.argv[1] if len(sys.argv) > 1 else "Livre de potions"
    coul = sys.argv[2].split(",") if len(sys.argv) > 2 else "vert"
    sortie = sys.argv[3] if len(sys.argv) > 3 else "/tmp/texte_elena.png"
    cv2.imwrite(sortie, ecrire(texte, coul, bord=6 if "," in (sys.argv[2] if len(sys.argv) > 2 else "") else 0))
    print("écrit :", sortie)
