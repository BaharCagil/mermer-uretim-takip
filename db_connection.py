"""
Veritabanı erişim katmanı (pymssql)
-----------------------------------
- Tüm sorgular PARAMETRELİ çalışır (%s yer tutucuları) -> SQL injection yok.
- Veri değiştiren işlemler yalnızca saklı yordamlarla (stored procedure) yapılır.
- T-SQL'de THROW ile üretilen iş kuralı mesajları uygulamaya okunaklı döner.
- Oturumdaki kullanıcı adı SESSION_CONTEXT ile SQL Server'a iletilir;
  böylece IslemLog tablosunda işlemi yapan uygulama kullanıcısı görünür.
"""
import os
from decimal import Decimal

import pandas as pd
import pymssql

SERVER = os.getenv("MSSQL_HOST", "127.0.0.1")
PORT = int(os.getenv("MSSQL_PORT", "1433"))
USER = os.getenv("MSSQL_USER", "sa")
PASSWORD = os.getenv("MSSQL_SA_PASSWORD", "Bahar_Sql_2026!")
DATABASE = os.getenv("MSSQL_DB", "MermerUretimVT")


def get_connection(kullanici: str | None = None, database: str = DATABASE):
    """Otomatik commit açık bağlantı döndürür (transaction'ları T-SQL yönetir)."""
    conn = pymssql.connect(
        server=SERVER, port=PORT, user=USER, password=PASSWORD,
        database=database, autocommit=True, charset="UTF-8", login_timeout=5,
    )
    if kullanici:
        cur = conn.cursor()
        cur.execute("EXEC sp_set_session_context @key = N'kullanici', @value = %s", (kullanici,))
    return conn


def hata_mesaji(e: Exception) -> str:
    """pymssql hatasından SQL Server mesajını ayıklar (THROW metni vb.)."""
    if getattr(e, "args", None) and len(e.args) >= 2:
        no, metin = e.args[0], e.args[1]
        if isinstance(metin, bytes):
            metin = metin.decode("utf-8", errors="replace")
        metin = str(metin).split("DB-Lib error message")[0].strip().rstrip(".") + "."
        return f"[{no}] {metin}" if isinstance(no, int) and no >= 50000 else metin
    return str(e)


def _df(cur) -> pd.DataFrame:
    if cur.description is None:
        return pd.DataFrame()
    kolonlar = [c[0] for c in cur.description]
    df = pd.DataFrame(cur.fetchall(), columns=kolonlar)
    for c in df.columns:  # Decimal -> float (grafik ve biçimlendirme için)
        if df[c].map(lambda v: isinstance(v, Decimal)).any():
            df[c] = pd.to_numeric(df[c], errors="coerce")
    return df


def sorgu(sql: str, params: tuple | None = None) -> pd.DataFrame:
    """SELECT çalıştırır, DataFrame döndürür. Hata olursa boş DataFrame."""
    try:
        with get_connection() as conn:
            cur = conn.cursor()
            cur.execute(sql, params) if params else cur.execute(sql)
            return _df(cur)
    except Exception as e:  # noqa: BLE001
        print("Sorgu hatası:", hata_mesaji(e))
        return pd.DataFrame()


def yordam(ad: str, kullanici: str | None = None, **params):
    """
    Saklı yordam çalıştırır.  yordam("sp_PlakaKasala", PlakaID=5, KasaID=2)
    Dönüş: (basarili: bool, sonuc: DataFrame, mesaj: str)
    """
    atamalar = ", ".join(f"@{k} = %s" for k in params)
    sql = f"EXEC dbo.{ad} {atamalar}".strip()
    try:
        with get_connection(kullanici) as conn:
            cur = conn.cursor()
            cur.execute(sql, tuple(params.values()))
            return True, _df(cur), ""
    except Exception as e:  # noqa: BLE001
        return False, pd.DataFrame(), hata_mesaji(e)


# Eski adlarla uyumluluk
run_query = sorgu


if __name__ == "__main__":
    print("MermerUretimVT bağlantı testi...")
    print(sorgu("SELECT TurAdi, SatisFiyati_m2 FROM dbo.MermerTurleri"))
