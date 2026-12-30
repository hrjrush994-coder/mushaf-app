from PIL import Image
import numpy as np, glob, collections
from scipy import ndimage
base='/home/hatch/workspace/mushaf-app/shawahid/.scratch-khalaf5/'
for pg in range(82,102):
 im=np.asarray(Image.open(f'{base}p{pg}-{pg:03d}.jpg').convert('RGB')).astype(int)
 h,w,_=im.shape
 crop=im[int(h*.12):int(h*.83), int(w*.07):int(w*.93)]
 R,G,B=crop[:,:,0],crop[:,:,1],crop[:,:,2]
 masks={
 'M':(R>150)&(B>100)&(G<130),
 'B':(B>120)&(R<110)&(G<140),
 'R':(R>150)&(G<110)&(B<110),
 'C':(G>130)&(B>130)&(R<140),
 'O':(R>180)&(G>70)&(G<190)&(B<90),
 }
 out=[]
 for k,m in masks.items():
  # dilate to join letter parts/diacritics: structure 9x15?
  d=ndimage.binary_dilation(m, structure=np.ones((7,13)))
  lab,n=ndimage.label(d)
  comps=[]
  for i in range(1,n+1):
   ys,xs=np.where((lab==i)&m)
   if len(ys)<8: continue
   comps.append((round(ys.mean()),round(xs.mean()),len(ys),int(xs.min()),int(xs.max()),int(ys.min()),int(ys.max())))
  comps.sort()
  out.append(f"{k}={len(comps)}")
  #print(pg,k,comps)
 print(pg,' '.join(out))
