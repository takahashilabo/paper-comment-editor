#!/usr/bin/env python3
"""ローカル専用の小さなサーバー。ページ配信と DOCX→PDF 変換(Word/LibreOffice)を担当。
127.0.0.1 のみで待ち受け。変換用の一時ファイルは work/ に置き、変換後に削除する。"""
import http.server, subprocess, os, sys, re, glob, webbrowser, threading, json, shutil
from urllib.parse import urlparse, parse_qs
ROOT = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(ROOT, "work")
PORT = int(os.environ.get("PORT", 8765))
os.makedirs(WORK, exist_ok=True)
os.environ["PATH"] += ":" + os.path.expanduser("~/.local/bin") + ":/opt/homebrew/bin:/usr/local/bin"
lock = threading.Lock()

class H(http.server.BaseHTTPRequestHandler):
    def _ok(self):
        o = self.headers.get("Origin")
        return o is None or re.match(r"^http://(localhost|127\.0\.0\.1)(:\d+)?$", o)
    def _send(self, code, body=b"", ctype="text/plain; charset=utf-8"):
        self.send_response(code); self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        p = urlparse(self.path).path
        if p == "/ping": return self._send(200, b"ok")
        if p in ("/", "/index.html"):
            return self._send(200, open(os.path.join(ROOT, "index.html"), "rb").read(), "text/html; charset=utf-8")
        self._send(404, b"not found")
    def do_POST(self):
        u = urlparse(self.path)
        if u.path == "/claude": return self._claude()
        if u.path != "/convert" or not self._ok(): return self._send(403, b"forbidden")
        q = parse_qs(u.query)
        name = re.sub(r"[^\w.\-]", "_", os.path.basename(q.get("name", ["in.docx"])[0])) or "in.docx"
        if not name.lower().endswith(".docx"): name += ".docx"
        engine = q.get("engine", ["word"])[0]
        data = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        src = os.path.join(WORK, name); pdf = src[:-5] + ".pdf"
        with lock:
            try:
                open(src, "wb").write(data)
                cmd = [os.path.join(ROOT, "docx2pdf")] + (["--lo"] if engine == "lo" else []) + [src]
                r = subprocess.run(cmd, capture_output=True, text=True, timeout=240)
                if not os.path.exists(pdf):
                    return self._send(500, (r.stdout + r.stderr).encode())
                self._send(200, open(pdf, "rb").read(), "application/pdf")
            except subprocess.TimeoutExpired:
                self._send(504, "タイムアウト（Wordの許可ダイアログが出ていないか確認してください）".encode())
            finally:
                for f in glob.glob(os.path.join(WORK, "*")) + glob.glob(os.path.join(WORK, "~$*")):
                    try: os.remove(f)
                    except OSError: pass
    def _claude(self):
        """claude -p を呼ぶ（ログイン済みのClaude Codeを使うのでAPIキー不要）。ツールは全て無効。"""
        if not self._ok(): return self._send(403, b"forbidden")
        exe = shutil.which("claude") or os.path.expanduser("~/.local/bin/claude")
        if not os.path.exists(exe): return self._send(500, "claude コマンドが見つかりません".encode())
        req = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
        sid = (req.get("session") or "").strip()
        cwd = os.path.expanduser((req.get("cwd") or "").strip()) or WORK
        if sid:
            # 既存セッションを複製(--fork-session)して続きとして実行。元のセッションは変更されない
            cmd = [exe, "-p", "--output-format", "json", "--tools", "", "--resume", sid, "--fork-session"]
        else:
            system = req.get("system", "")
            pol = os.path.join(ROOT, "policy.md")  # 指導方針ファイルがあれば追記
            if os.path.exists(pol): system += "\n\n# 指導方針（必ず従う）\n" + open(pol, encoding="utf-8").read()
            cmd = [exe, "-p", "--output-format", "json", "--tools", "", "--no-session-persistence", "--system-prompt", system]
        if req.get("model"): cmd += ["--model", req["model"]]
        try:
            r = subprocess.run(cmd, input=req.get("text", ""), capture_output=True, text=True, timeout=600, cwd=cwd)
            j = json.loads(r.stdout)
            if j.get("is_error") or "result" not in j: return self._send(500, str(j.get("result")).encode())
            self._send(200, json.dumps({"result": j.get("result", "")}, ensure_ascii=False).encode(), "application/json; charset=utf-8")
        except Exception as e:
            self._send(500, f"{e}\n{locals().get('r') and r.stdout[-500:]}{locals().get('r') and r.stderr[-500:]}".encode())
    def log_message(self, *a): pass

if __name__ == "__main__":
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H)
    url = f"http://localhost:{PORT}/"
    print("起動しました:", url, "\n終了は Ctrl+C またはこのウィンドウを閉じる")
    if not os.environ.get("NOBROWSER"): threading.Timer(0.5, lambda: webbrowser.open(url)).start()
    try: srv.serve_forever()
    except KeyboardInterrupt: pass
