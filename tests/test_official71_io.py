"""Exercise the real workers, HTTPS transport, ZIP checks and two storage layouts."""
import contextlib
import hashlib
import http.server
import io
import json
import os
from pathlib import Path
import ssl
import subprocess
import tempfile
import threading
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]
FETCH = ROOT / "port/r36sportsbrstore/bin/fetch.sh"
DRIVER = ROOT / "tests/fixtures/official71.lua"


@contextlib.contextmanager
def cards():
    # Hosted CI uses two actual, independent ext4 devices backed by disposable images.
    if os.environ.get("GITHUB_ACTIONS") != "true":
        with tempfile.TemporaryDirectory(prefix="store-card-", dir=ROOT.parent) as tmp:
            yield Path(tmp), None
        return
    with tempfile.TemporaryDirectory() as tmp, contextlib.ExitStack() as cleanup:
        base = Path(subprocess.check_output(["sudo", "mktemp", "-d", "/mnt/store-qa.XXXXXXXX"], text=True).strip())
        cleanup.callback(subprocess.run, ["sudo", "rmdir", str(base)], check=True)
        subprocess.run(["sudo", "chown", str(os.getuid()), str(base)], check=True)
        partitions = []
        for n in ("sd1", "sd2"):
            image = Path(tmp) / n
            with image.open("wb") as f:
                f.truncate(64 * 1024 * 1024)
            subprocess.run(["mkfs.ext4", "-q", "-F", str(image)], check=True)
            mount = base / n
            mount.mkdir()
            cleanup.callback(mount.rmdir)
            subprocess.run(["sudo", "mount", "-o", "loop", str(image), str(mount)], check=True)
            cleanup.callback(subprocess.run, ["sudo", "umount", str(mount)], check=True)
            subprocess.run(["sudo", "chown", str(os.getuid()), str(mount)], check=True)
            # Use a writable child. The mount itself is never an authorized game folder.
            data = mount / "roms"
            data.mkdir()
            partitions.append(data)
        yield tuple(partitions)


def check_live_writer(directory):
    path = directory / "owned.part"
    script = ('package.path="src/?.lua;"..package.path; '
              'local g=require("core.download_workspace"); '
              'assert(g.busy(os.getenv("STORE_QA_WORK"))==(os.getenv("STORE_QA_LIVE")=="1")); '
              'assert(not g.busy(os.getenv("STORE_QA_WORK").."2"))')
    with tempfile.TemporaryDirectory(prefix="r36s-pm-download.", dir="/tmp") as tmp:
        control = Path(tmp)
        (control/"target").write_text(str(path))
        process = subprocess.Popen(["sh", "-c", 'while :; do sleep .2; done', "writer", str(path)])
        try:
            (control/"pid").write_text(str(process.pid))
            for state in ("1", "0"):
                if state=="0":
                    process.terminate()
                    process.wait(timeout=5)
                subprocess.run(["luajit", "-e", script], cwd=ROOT, check=True,
                               env=dict(os.environ, STORE_QA_WORK=str(directory), STORE_QA_LIVE=state))
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=5)


def run():
    content = io.BytesIO()
    with zipfile.ZipFile(content, "w", zipfile.ZIP_STORED) as z:
        z.writestr("QA.sh", '#!/bin/sh\nGAMEDIR="/roms/ports/game"\n')
        z.writestr("game/data.txt", "real file")
        z.writestr("game/internal.sh", "#!/bin/sh\n")
    original = content.getvalue()
    digest = hashlib.sha256(original).hexdigest()

    def archive(files):
        buffer=io.BytesIO()
        with zipfile.ZipFile(buffer,"w",zipfile.ZIP_STORED) as z:
            for name,data in files.items():
                z.writestr(name,data)
        return buffer.getvalue()

    version="2026.12.11-1000"
    runtime=b"runtime bytes"
    runtime_zip=archive({"libs/fixture.squashfs":runtime})
    pm_files={name: b"fixture" for name in ("PortMaster/gptokeyb","PortMaster/7zzs.aarch64",
        "PortMaster/runtimes/love_11.5/love.aarch64","PortMaster/pugwash","PortMaster/harbourmaster",
        "PortMaster/control.txt","PortMaster/PortMaster.sh","PortMaster/mod_ArkOS.txt","PortMaster/funcs.txt",
        "PortMaster/device_info.txt","PortMaster/gamecontrollerdb.txt","PortMaster/utils/pmsplash.txt",
        "PortMaster/runtimes/love_11.5/love.txt","PortMaster/pylibs.zip")}
    pm_files["PortMaster/version"]=version.encode()
    pm_zip=archive(pm_files)
    class Handler(http.server.BaseHTTPRequestHandler):
        def send_file(self, head=False):
            body = original
            if self.path.endswith("/index.json"):
                md5=hashlib.md5(runtime).hexdigest() if "runtime_bad" not in self.path else "0"*32
                body=json.dumps({"utils":{"fixture.squashfs":{"md5":md5,"size":len(runtime)}}}).encode()
            elif self.path.endswith("/runtimes.zip"):
                body=runtime_zip
            elif self.path.endswith("/version.json"):
                base=f"https://localhost:{self.server.server_port}/"+self.path.split("/")[1]
                md5="0"*32 if "pm_bad" in self.path else hashlib.md5(pm_zip).hexdigest()
                body=json.dumps({"stable":{"version":version,"md5":md5,
                    "url":base+"/download/"+version+"/PortMaster.zip"}}).encode()
            elif self.path.endswith("/releases"):
                body=b"[]"
            elif self.path.endswith("/PortMaster.zip"):
                body=pm_zip
            if self.path == "/bad":
                body = body.replace(b"real file", b"bad! file")
            if self.path == "/partial" and not head:
                body = body[:len(body)//2]
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if not head:
                if self.path in ("/cancel", "/cancel_installed", "/supervisor_idle", "/supervisor_cancel"):
                    time.sleep(.8)
                try:
                    self.wfile.write(body)
                except (BrokenPipeError, ConnectionResetError, ssl.SSLError):
                    pass

        def do_HEAD(self):
            self.send_file(True)

        def do_GET(self):
            self.send_file()

        def log_message(self, *_):
            pass

    with cards() as (card, peer), tempfile.TemporaryDirectory() as tmp:
        check_live_writer(card)
        if peer:
            (peer/"ports").mkdir()
            (peer/"ports_scripts").mkdir()
        work = Path(tmp)
        cert, key = work/"cert.pem", work/"key.pem"
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                        "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost",
                        "-days", "1", "-keyout", str(key), "-out", str(cert)],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        with http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
            tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            tls.load_cert_chain(cert, key)
            server.socket = tls.wrap_socket(server.socket, server_side=True)
            loop = threading.Thread(target=server.serve_forever, daemon=True)
            loop.start()
            helper = work/"fixture-fetch.sh"
            helper.write_text("""#!/bin/sh
if [ "$1" != get ]; then exec sh "$STORE_QA_FETCH" "$@"; fi
sh "$STORE_QA_FETCH" "$@" || exit $?
case "$2" in
  */missing|*/supervisor|*/PortMaster.zip|*/runtimes.zip)
    # Fault injection: terminate only this fixture's immediate supervisor and
    # drop the first acknowledgement, after the real HTTPS transfer completed.
    rm -f -- "$5"; kill -KILL "$PPID" ;;
  */badrc|*/supervisor_badrc) printf '23\\n' > "$5";;
esac
""")
            env = dict(os.environ, CURL_CA_BUNDLE=str(cert), STORE_QA_FETCH=str(FETCH),
                       NO_PROXY="localhost,127.0.0.1", no_proxy="localhost,127.0.0.1")
            for layout in ("classic", "split", "manual"):
                split = layout != "classic"
                case = card / layout
                case.mkdir()
                games = case/("Game Data" if layout=="manual" else "ports")
                scripts = case/("Menu Launchers" if layout=="manual" else "ports_scripts") if split else games
                games.mkdir()
                if split:
                    scripts.mkdir()
                (games/"nested").mkdir()
                (case/"outside").mkdir()
                (case/"outside/QA.sh").write_text("keep")
                (case/"alias").symlink_to(case/"outside", target_is_directory=True)

                def check(action):
                    sha = "-" if action=="bad" else "0"*64 if action=="wronghash" else digest
                    args = ["luajit", str(DRIVER), str(case), str(games), str(scripts), action,
                            f"https://localhost:{server.server_port}/{action}", str(helper),sha,str(len(original))]
                    if peer:
                        args.append(str(peer))
                    base=f"https://localhost:{server.server_port}/{action}"
                    local_env=dict(env,R36SBR_PM_RELEASES=base,R36SBR_PM_API=base+"/releases")
                    result = subprocess.run(args, cwd=ROOT, env=local_env, text=True, stdout=subprocess.PIPE,
                                            stderr=subprocess.STDOUT, timeout=45)
                    assert result.returncode == 0, f"{action}: {result.stdout}"

                if layout=="classic":
                    for manager_test in ("runtime_bad","runtime_ok","pm_bad","pm_ok"):
                        check(manager_test)
                check("map")
                check("launcher")
                for action in ("partial","bad","badrc","wronghash","cancel","supervisor","supervisor_badrc","supervisor_cancel","supervisor_idle","missing"):
                    check(action)
                check("cancel_installed")
                check("remove")
                assert not (scripts/"QA.sh").exists() and not (games/"game").exists()
                check("retry_install")
                check("remove_external")
                assert not (scripts/"QA.sh").exists() and not (games/"game").exists()
                assert (games/"images/other-port.png").read_text()=="unrelated artwork"
                check("normal")
                if split:
                    check("guard")
                    scripts.unlink()
                    scripts.with_name(scripts.name+".saved").rename(scripts)
                check("restore")
                print("PASS real HTTPS, recovery, corrupt/partial/cancel, persisted paths, install/remove:",case.name)
            server.shutdown()
            loop.join()


if __name__ == "__main__":
    run()
