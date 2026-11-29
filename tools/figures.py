import matplotlib.pyplot as plt, numpy as np
from matplotlib.patches import FancyBboxPatch
a=np.genfromtxt("reports/trace.csv",delimiter=",")
fig,axes=plt.subplots(4,1,figsize=(9,5),sharex=True,layout="constrained")
for ax,col,label in zip(axes,[2,3,4,5],["Activation","Weight","Product","Accumulator"]):
 ax.step(a[:,0],a[:,col],where="post",color="#126a78");ax.set_ylabel(label);ax.axvspan(288,296,alpha=.10,color="green");ax.spines[["right","top"]].set_visible(False)
axes[-1].set_xlabel("Clock cycle from configuration start");fig.suptitle("MAC lane (0, 0) · first webcam tile · highlighted enabled interval")
fig.savefig("media/mac-waveform.png",dpi=160);plt.close()
fig,ax=plt.subplots(figsize=(10,3));ax.set(xlim=(0,10),ylim=(0,3));ax.axis("off")
for x,y,w,label in [(.1,1.9,2,"Weight FIFO"),(.1,.45,2,"Unified buffer"),(3.25,1.2,2,"256 × 256\nmatrix unit"),(6,1.2,1.7,"Accumulators"),(8.25,1.2,1.5,"Activation")]:
 ax.add_patch(FancyBboxPatch((x,y),w,.65,boxstyle="round,pad=.05",facecolor="#deedf0"));ax.text(x+w/2,y+.33,label,ha="center",va="center")
for x,y,u,v in [(2.2,2.2,3.2,1.7),(2.2,.8,3.2,1.4),(5.3,1.53,5.95,1.53),(7.75,1.53,8.2,1.53)]:
 ax.annotate("",(u,v),(x,y),arrowprops=dict(arrowstyle="->"))
ax.plot([9,9,1.1],[1.13,.17,.17],color="black",lw=1);ax.annotate("",(1.1,.42),(1.1,.14),arrowprops=dict(arrowstyle="->"))
ax.set_title("TPU v1 inference datapath • simplified redraw of Jouppi et al., Figure 1")
fig.savefig("media/tpu-v1.png",dpi=160,bbox_inches="tight")

