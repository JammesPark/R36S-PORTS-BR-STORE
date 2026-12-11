#!/usr/bin/env python3
"""Verify system discovery using real executables and a private HTTPS fixture."""
import http.server
import os
from pathlib import Path
import shutil
import ssl
import subprocess
import sys
import tempfile
import threading

ROOT = Path(__file__).resolve().parents[2]/"port/r36sportsbrstore/bin"


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Length", "12")
        self.end_headers()
        self.wfile.write(b"native check")

    def log_message(self, *_):
        pass


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    for name in ("fetch.sh", "aria2_https_probe.py"):
        shutil.copy(ROOT/name, root/name)
    key, crt=root/"test.key", root/"test.crt"
    subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-nodes","-days","1",
                    "-subj","/CN=localhost","-addext","subjectAltName=DNS:localhost",
                    "-keyout",str(key),"-out",str(crt)],check=True,capture_output=True)
    with http.server.ThreadingHTTPServer(("127.0.0.1",0),Handler) as server:
        ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(crt,key)
        server.socket=ctx.wrap_socket(server.socket,server_side=True)
        thread=threading.Thread(target=server.serve_forever,daemon=True)
        thread.start()
        for index,exe in enumerate(sys.argv[1:]):
            native=root/"aria2c"
            native.unlink(missing_ok=True)
            native.symlink_to(Path(exe).resolve())
            env=dict(os.environ,PATH=str(root)+":"+os.environ["PATH"],CURL_CA_BUNDLE=str(crt),
                     no_proxy="localhost,127.0.0.1",NO_PROXY="localhost,127.0.0.1",
                     OPENSSL_CONF="/dev/null",OPENSSL_MODULES="/nonexistent")
            result=subprocess.run([sys.executable,str(root/"aria2_https_probe.py"),str(native)],
                                  env=env,capture_output=True,timeout=45)
            accepted=result.returncode==0
            if index==0:
                assert accepted, "verified ARM64 binary installed on PATH must qualify as native"
            out=root/f"payload-{index}"
            # The private fixture CA is trusted by curl only. A selected native
            # binary must reject it before the wrapper safely restarts with curl.
            p=subprocess.run(["sh",str(root/"fetch.sh"),"get",f"https://localhost:{server.server_port}/data",
                              str(out),str(root/"pid"),str(root/"rc"),"10","2"],
                             env=env,capture_output=True,text=True,timeout=60,check=True)
            assert ("downloader=aria2-system" in p.stdout)==accepted,p.stdout
            assert out.read_bytes()==b"native check" and (root/"rc").read_text().strip()=="0"
            print("PASS native executable",index,"eligible" if accepted else "TLS fallback")
        server.shutdown()
        thread.join()
