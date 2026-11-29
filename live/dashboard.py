from pathlib import Path
import os, sys, subprocess, time, shutil, tkinter as tk
from tkinter import ttk
HERE=Path(__file__).resolve().parent
os.chdir(HERE)
assets=HERE.parent/"models"
sys.path.insert(0,str(assets/"deps"))
import cv2
import numpy as np
from ai_edge_litert.interpreter import Interpreter, OpResolverType
BIN=Path(os.environ.get("VIVADO_BIN", str(Path(shutil.which("vivado.bat") or "vivado.bat").resolve().parent)))
def model(name, reference=False):
    opts=dict(experimental_preserve_all_tensors=True,experimental_op_resolver_type=OpResolverType.BUILTIN_REF) if reference else {}
    m=Interpreter(model_path=str(assets/name),num_threads=2,**opts)
    m.allocate_tensors()
    return m
vww=model("model.tflite",True)
palm=model("palm_detection_lite.tflite")
op=vww._get_ops_details()[2]
anchors=np.array([((x+.5)/grid,(y+.5)/grid) for grid,reps in [(24,2),(12,6)] for y in range(grid) for x in range(grid) for _ in range(reps)])
def detect(rgb):
    data=cv2.resize(rgb,(96,96)).astype(np.int16)-128
    vww.set_tensor(vww.get_input_details()[0]["index"],data[None].astype(np.int8))
    vww.invoke()
    d=vww.get_output_details()[0]
    scale,zero=d["quantization"]
    person=(int(vww.get_tensor(d["index"])[0,1])-zero)*scale
    h,w=rgb.shape[:2]; ratio=192/max(h,w)
    small=cv2.resize(rgb,(round(w*ratio),round(h*ratio)))
    y=(192-small.shape[0])//2; x=(192-small.shape[1])//2
    pad=np.zeros((192,192,3),np.float32)
    pad[y:y+small.shape[0],x:x+small.shape[1]]=small/255.
    palm.set_tensor(palm.get_input_details()[0]["index"],pad[None]); palm.invoke()
    outputs={int(t["shape"][-1]):palm.get_tensor(t["index"])[0] for t in palm.get_output_details()}
    scores=outputs[1].ravel(); idx=int(scores.argmax())
    hand=1/(1+np.exp(-np.clip(float(scores[idx]),-80,80)))
    cx,cy=anchors[idx]*192+outputs[18][idx,:2]
    bw,bh=outputs[18][idx,2:4]
    if hand>=.5:
        corners=np.array([(cx-bw/2-x,cy-bh/2-y),(cx+bw/2-x,cy+bh/2-y)])/ratio
        p,q=corners.astype(int)
        cv2.rectangle(rgb,tuple(p),tuple(q),(75,250,135),3)
        cv2.putText(rgb,"Hand",tuple(p),(cv2.FONT_HERSHEY_SIMPLEX),.7,(75,250,135),2)
    return person,hand
def ppm(rgb):
    h,w=rgb.shape[:2]
    return tk.PhotoImage(data=f"P6\n{w} {h}\n255\n".encode()+rgb.tobytes(),format="PPM")
def hexfile(name,v):
    np.savetxt(name,v.reshape(-1).view(np.uint8),fmt="%02x")
class Demo:
    def __init__(self):
        self.root=tk.Tk(); self.root.title("Live edge AI • webcam and Vivado")
        self.cam=cv2.VideoCapture(0,cv2.CAP_DSHOW)
        if not self.cam.isOpened(): raise RuntimeError("Camera unavailable")
        self.video=ttk.Label(self.root); self.video.grid(row=0,column=0,rowspan=7,padx=8)
        self.info=tk.StringVar(); self.status=tk.StringVar(value="Waiting for webcam")
        ttk.Label(self.root,textvariable=self.info,font=("Segoe UI",16)).grid(row=0,column=1,sticky="w")
        ttk.Label(self.root,text="Vivado • person CNN / first 1×1 layer",font=("Segoe UI",13)).grid(row=1,column=1,sticky="w")
        self.preview=ttk.Label(self.root); self.preview.grid(row=2,column=1)
        ttk.Label(self.root,textvariable=self.status,font=("Consolas",11),width=44).grid(row=3,column=1,padx=10)
        self.auto=tk.BooleanVar(value=True)
        ttk.Checkbutton(self.root,text="Sample latest frame for RTL replay",variable=self.auto).grid(row=4,column=1,sticky="w")
        self.wave=ttk.Button(self.root,text="Open verified MAC waveform in Vivado",command=self.open_wave,state="disabled")
        self.wave.grid(row=5,column=1,pady=8)
        self.proc=None; self.next=0; self.frame=0; self.last=""; self.viewer=None
        self.root.protocol("WM_DELETE_WINDOW",self.close)
        self.root.after(10,self.tick); self.root.mainloop()
    def start(self,rgb):
        hexfile("x.hex",vww.get_tensor(op["inputs"][0])); hexfile("output.hex",vww.get_tensor(op["outputs"][0]))
        Path("progress.csv").write_text(""); self.frame_id=self.frame
        self.thumb=ppm(cv2.resize(rgb,(160,120))); self.preview.configure(image=self.thumb)
        self.trace=open("run_console.log","w")
        self.proc=subprocess.Popen([str(BIN/"xsim.bat"),"live_top","-tclbatch","record.tcl","-wdb","live.wdb","-log","live.log"],stdout=self.trace,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
        self.last="Starting Vivado"; self.status.set(f"Sampled frame {self.frame_id}\n{self.last}")
    def poll(self):
        if not self.proc:return
        try:
            lines=Path("progress.csv").read_text().splitlines()
            if lines:
                c,m,a,w,p=map(int,lines[-1].split(","))
                self.last=f"Cycles {c:,} / 147,728\nMACs   {m:,} / 294,912\nLane 0 sample: {a} × {w} = {p}"
        except (OSError,ValueError): pass
        self.status.set(f"Sampled frame {self.frame_id}\n{self.last}")
        if self.proc.poll() is not None:
            self.trace.close()
            passed="PASS spacing" in Path("run_console.log").read_text(errors="replace") and "294912" in Path("progress.csv").read_text().splitlines()[-1] if lines else False
            self.status.set(self.status.get()+("\nVerified 36,864 output bytes" if passed else "\nReplay failed • see run_console.log"))
            if passed:
                shutil.copyfile("live.wdb","verified.wdb");self.wave.configure(state="normal")
                Path("verified.txt").write_text(f"frame {self.frame_id}\n{self.last}\nPASS")
            self.next=time.monotonic()+5;self.proc=None
    def open_wave(self):
        if self.viewer and self.viewer.poll() is None:return
        shutil.copyfile("verified.wdb","viewer.wdb")
        self.viewer=subprocess.Popen([str(BIN/"vivado.bat"),"-mode","gui","-source","view.tcl"],creationflags=subprocess.CREATE_NO_WINDOW)
    def tick(self):
        self.poll()
        ok,bgr=self.cam.read()
        if ok:
            self.frame+=1
            rgb=cv2.cvtColor(bgr,cv2.COLOR_BGR2RGB)
            person,hand=detect(rgb)
            self.info.set(f"Person {'detected' if person>=.5 else 'not detected'}   {person:.0%}\nHand {'detected' if hand>=.5 else 'not detected'}   {hand:.0%}")
            self.photo=ppm(cv2.resize(rgb,(640,480))); self.video.configure(image=self.photo)
            if self.proc is None and self.auto.get() and time.monotonic()>=self.next:self.start(rgb)
        else:self.info.set("Camera frame unavailable")
        self.root.after(15,self.tick)
    def close(self):
        self.cam.release();self.root.destroy()
if __name__=="__main__": Demo()

