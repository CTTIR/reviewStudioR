"""Check the installed R client against real bounded and oversized HTTP streams.

Uses loopback synthetic responses only. Requires Rscript and an installed
reviewStudioR; set R_LIBS to select the package library being verified.
"""
import json
import subprocess
import tempfile
import threading
import time
import zlib
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
from pathlib import Path


class Handler(BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1'

    def log_message(self,*args):pass

    def do_GET(self):
        try:
            mode=self.server.mode
            if mode.startswith('declared'):
                is_pdf=mode=='declared-download'
                self.send_response(200)
                self.send_header('Content-Type','application/pdf' if is_pdf else 'application/json')
                self.send_header('Content-Length',str((512 if is_pdf else 64)*1024**2+1))
                self.end_headers();self.wfile.write(b'%PDF-fixture' if is_pdf else b'{');self.wfile.flush()
                self.server.stop.wait(15)
                self.close_connection=True
            elif mode=='gzip':
                self.send_response(200);self.send_header('Content-Type','application/json')
                self.send_header('Content-Encoding','gzip');self.send_header('Connection','close');self.end_headers()
                compressor=zlib.compressobj(1,wbits=31)
                self.wfile.write(compressor.compress(b'{"status":"ok","padding":"'))
                for _ in range(65):self.wfile.write(compressor.compress(b'x'*1024**2))
                self.wfile.write(compressor.flush(zlib.Z_SYNC_FLUSH));self.wfile.flush()
                # The decoded limit must reject before this incomplete stream times out.
                self.server.stop.wait(15);self.close_connection=True
            elif mode=='chunked':
                self.send_response(200);self.send_header('Content-Type','application/json')
                self.send_header('Transfer-Encoding','chunked');self.end_headers()
                for chunk in [b'{"status":"ok","padding":"']+[b'x'*1024**2]*80+[b'"}']:
                    self.wfile.write(f'{len(chunk):x}\r\n'.encode()+chunk+b'\r\n');self.wfile.flush()
                    self.server.sent+=len(chunk);time.sleep(.01)
                self.wfile.write(b'0\r\n\r\n')
            elif mode=='race-download':
                self.server.target.write_bytes(b'concurrent-user-file')
                body=b'%PDF-synthetic-fixture'
                self.send_response(200);self.send_header('Content-Type','application/pdf')
                self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body)
            else:
                body=b'{"status":"ok"}'
                self.send_response(200);self.send_header('Content-Type','application/json')
                self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body)
        except (BrokenPipeError,ConnectionResetError):pass


def main():
    servers=[]
    try:
        for mode in ('normal','declared-json','declared-download','chunked','gzip','race-download'):
            server=ThreadingHTTPServer(('127.0.0.1',0),Handler)
            server.daemon_threads=True;server.mode=mode;server.sent=0;server.stop=threading.Event()
            threading.Thread(target=server.serve_forever,daemon=True).start();servers.append(server)
        source=r'''
library(reviewStudioR)
cat("Testing installed reviewStudioR",as.character(utils::packageVersion("reviewStudioR")),"\n")
urls <- commandArgs(TRUE)
check_error <- function(expr) {
  error <- tryCatch({force(expr); NULL}, error=identity)
  stopifnot(inherits(error,"rs_response_too_large"))
}
connect <- function(i) rs_connect(urls[i],"synthetic-resource-fixture",timeout=3)
stopifnot(identical(rs_health(connect(1))$status,"ok"))
check_error(rs_health(connect(2)))
target <- tempfile(fileext=".pdf")
writeBin(charToRaw("existing-user-file"),target)
check_error(rs_download_original(connect(3),"0000000000000000","fixture",target,overwrite=TRUE))
stopifnot(identical(readBin(target,"raw",100),charToRaw("existing-user-file")))
unlink(target)
check_error(rs_health(connect(4)))
check_error(rs_health(connect(5)))
race <- tryCatch({rs_download_original(connect(6),"0000000000000000","fixture",urls[7]);NULL},error=identity)
stopifnot(inherits(race,"rs_file_error"),identical(readBin(urls[7],"raw",100),charToRaw("concurrent-user-file")))
cat("Installed-client declared, chunked and gzip limits; atomic overwrite and no-clobber checks passed.\n")
'''
        with tempfile.TemporaryDirectory(prefix='rs-limits-') as temporary:
            script=Path(temporary)/'limits.R';script.write_text(source)
            target=Path(temporary)/'race.pdf';servers[-1].target=target
            subprocess.run(['Rscript','--vanilla',str(script),*[f'http://127.0.0.1:{s.server_port}' for s in servers],str(target)],check=True,timeout=45)
        sent=servers[3].sent
        if sent>=70*1024**2:raise AssertionError('The client consumed the complete oversized chunked response')
        print(json.dumps({'chunked_bytes_sent_before_disconnect':sent,'chunked_body_bytes_available':80*1024**2,'public_interface_checks':'passed'}))
    finally:
        for server in servers:server.stop.set();server.shutdown();server.server_close()


if __name__=='__main__':main()
