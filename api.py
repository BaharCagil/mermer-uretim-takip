"""
Mermer Üretim ve Stok Takip ERP — REST API (FastAPI)
VTYS Dönem Projesi · Bahar Çağıl (250291001) · Asya Berker (250291017)

Bu katman yalnızca köprüdür: veriyi görünüm/fonksiyonlardan okur, değişiklikleri
saklı yordamlara iletir. İş kuralları, doğrulama ve transaction'lar SQL Server'dadır.

Çalıştırma:  uvicorn api:app --reload      →  http://127.0.0.1:8000
"""
import json
import os
import secrets
from datetime import date
from pathlib import Path

import pandas as pd
from fastapi import Depends, FastAPI, HTTPException, Request, Response
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from db_connection import sorgu, yordam

app = FastAPI(title="Mermer ERP API", version="2.0")
WEB = Path(__file__).parent / "web"

# --------------------------------------------------------------------------
# Yardımcılar
# --------------------------------------------------------------------------
def kayitlar(df: pd.DataFrame) -> list[dict]:
    """DataFrame -> JSON uyumlu kayıt listesi (tarihler ISO, Decimal -> float)."""
    if df.empty:
        return []
    return json.loads(df.to_json(orient="records", date_format="iso", force_ascii=False))


def tek(df: pd.DataFrame) -> dict:
    k = kayitlar(df)
    return k[0] if k else {}


def calistir(ad: str, kullanici: str | None = None, **params) -> list[dict]:
    """Saklı yordamı çağırır; veritabanı reddederse mesajıyla 400 döner."""
    ok, df, hata = yordam(ad, kullanici, **params)
    if not ok:
        raise HTTPException(status_code=400, detail=hata)
    return kayitlar(df)


# --------------------------------------------------------------------------
# Oturum (sunucu tarafında, rastgele belirteç + HttpOnly çerez)
# --------------------------------------------------------------------------
OTURUMLAR: dict[str, dict] = {}


def oturum(request: Request) -> dict:
    o = OTURUMLAR.get(request.cookies.get("oturum", ""))
    if not o:
        raise HTTPException(status_code=401, detail="Oturum açılmamış.")
    return o


def yonetici(o: dict = Depends(oturum)) -> dict:
    if o["yetki"] != "Yönetici":
        raise HTTPException(status_code=403, detail="Bu işlem için yönetici yetkisi gerekir.")
    return o


class GirisIstek(BaseModel):
    kullanici: str
    sifre: str


@app.post("/api/giris")
def giris(g: GirisIstek, response: Response):
    satir = calistir("sp_KullaniciGiris", KullaniciAdi=g.kullanici, Sifre=g.sifre)
    if not satir:
        raise HTTPException(status_code=400, detail="Giriş başarısız.")
    belirtec = secrets.token_urlsafe(32)
    OTURUMLAR[belirtec] = {"kullanici": satir[0]["KullaniciAdi"], "ad": satir[0]["AdSoyad"],
                           "yetki": satir[0]["Yetki"]}
    response.set_cookie("oturum", belirtec, httponly=True, samesite="strict",
                        secure=bool(os.getenv("RENDER")))  # canlıda (Render) yalnızca HTTPS
    return OTURUMLAR[belirtec]


@app.post("/api/cikis")
def cikis(request: Request, response: Response):
    OTURUMLAR.pop(request.cookies.get("oturum", ""), None)
    response.delete_cookie("oturum")
    return {"ok": True}


@app.get("/api/ben")
def ben(o: dict = Depends(oturum)):
    return o


# --------------------------------------------------------------------------
# Tanımlar ve pano
# --------------------------------------------------------------------------
@app.get("/api/tanimlar")
def tanimlar(o: dict = Depends(oturum)):
    return {
        "turler": kayitlar(sorgu("SELECT TurID, TurAdi, RenkKodu, SatisFiyati_m2 FROM dbo.MermerTurleri ORDER BY TurID")),
        "ocaklar": kayitlar(sorgu("SELECT OcakID, OcakAdi, Il FROM dbo.Ocaklar ORDER BY OcakID")),
        "musteriler": kayitlar(sorgu("SELECT MusteriID, FirmaAdi, Ulke FROM dbo.Musteriler ORDER BY FirmaAdi")),
    }


@app.get("/api/pano")
def pano(o: dict = Depends(yonetici)):
    return {
        "ozet": tek(yordam("sp_DashboardOzet")[1]),
        "aylik": kayitlar(sorgu("""
            SELECT FORMAT(p.KesimTarihi, 'yyyy-MM') AS Ay, t.TurAdi, SUM(p.Alan_m2) AS m2
            FROM dbo.Plakalar p JOIN dbo.Bloklar b ON b.BlokID = p.BlokID
            JOIN dbo.MermerTurleri t ON t.TurID = b.TurID
            GROUP BY FORMAT(p.KesimTarihi, 'yyyy-MM'), t.TurAdi ORDER BY Ay""")),
        "fire": kayitlar(sorgu("""
            SELECT TurAdi, CAST(AVG(FireOrani_Yuzde) AS DECIMAL(5,1)) AS Fire
            FROM dbo.vw_UretimVerimlilikRaporu WHERE FireOrani_Yuzde IS NOT NULL
            GROUP BY TurAdi ORDER BY Fire""")),
        "stok": kayitlar(sorgu("""
            SELECT TurAdi, Durum, SUM(Toplam_m2) AS m2, SUM(TahminiDeger_TL) AS Deger
            FROM dbo.vw_StokDurumu GROUP BY TurAdi, Durum""")),
        "siparisler": kayitlar(sorgu("""
            SELECT SiparisID, FirmaAdi, Ulke, TurAdi, Talep_m2, SevkEdilen_m2, Kalan_m2, Durum
            FROM dbo.vw_SiparisTakip WHERE Durum IN (N'Bekliyor', N'Kısmi Sevk') ORDER BY SiparisTarihi""")),
        "sonIslemler": kayitlar(sorgu("""
            SELECT TOP 6 Tarih, Tablo, IslemTipi, Aciklama, Kullanici FROM dbo.IslemLog
            WHERE IslemTipi <> N'Kesim' ORDER BY LogID DESC""")),
    }


# --------------------------------------------------------------------------
# Bloklar ve kesim
# --------------------------------------------------------------------------
class BlokIstek(BaseModel):
    BlokKod: str = Field(min_length=3, max_length=30)
    TurID: int
    OcakID: int
    En_cm: float
    Boy_cm: float
    Yukseklik_cm: float
    AlisFiyati: float
    Agirlik_Ton: float | None = None
    GelisTarihi: date | None = None


@app.get("/api/bloklar")
def bloklar(o: dict = Depends(oturum)):
    return kayitlar(sorgu("SELECT * FROM dbo.vw_UretimVerimlilikRaporu ORDER BY GelisTarihi DESC, BlokKod DESC"))


@app.post("/api/bloklar")
def blok_ekle(b: BlokIstek, o: dict = Depends(oturum)):
    return calistir("sp_BlokKabul", o["kullanici"], **b.model_dump())[0]


@app.get("/api/bloklar/{blok_id}")
def blok_detay(blok_id: int, o: dict = Depends(oturum)):
    b = tek(sorgu("""SELECT b.*, t.TurAdi, t.RenkKodu, oc.OcakAdi,
                     (SELECT ISNULL(SUM(Alan_m2 * Kalinlik_cm / 100.0), 0) FROM dbo.Plakalar WHERE BlokID = b.BlokID) AS Kullanilan_m3,
                     dbo.fn_BlokFireOrani(b.BlokID) AS FireOrani
                     FROM dbo.Bloklar b JOIN dbo.MermerTurleri t ON t.TurID = b.TurID
                     JOIN dbo.Ocaklar oc ON oc.OcakID = b.OcakID WHERE b.BlokID = %s""", (blok_id,)))
    if not b:
        raise HTTPException(status_code=404, detail="Blok bulunamadı.")
    b["plakalar"] = kayitlar(sorgu("SELECT * FROM dbo.fn_BlokPlakalari(%s) ORDER BY PlakaKod", (blok_id,)))
    return b


class KesimIstek(BaseModel):
    Adet: int
    Kalinlik_cm: float
    En_cm: float
    Boy_cm: float
    YuzeyIslemi: str = "Cilalı"
    KaliteSinifi: str = "A"


@app.post("/api/bloklar/{blok_id}/kes")
def plaka_kes(blok_id: int, k: KesimIstek, o: dict = Depends(oturum)):
    return calistir("sp_PlakaKes", o["kullanici"], BlokID=blok_id, **k.model_dump())[0]


# --------------------------------------------------------------------------
# Kasalama
# --------------------------------------------------------------------------
@app.get("/api/kasalar")
def kasalar(durum: str = "Açık", o: dict = Depends(oturum)):
    return kayitlar(sorgu("""SELECT k.KasaID, k.KasaKod, k.TurID, v.TurAdi, t.RenkKodu, v.OlusturmaTarihi,
                                    v.ToplamPlakaSayisi, v.ToplamAlan_m2, v.Kapasite_m2, v.Doluluk_Yuzde,
                                    v.Durum, v.Musteri, v.SevkTarihi
                             FROM dbo.vw_KasaListesi v JOIN dbo.Kasalar k ON k.KasaID = v.KasaID
                             LEFT JOIN dbo.MermerTurleri t ON t.TurID = k.TurID
                             WHERE v.Durum = %s ORDER BY k.KasaID DESC""", (durum,)))


class KasaIstek(BaseModel):
    Kapasite_m2: float = 30


@app.post("/api/kasalar")
def kasa_ac(k: KasaIstek, o: dict = Depends(oturum)):
    return calistir("sp_KasaAc", o["kullanici"], Kapasite_m2=k.Kapasite_m2)[0]


@app.post("/api/kasalar/{kasa_id}/kapat")
def kasa_kapat(kasa_id: int, o: dict = Depends(oturum)):
    calistir("sp_KasaKapat", o["kullanici"], KasaID=kasa_id)
    return {"ok": True}


@app.get("/api/kasalar/{kasa_id}/plakalar")
def kasa_plakalari(kasa_id: int, o: dict = Depends(oturum)):
    return kayitlar(sorgu("""SELECT p.PlakaKod, p.Alan_m2, p.YuzeyIslemi, p.KaliteSinifi, kd.EklemeTarihi
                             FROM dbo.KasaDetay kd JOIN dbo.Plakalar p ON p.PlakaID = kd.PlakaID
                             WHERE kd.KasaID = %s ORDER BY kd.KasaDetayID""", (kasa_id,)))


@app.get("/api/stok-plakalar")
def stok_plakalar(tur_id: int | None = None, o: dict = Depends(oturum)):
    filtre, params = ("AND b.TurID = %s", (tur_id,)) if tur_id else ("", None)
    return kayitlar(sorgu(f"""SELECT TOP 400 p.PlakaID, p.PlakaKod, b.TurID, t.TurAdi, t.RenkKodu, p.Alan_m2,
                                     p.Kalinlik_cm, p.YuzeyIslemi, p.KaliteSinifi
                              FROM dbo.Plakalar p JOIN dbo.Bloklar b ON b.BlokID = p.BlokID
                              JOIN dbo.MermerTurleri t ON t.TurID = b.TurID
                              WHERE p.Durum = N'Stokta' {filtre} ORDER BY p.PlakaID""", params))


class KasalaIstek(BaseModel):
    PlakaID: int
    KasaID: int


@app.post("/api/kasala")
def kasala(k: KasalaIstek, o: dict = Depends(oturum)):
    calistir("sp_PlakaKasala", o["kullanici"], PlakaID=k.PlakaID, KasaID=k.KasaID)
    return tek(sorgu("SELECT KasaKod, ToplamAlan_m2, Kapasite_m2, Durum FROM dbo.Kasalar WHERE KasaID = %s", (k.KasaID,)))


# --------------------------------------------------------------------------
# Sipariş ve sevkiyat (yönetici)
# --------------------------------------------------------------------------
@app.get("/api/siparisler")
def siparisler(o: dict = Depends(yonetici)):
    return kayitlar(sorgu("SELECT * FROM dbo.vw_SiparisTakip ORDER BY SiparisID DESC"))


class SiparisIstek(BaseModel):
    MusteriID: int
    TurID: int
    Talep_m2: float = Field(gt=0)
    BirimFiyat_m2: float | None = None


@app.post("/api/siparisler")
def siparis_ekle(s: SiparisIstek, o: dict = Depends(yonetici)):
    return calistir("sp_SiparisOlustur", o["kullanici"], **s.model_dump())[0]


@app.post("/api/siparisler/{siparis_id}/iptal")
def siparis_iptal(siparis_id: int, o: dict = Depends(yonetici)):
    calistir("sp_SiparisIptal", o["kullanici"], SiparisID=siparis_id)
    return {"ok": True}


class SevkiyatIstek(BaseModel):
    SiparisID: int
    AracPlaka: str = Field(min_length=3, max_length=15)
    Kasalar: list[int]


@app.post("/api/sevkiyatlar")
def sevkiyat(s: SevkiyatIstek, o: dict = Depends(yonetici)):
    return calistir("sp_SevkiyatOlustur", o["kullanici"], SiparisID=s.SiparisID, AracPlaka=s.AracPlaka,
                    KasaListesi=",".join(str(int(k)) for k in s.Kasalar))[0]


# --------------------------------------------------------------------------
# Raporlar ve sistem (yönetici)
# --------------------------------------------------------------------------
@app.get("/api/rapor/aylik")
def rapor_aylik(yil: int = date.today().year, o: dict = Depends(yonetici)):
    return calistir("sp_AylikUretimRaporu", Yil=yil)


@app.get("/api/rapor/musteri")
def rapor_musteri(o: dict = Depends(yonetici)):
    return calistir("sp_MusteriAnalizi")


@app.get("/api/rapor/donem")
def rapor_donem(bas: date, bit: date, o: dict = Depends(yonetici)):
    return kayitlar(sorgu("SELECT * FROM dbo.fn_DonemUretimOzeti(%s, %s) ORDER BY Uretim_m2 DESC", (bas, bit)))


@app.get("/api/sistem")
def sistem(tablo: str | None = None, o: dict = Depends(yonetici)):
    nesneler = kayitlar(sorgu("""SELECT o.type_desc AS Tur, o.name AS Ad FROM sys.objects o
                                 WHERE o.is_ms_shipped = 0 AND o.type IN ('U','V','P','FN','IF','TF','TR','SO')
                                 UNION ALL
                                 SELECT 'DDL_TRIGGER', name FROM sys.triggers WHERE parent_class = 0
                                 ORDER BY Tur, Ad"""))
    if tablo:
        log = sorgu("""SELECT TOP 150 LogID, Tarih, Tablo, IslemTipi, KayitID, Aciklama, Kullanici
                       FROM dbo.IslemLog WHERE Tablo = %s ORDER BY LogID DESC""", (tablo,))
    else:
        log = sorgu("""SELECT TOP 150 LogID, Tarih, Tablo, IslemTipi, KayitID, Aciklama, Kullanici
                       FROM dbo.IslemLog ORDER BY LogID DESC""")
    tablolar = kayitlar(sorgu("SELECT Tablo, COUNT(*) AS Adet FROM dbo.IslemLog GROUP BY Tablo ORDER BY Tablo"))
    return {"nesneler": nesneler, "log": kayitlar(log), "tablolar": tablolar}


# --------------------------------------------------------------------------
# Hata biçimi ve statik dosyalar
# --------------------------------------------------------------------------
@app.exception_handler(HTTPException)
def http_hata(request: Request, exc: HTTPException):
    return JSONResponse(status_code=exc.status_code, content={"hata": exc.detail})


@app.get("/")
def ana_sayfa():
    return FileResponse(WEB / "index.html")


app.mount("/", StaticFiles(directory=WEB), name="web")
