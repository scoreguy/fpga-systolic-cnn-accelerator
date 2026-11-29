from pathlib import Path
import argparse, hashlib,json,time
import numpy as np
from ai_edge_litert.interpreter import Interpreter,OpResolverType
import cv2
p=argparse.ArgumentParser();p.add_argument("models",type=Path); args=p.parse_args()
rgb=cv2.cvtColor(cv2.imread("media/hand-present.png")[:,12:652][:480],cv2.COLOR_BGR2RGB)
results={}
for name in ["model.tflite","palm_detection_lite.tflite"]:
 path=args.models/name
 i=Interpreter(model_path=str(path),experimental_op_resolver_type=OpResolverType.BUILTIN_REF,num_threads=1);i.allocate_tensors()
 d=i.get_input_details()[0];h,w=d["shape"][1:3]
 if name.startswith("palm"):
  a=cv2.resize(rgb,(w,round(rgb.shape[0]*w/rgb.shape[1])));im=np.zeros((h,w,3),np.uint8);start=(h-a.shape[0])//2;im[start:start+a.shape[0]]=a
  x=im.astype(np.float32)/255
 else:x=(cv2.resize(rgb,(w,h)).astype(np.int16)-128).astype(np.int8)
 i.set_tensor(d["index"],x[None]);i.invoke();ms=[]
 for _ in range(20):
  start=time.perf_counter();i.invoke();ms.append((time.perf_counter()-start)*1000)
 results[name]=dict(model_bytes=path.stat().st_size,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),median_ms=float(np.median(ms)),p95_ms=float(np.percentile(ms,95)))
print(json.dumps(results,indent=2));Path("reports/host.json").write_text(json.dumps(results,indent=2))
