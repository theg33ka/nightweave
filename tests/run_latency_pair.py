"""Loopback-only UDP delay harness: no network or Windows settings changed."""
import argparse, heapq, itertools, json, os, pathlib, select, socket, subprocess, time
def main():
 p=argparse.ArgumentParser()
 p.add_argument("--godot",required=True,type=pathlib.Path)
 p.add_argument("--output",required=True,type=pathlib.Path)
 p.add_argument("--delay-ms",type=float,default=90.)
 a=p.parse_args()
 root=pathlib.Path(__file__).resolve().parents[1]
 out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
 relay=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);relay.bind(("127.0.0.1",0));relay.setblocking(False)
 reserve=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);reserve.bind(("127.0.0.1",0));host=("127.0.0.1",reserve.getsockname()[1]);reserve.close()
 proxy=relay.getsockname()[1]
 env=os.environ.copy();env.update(TEMP=str(out),TMP=str(out))
 clients=None;queue=[];counter=itertools.count();procs=[];logs=[]
 def launch(role,port):
  log=(out/f"{role}.log").open("wb");logs.append(log)
  cmd=[str(a.godot),"--headless","--path",str(root),"--log-file",str(out/f"{role}-godot.log"),"--script","res://tests/r12_latency_peer.gd","--",role,str(port),str(out),"--qa-role=latency_fixture"]
  return subprocess.Popen(cmd,stdout=log,stderr=subprocess.STDOUT,env=env,creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
 try:
  procs.append(launch("host",host[1]))
  time.sleep(.6)
  procs.append(launch("client",proxy))
  end=time.monotonic()+25
  forwarded=0
  while time.monotonic()<end and any(proc.poll() is None for proc in procs):
   now=time.monotonic()
   while queue and queue[0][0]<=now:
    _,_,data,destination=heapq.heappop(queue);relay.sendto(data,destination);forwarded+=1
   timeout=min(.02,max(0.,queue[0][0]-now)) if queue else .02
   if select.select([relay],[],[],timeout)[0]:
    while True:
     try:data,source=relay.recvfrom(65536)
     except (BlockingIOError,ConnectionResetError):break
     if source==host:
      if clients is None:continue
      dest=clients
     else:
      if not source[0]=="127.0.0.1":continue
      if clients is None:clients=source
      if source!=clients:continue
      dest=host
     heapq.heappush(queue,(time.monotonic()+a.delay_ms/1000,next(counter),data,dest))
  if any(proc.poll() is None for proc in procs):raise RuntimeError("latency peer test timeout")
  result=json.loads((out/"client-result.json").read_text())
  logs_text=[(out/f"{role}.log").read_text(encoding="utf-8",errors="replace") for role in ("host","client")]
  for content in logs_text:print(content)
  print("relay forwarded",forwarded,"packets; configured RTT",2*a.delay_ms,"ms;",result)
  assert all(proc.returncode==0 for proc in procs) and result["pass"] and not any("SCRIPT ERROR:" in x or "\nERROR:" in x for x in logs_text)
 finally:
  for proc in procs:
   if proc.poll() is None:proc.terminate();proc.wait(timeout=5)
  relay.close()
  for log in logs:log.close()
if __name__=="__main__":main()
