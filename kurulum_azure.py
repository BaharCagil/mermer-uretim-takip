"""
Mermer ERP — Azure SQL Database kurulum betiği (canlı ortam)
------------------------------------------------------------
Yerel kurulumdan (kurulum.py) farkları:
  * Azure SQL'de veritabanı portalda oluşturulur (Turkish_CI_AS), bu yüzden
    00_veritabani.sql çalıştırılmaz.
  * Azure SQL başka veritabanına geçişe (USE master) ve sunucu düzeyi
    login oluşturmaya izin vermez; bu satırlar atlanır. Roller ve GRANT/DENY
    yetkileri aynen kurulur.
  * Veritabanı silinemediği için önce mevcut nesneler temizlenir
    (--sifirla ile). Böylece betik tekrar tekrar çalıştırılıp örnek veriye
    geri dönülebilir.

Bağlantı bilgileri ortam değişkenlerinden okunur (db_connection.py):
    MSSQL_HOST=<sunucu>.database.windows.net
    MSSQL_PORT=1433
    MSSQL_USER=<azure yönetici kullanıcısı>
    MSSQL_SA_PASSWORD=<azure yönetici şifresi>
    MSSQL_DB=<veritabanı adı>

Kullanım (kendi bilgisayarınızdan, bir kez):
    python3 kurulum_azure.py --sifirla
"""
import re
import sys
import time
from pathlib import Path

from db_connection import DATABASE, get_connection, hata_mesaji

KLASOR = Path(__file__).parent / "database"
DOSYALAR = ["01_tablolar.sql", "02_fonksiyonlar_viewlar.sql", "03_prosedurler.sql",
            "04_triggerlar.sql", "05_ornek_veri.sql", "06_guvenlik.sql"]

# Azure SQL'de desteklenmeyen ya da gereksiz olan partiler
ATLA = re.compile(r"\bUSE\s+master\b|\bCREATE\s+LOGIN\b|\bCREATE\s+USER\b|\bALTER\s+ROLE\b",
                  re.I)
USE_SATIRI = re.compile(r"^\s*USE\s+\w+\s*;?\s*$", re.M | re.I)

SIFIRLA = """
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = N'trg_DDL_TabloKoruma' AND parent_class = 0)
    DROP TRIGGER trg_DDL_TabloKoruma ON DATABASE;

DECLARE @s NVARCHAR(MAX) = N'';
SELECT @s += N'ALTER TABLE ' + QUOTENAME(SCHEMA_NAME(t.schema_id)) + N'.' + QUOTENAME(t.name)
           + N' DROP CONSTRAINT ' + QUOTENAME(f.name) + N';'
FROM sys.foreign_keys f JOIN sys.tables t ON t.object_id = f.parent_object_id;
EXEC (@s);

SET @s = N'';
SELECT @s += N'DROP ' + CASE type WHEN 'P' THEN N'PROCEDURE' WHEN 'V' THEN N'VIEW'
                                 WHEN 'SO' THEN N'SEQUENCE' ELSE N'FUNCTION' END
           + N' dbo.' + QUOTENAME(name) + N';'
FROM sys.objects
WHERE is_ms_shipped = 0 AND schema_id = SCHEMA_ID(N'dbo') AND type IN ('P', 'V', 'FN', 'IF', 'TF', 'SO');
EXEC (@s);

SET @s = N'';
SELECT @s += N'DROP TABLE dbo.' + QUOTENAME(name) + N';' FROM sys.tables WHERE schema_id = SCHEMA_ID(N'dbo');
EXEC (@s);

IF DATABASE_PRINCIPAL_ID(N'rol_Operator') IS NOT NULL DROP ROLE rol_Operator;
IF DATABASE_PRINCIPAL_ID(N'rol_Yonetici') IS NOT NULL DROP ROLE rol_Yonetici;
"""


def tuket(cur):
    while True:
        try:
            if cur.description:
                cur.fetchall()
        except Exception:  # noqa: BLE001
            pass
        if not cur.nextset():
            break


def partiler(dosya: str) -> list[str]:
    metin = (KLASOR / dosya).read_text(encoding="utf-8")
    sonuc = []
    for p in re.split(r"^\s*GO\s*;?\s*$", metin, flags=re.M | re.I):
        if ATLA.search(p):
            continue
        p = USE_SATIRI.sub("", p)
        if re.sub(r"/\*.*?\*/|--[^\n]*", "", p, flags=re.S).strip():
            sonuc.append(p)
    return sonuc


def calistir(conn, dosya: str) -> bool:
    cur = conn.cursor()
    t0 = time.time()
    liste = partiler(dosya)
    for i, parti in enumerate(liste, 1):
        try:
            cur.execute(parti)
            tuket(cur)
        except Exception as e:  # noqa: BLE001
            print(f"  ✗ {dosya} — parti {i} HATA: {hata_mesaji(e)}")
            print(f"    parti başı: {parti.strip().splitlines()[0][:90]}")
            return False
    print(f"  ✓ {dosya}  ({len(liste)} parti, {time.time() - t0:.1f} sn)")
    return True


if __name__ == "__main__":
    print(f"Azure SQL kurulumu: {DATABASE}\n")
    conn = get_connection()
    if "--sifirla" in sys.argv:
        cur = conn.cursor()
        cur.execute(SIFIRLA)
        tuket(cur)
        print("  ✓ mevcut nesneler temizlendi")
    for f in DOSYALAR:
        if not calistir(conn, f):
            print("\nKurulum durdu; hata mesajını paylaşın.")
            sys.exit(1)
    cur = conn.cursor()
    cur.execute("SELECT (SELECT COUNT(*) FROM dbo.Plakalar), (SELECT COUNT(*) FROM dbo.Kasalar)")
    plaka, kasa = cur.fetchone()
    conn.close()
    print(f"\nKurulum tamamlandı: {plaka} plaka, {kasa} kasa (beklenen 1023 ve 134).")
