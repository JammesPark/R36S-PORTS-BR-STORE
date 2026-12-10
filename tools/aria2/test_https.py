#!/usr/bin/env python3
"""Local real HTTPS tests on ARM64. No external game downloads."""
import os, pathlib, ssl, subprocess, sys, tempfile, threading, time, resource, hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

binary=str(pathlib.Path(sys.argv[1]).resolve())
payload=b"0123456789abcdef"*2097152
plain_hits=[]
class Plain(BaseHTTPRequestHandler):
    def do_GET(self):
        plain_hits.append(self.path)
        self.send_response(200);self.send_header("Content-Length","1");self.end_headers();self.wfile.write(b"x")
    def log_message(self,*a):pass
plain=ThreadingHTTPServer(("127.0.0.1",0),Plain)
class TLS(BaseHTTPRequestHandler):
    def log_message(self,*a):pass
    def do_GET(self):
        if self.path=="/downgrade":
            self.send_response(302)
            self.send_header("Location",f"http://127.0.0.1:{plain.server_port}/data")
            self.send_header("Content-Length","0")
            self.end_headers();return
        if self.path!="/data":
            self.send_error(404);return
        start,end=0,len(payload)-1
        r=self.headers.get("Range")
        if r:
            a,b=r.removeprefix("bytes=").split("-",1)
            start=int(a);end=min(int(b) if b else end,end)
        self.send_response(206 if r else 200)
        self.send_header("Accept-Ranges","bytes")
        self.send_header("Content-Length",str(end-start+1))
        if r:self.send_header("Content-Range",f"bytes {start}-{end}/{len(payload)}")
        self.end_headers()
        try:self.wfile.write(payload[start:end+1])
        except (BrokenPipeError,ConnectionResetError,ssl.SSLError):pass
with tempfile.TemporaryDirectory() as td:
    d=pathlib.Path(td);crt=d/"test.crt";key=d/"test.key"
    subprocess.run(["openssl","req","-x509","-nodes","-newkey","rsa:2048","-days","1","-subj","/CN=localhost","-addext","subjectAltName=DNS:localhost,IP:127.0.0.1","-keyout",str(key),"-out",str(crt)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    tls=ThreadingHTTPServer(("127.0.0.1",0),TLS)
    ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);ctx.load_cert_chain(crt,key)
    tls.socket=ctx.wrap_socket(tls.socket,server_side=True)
    for server in (plain,tls):threading.Thread(target=server.serve_forever,daemon=True).start()
    def run(name,path,trust,connections=2):
        args=[binary,"--no-conf=true","--enable-rpc=false","--check-certificate=true","--no-netrc=true","--file-allocation=none","--auto-file-renaming=false","--allow-overwrite=false","--max-tries=1","--connect-timeout=5","--timeout=5","--max-connection-per-server="+str(connections),"--split="+str(connections),"--min-split-size=8M","--dir="+td,"--out="+name]
        if trust:args+=["--ca-certificate="+str(crt)]
        args+=["--",f"https://127.0.0.1:{tls.server_port}/{path}"]
        return subprocess.run(args,env=dict(os.environ,no_proxy="127.0.0.1",NO_PROXY="127.0.0.1",OPENSSL_CONF="/dev/null",OPENSSL_MODULES="/nonexistent"),timeout=35,capture_output=True,text=True)
    try:
        good=run("good","data",True)
        assert good.returncode==0,good.stdout+good.stderr
        assert (d/"good").read_bytes()==payload
        bad=run("bad","data",False)
        assert bad.returncode!=0,bad.stdout+bad.stderr
        downgrade=run("downgrade","downgrade",True)
        assert downgrade.returncode!=0 and not plain_hits,(downgrade.stdout,plain_hits)
        print("PASS real ARM64 HTTPS, rejected untrusted certificate, rejected HTTP downgrade")
        expected=hashlib.sha256(payload).hexdigest()
        for connections in (1,2,4):
            before=resource.getrusage(resource.RUSAGE_CHILDREN)
            started=time.monotonic()
            name="bench-"+str(connections)
            result=run(name,"data",True,connections)
            elapsed=time.monotonic()-started
            after=resource.getrusage(resource.RUSAGE_CHILDREN)
            assert result.returncode==0,result.stdout+result.stderr
            assert hashlib.sha256((d/name).read_bytes()).hexdigest()==expected
            cpu=after.ru_utime+after.ru_stime-before.ru_utime-before.ru_stime
            print(f"BENCH local HTTPS: connections={connections} seconds={elapsed:.3f} MiB/s={len(payload)/1048576/elapsed:.2f} CPU_seconds={cpu:.3f} peak_child_RSS_KiB_cumulative={after.ru_maxrss}",flush=True)
    finally:
        tls.shutdown();plain.shutdown();tls.server_close();plain.server_close()
