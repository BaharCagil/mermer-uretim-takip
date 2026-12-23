# Mermer Üretim ve Stok Takip ERP

Bir mermer fabrikasının ocaktan gelen bloktan müşteriye giden kasaya kadar tüm akışını yöneten ERP sistemi. İş kurallarının tamamı **Microsoft SQL Server 2022** üzerinde **T-SQL** ile yazılmıştır; web arayüzü yalnızca sunum katmanıdır.

Fırat Üniversitesi · Yapay Zekâ ve Veri Mühendisliği · **Veri Tabanı Yönetim Sistemleri** dönem projesi

| Hazırlayan | Öğrenci numarası |
| --- | --- |
| Bahar Çağıl | 250291001 |
| Asya Berker | 250291017 |

## Canlı uygulama

**https://mermer-erp.onrender.com**

| Rol | Kullanıcı adı | Şifre |
| --- | --- | --- |
| Yönetici (tüm modüller) | `admin` | `1234` |
| Operatör (üretim modülleri) | `saha_isci` | `0000` |

Site bir süre kullanılmayınca uykuya geçer; ilk açılış 1-2 dakika sürebilir. Üst üste 5 hatalı girişte hesap 15 dakika kilitlenir.

Kaynak kod: https://github.com/BaharCagil/mermer-uretim-takip

---

## İş akışı

1. **Blok kabul** — ocak, tür, ölçü, ağırlık, alış fiyatı
2. **Plaka kesimi** — kalınlık, yüzey işlemi, kalite sınıfı; fire oranı otomatik hesaplanır
3. **Kasalama** — bir kasada tek tür mermer, kapasite (m²) aşılamaz; %90 dolunca kasa kendiliğinden kapanır
4. **Sipariş ve sevkiyat** — kapalı kasalar araçla sevk edilir, sipariş kısmi ya da tam karşılanır

## Mimari

```
Tarayıcı (HTML · CSS · JS · Chart.js)
        │  fetch /api/...
FastAPI (api.py)  ──  db_connection.py (pymssql, parametreli sorgu)
        │  SELECT görünüm/fonksiyon  ·  EXEC saklı yordam
SQL Server 2022 (Docker) · MermerUretimVT
   ├─ 11 tablo, 22 CHECK kısıtı, hesaplanmış sütunlar, indeksler
   ├─ 13 saklı yordam (TRY/CATCH + TRANSACTION + THROW)
   ├─ 4 görünüm, 6 fonksiyon (skaler, inline TVF, çok ifadeli TVF)
   ├─ 4 DML + 1 DDL tetikleyici, işlem günlüğü (IslemLog)
   └─ roller ve yetkiler (GRANT / DENY)
```

API tablolara doğrudan `INSERT`/`UPDATE`/`DELETE` göndermez. Veriyi değiştiren her işlem bir saklı yordamdan geçer; kural ihlal edilirse transaction geri alınır ve hata mesajı (`THROW 500xx`) arayüzde gösterilir.

Canlı ortamda uygulama Render'da, veritabanı Azure SQL Database'de çalışır (`CANLIYA_ALMA.md`).

## ER diyagramı

![ER diyagramı](docs/er_diyagrami.png)

`Kullanicilar` ve `IslemLog` tablolarının diğer tablolarla yabancı anahtar ilişkisi yoktur; günlük, silinen kayıtların izini de koruyabilmek için bağımsız tutulur.

## T-SQL nesneleri

| Tür | Nesneler |
| --- | --- |
| Tablolar | `Ocaklar`, `MermerTurleri`, `Bloklar`, `Plakalar`, `Kasalar`, `KasaDetay`, `Musteriler`, `Siparisler`, `Sevkiyatlar`, `Kullanicilar`, `IslemLog` |
| Saklı yordamlar | `sp_BlokKabul`, `sp_PlakaKes`, `sp_KasaAc`, `sp_PlakaKasala`, `sp_KasaKapat`, `sp_SiparisOlustur`, `sp_SevkiyatOlustur`, `sp_SiparisIptal`, `sp_KullaniciEkle`, `sp_KullaniciGiris`, `sp_DashboardOzet`, `sp_AylikUretimRaporu` (PIVOT), `sp_MusteriAnalizi` (CTE + pencere fonksiyonları) |
| Görünümler | `vw_UretimVerimlilikRaporu`, `vw_StokDurumu`, `vw_KasaListesi`, `vw_SiparisTakip` |
| Fonksiyonlar | `fn_SifreHash`, `fn_BlokFireOrani`, `fn_KaliteKatsayisi`, `fn_BlokPlakalari`, `fn_MusteriSiparisGecmisi`, `fn_DonemUretimOzeti` |
| Tetikleyiciler | `trg_KasaKapasiteKontrol`, `trg_Plakalar_HareketLog`, `trg_Bloklar_SilmeKorumasi` (INSTEAD OF), `trg_Siparisler_DurumLog`, `trg_DDL_TabloKoruma` (DDL) |
| Diğer | `seq_KasaNo` (SEQUENCE), `rol_Operator` / `rol_Yonetici`, 6 nonclustered indeks |

Güvenlik: şifreler SHA2-256 + kullanıcıya özel tuz ile saklanır, 5 hatalı denemede hesap 15 dakika kilitlenir ve kendiliğinden açılır; tüm sorgular parametrelidir (SQL injection kapalı); giriş yapan kullanıcının adı `SESSION_CONTEXT` ile işlem günlüğüne yazılır.

## Kurulum

Gereksinimler: Python 3.11+, Docker (SQL Server 2022 konteyneri, port 1433).

```bash
docker start sql_server_2022
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt

python3 kurulum.py --demo        # yalnızca ilk seferde: veritabanını kurar, örnek veriyi yükler, demo testlerini çalıştırır
python3 baslat.py                # Docker'ı başlatır, bağlantıyı dener, uygulamayı tarayıcıda kendiliğinden açar
```

Geliştirme sırasında kod değişince sunucunun kendini yenilemesi için `uvicorn api:app --reload` da kullanılabilir.

Bağlantı bilgileri `db_connection.py` içindeki varsayılanlardan ya da `MSSQL_HOST`, `MSSQL_PORT`, `MSSQL_USER`, `MSSQL_SA_PASSWORD`, `MSSQL_DB` ortam değişkenlerinden okunur.

Deneme hesapları: `admin` / `1234` (Yönetici) · `saha_isci` / `0000` (Operatör)

> `kurulum.py`, `MermerUretimVT` veritabanını silip yeniden oluşturur.

## Arayüz modülleri

| Modül | Rol | İçerik |
| --- | --- | --- |
| Yönetici Paneli | Yönetici | Stok, değer, fire ve ciro göstergeleri; aylık üretim, fire ve stok grafikleri; açık siparişler; son işlemler |
| Blok Kabul | Herkes | Blok formu (hacim ve ağırlık önizlemesi), verimlilik tablosu |
| Plaka Kesim | Herkes | Blok seçimi, hacim kullanım çubuğu, toplu kesim, blok plakaları |
| Kasalama | Herkes | Görsel kasa doluluğu, tür filtresi, kasa aç/kapat |
| Sipariş ve Sevkiyat | Yönetici | Sipariş takibi, yeni sipariş, çok kasalı sevkiyat oluşturucu |
| Raporlar | Yönetici | PIVOT ısı haritası, müşteri Pareto analizi, dönem özeti |
| Veritabanı ve Log | Yönetici | `sys.objects` nesne listesi, filtrelenebilir işlem günlüğü |

## Proje dizini

```
database/
  00_veritabani.sql          veritabanını Turkish_CI_AS ile oluşturur
  01_tablolar.sql            tablolar, kısıtlar, indeksler
  02_fonksiyonlar_viewlar.sql
  03_prosedurler.sql         SEQUENCE + saklı yordamlar
  04_triggerlar.sql
  05_ornek_veri.sql          Temmuz–Aralık 2026 kurgusal verisi (yordamlarla yüklenir)
  06_guvenlik.sql            login, rol, GRANT/DENY
  07_rapor_sorgulari.sql     12 örnek rapor sorgusu
  08_demo_senaryosu.sql      kural ihlali denemeleri
api.py                       FastAPI uç noktaları
db_connection.py             veritabanı erişim katmanı
kurulum.py                   kurulum ve doğrulama betiği
baslat.py                    tek komutla başlatma (Docker + tarayıcı)
docs/                        ER diyagramı (PNG, PDF)
kurulum_azure.py             Azure SQL kurulum betiği
render.yaml                  Render yayın ayarları
web/                         arayüz (index.html, style.css, app.js, yerel fontlar ve Chart.js)
eski_surum/                  ilk sürümün dosyaları (Streamlit arayüzü)
```

Örnek verideki müşteri firmaları ve fiyatlar kurgusaldır.
