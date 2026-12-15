"""
Mermer ERP — veritabanı kurulum betiği
--------------------------------------
database/ klasöründeki .sql dosyalarını sırayla çalıştırır, GO satırlarından
böler ve sonunda bir doğrulama özeti basar. Çıktının tamamı kurulum_log.txt
dosyasına da yazılır.

Kullanım:
    docker start sql_server_2022
    source venv/bin/activate
    python3 kurulum.py            # 00-06 (kurulum + örnek veri + güvenlik)
    python3 kurulum.py --demo     # ayrıca 08 demo senaryosunu çalıştırır
"""
import re
import sys
import time
from pathlib import Path

from db_connection import get_connection, hata_mesaji

KLASOR = Path(__file__).parent / "database"
KURULUM = ["00_veritabani.sql", "01_tablolar.sql", "02_fonksiyonlar_viewlar.sql",
           "03_prosedurler.sql", "04_triggerlar.sql", "05_ornek_veri.sql", "06_guvenlik.sql"]

log = open(Path(__file__).parent / "kurulum_log.txt", "w", encoding="utf-8", buffering=1)


def yaz(*a):
    metin = " ".join(str(x) for x in a)
    print(metin)
    log.write(metin + "\n")


def mesaj_yakala(conn):
    """T-SQL PRINT çıktılarını ekrana aktarır (pymssql iç bağlantısı üzerinden)."""
    try:
        conn._conn.set_msghandler(lambda state, sev, srv, proc, line, msg:
                                  yaz("   ", msg.decode() if isinstance(msg, bytes) else msg)
                                  if sev <= 10 else None)
    except Exception:  # noqa: BLE001
        pass


def calistir(conn, dosya: str) -> bool:
    metin = (KLASOR / dosya).read_text(encoding="utf-8")
    partiler = [p for p in re.split(r"^\s*GO\s*;?\s*$", metin, flags=re.M | re.I) if p.strip()]
    t0 = time.time()
    cur = conn.cursor()
    for i, parti in enumerate(partiler, 1):
        try:
            cur.execute(parti)
            while True:  # sonuç kümelerini tüket
                try:
                    if cur.description:
                        cur.fetchall()
                except Exception:  # noqa: BLE001
                    pass
                if not cur.nextset():
                    break
        except Exception as e:  # noqa: BLE001
            satir = parti.strip().splitlines()[0][:90]
            yaz(f"  ✗ {dosya} — parti {i} HATA: {hata_mesaji(e)}")
            yaz(f"    parti başı: {satir}")
            return False
    yaz(f"  ✓ {dosya}  ({len(partiler)} parti, {time.time() - t0:.1f} sn)")
    return True


def ozet():
    conn = get_connection()
    cur = conn.cursor()
    yaz("\n--- Tablo satır sayıları ---")
    cur.execute("""SELECT t.name, SUM(p.rows) FROM sys.tables t
                   JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
                   GROUP BY t.name ORDER BY t.name""")
    for ad, n in cur.fetchall():
        yaz(f"  {ad:<16}{n:>6}")
    yaz("\n--- Veritabanı nesneleri ---")
    cur.execute("""SELECT type_desc, COUNT(*) FROM sys.objects
                   WHERE is_ms_shipped = 0 AND type IN ('U','V','P','FN','IF','TF','TR','SO')
                   GROUP BY type_desc ORDER BY 2 DESC""")
    for tur, n in cur.fetchall():
        yaz(f"  {tur:<35}{n:>4}")
    yaz("\n--- Durum dağılımları ---")
    for tablo in ("Bloklar", "Plakalar", "Kasalar", "Siparisler"):
        cur.execute(f"SELECT Durum, COUNT(*) FROM dbo.{tablo} GROUP BY Durum")
        yaz(f"  {tablo}: " + ", ".join(f"{d}={n}" for d, n in cur.fetchall()))
    yaz("\n--- Dashboard özeti (sp_DashboardOzet) ---")
    cur.execute("EXEC dbo.sp_DashboardOzet")
    satir = cur.fetchone()
    for (ad, *_), v in zip(cur.description, satir):
        yaz(f"  {ad:<22}{v}")
    yaz("\n--- Giriş testi ---")
    for k, s in (("admin", "1234"), ("admin", "yanlis"), ("x' OR '1'='1", "x' OR '1'='1")):
        try:
            cur.execute("EXEC dbo.sp_KullaniciGiris @KullaniciAdi=%s, @Sifre=%s", (k, s))
            yaz(f"  {k!r:<18} -> giriş başarılı: {cur.fetchone()}")
        except Exception as e:  # noqa: BLE001
            yaz(f"  {k!r:<18} -> reddedildi: {hata_mesaji(e)}")
    cur.execute("UPDATE dbo.Kullanicilar SET HataliDeneme = 0")  # test denemelerini sıfırla
    conn.close()


if __name__ == "__main__":
    yaz("Mermer ERP veritabanı kuruluyor...\n")
    conn = get_connection(database="master")
    mesaj_yakala(conn)
    dosyalar = KURULUM + (["08_demo_senaryosu.sql"] if "--demo" in sys.argv else [])
    for f in dosyalar:
        if not calistir(conn, f):
            yaz("\nKurulum durdu. Bu dosyayı (kurulum_log.txt) paylaşın.")
            ozet()
            sys.exit(1)
    conn.close()
    ozet()
    yaz("\nKurulum tamamlandı. Uygulama:  streamlit run app.py")
    yaz("Giriş: admin / 1234 (Yönetici)  ·  saha_isci / 0000 (Operatör)")
