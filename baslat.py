"""
Mermer ERP — tek komutla başlatma

    python3 baslat.py

1. SQL Server Docker konteynerini başlatır (çalışmıyorsa)
2. Veritabanı bağlantısını dener
3. API sunucusunu açar ve tarayıcıda uygulamayı kendiliğinden açar
"""
import shutil
import subprocess
import sys
import threading
import time
import webbrowser

import uvicorn

from db_connection import get_connection

KONTEYNER = "sql_server_2022"
ADRES = "http://127.0.0.1:8000"


def docker_baslat():
    if not shutil.which("docker"):
        print("• Docker bulunamadı; SQL Server'ın zaten çalıştığı varsayılıyor.")
        return
    r = subprocess.run(["docker", "start", KONTEYNER], capture_output=True, text=True)
    if r.returncode == 0:
        print(f"• Docker konteyneri hazır: {KONTEYNER}")
    else:
        print(f"• Konteyner başlatılamadı ({r.stderr.strip() or 'bilinmeyen hata'}). Docker Desktop açık mı?")


def veritabani_bekle(deneme=15):
    for i in range(deneme):
        try:
            get_connection().close()
            print("• Veritabanı bağlantısı tamam: MermerUretimVT")
            return True
        except Exception:  # noqa: BLE001
            time.sleep(2)  # SQL Server konteyneri ilk açılışta birkaç saniye ister
    print("✗ Veritabanına bağlanılamadı. Kurulum yapılmadıysa önce:  python3 kurulum.py")
    return False


if __name__ == "__main__":
    docker_baslat()
    if not veritabani_bekle():
        sys.exit(1)
    threading.Timer(1.5, lambda: webbrowser.open(ADRES)).start()
    print(f"• Uygulama açılıyor: {ADRES}   (kapatmak için Ctrl+C)")
    uvicorn.run("api:app", host="127.0.0.1", port=8000, log_level="warning")
