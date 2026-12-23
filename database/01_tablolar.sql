/* =====================================================================
   Dosya 01 : Tablolar, anahtarlar, kısıtlar (DDL) ve indeksler
   ---------------------------------------------------------------------
   Tasarım ilkeleri
   - Tüm metin alanları NVARCHAR  -> Türkçe karakterler bozulmaz
   - Sabit değer kümeleri CHECK kısıtı ile korunur (Durum, Yüzey ...)
   - Türetilebilen değerler (alan, hacim) HESAPLANMIŞ SÜTUN olarak tutulur
   - Tekrar eden bilgiler (mermer türü, ocak) ayrı tablolara alınmıştır (3NF)
   ===================================================================== */
USE MermerUretimVT;
GO

/* ---------- 1. TANIM TABLOLARI ---------- */

CREATE TABLE dbo.Ocaklar (
    OcakID      INT IDENTITY(1,1) CONSTRAINT PK_Ocaklar PRIMARY KEY,
    OcakAdi     NVARCHAR(100) NOT NULL CONSTRAINT UQ_Ocaklar_Ad UNIQUE,
    Il          NVARCHAR(50)  NOT NULL,
    Ilce        NVARCHAR(50)  NULL
);
GO

CREATE TABLE dbo.MermerTurleri (
    TurID           INT IDENTITY(1,1) CONSTRAINT PK_MermerTurleri PRIMARY KEY,
    TurAdi          NVARCHAR(50)  NOT NULL CONSTRAINT UQ_MermerTurleri_Ad UNIQUE,
    RenkKodu        CHAR(7)       NOT NULL DEFAULT '#7f7f7f',      -- arayüz grafikleri için
    Yogunluk_ton_m3 DECIMAL(4,2)  NOT NULL CONSTRAINT CK_Tur_Yogunluk CHECK (Yogunluk_ton_m3 BETWEEN 2.0 AND 3.2),
    SatisFiyati_m2  DECIMAL(10,2) NOT NULL CONSTRAINT CK_Tur_Fiyat    CHECK (SatisFiyati_m2 > 0)   -- TL / m²
);
GO

/* ---------- 2. ÜRETİM TABLOLARI ---------- */

CREATE TABLE dbo.Bloklar (
    BlokID          INT IDENTITY(1,1) CONSTRAINT PK_Bloklar PRIMARY KEY,
    BlokKod         NVARCHAR(30)  NOT NULL CONSTRAINT UQ_Bloklar_Kod UNIQUE,
    TurID           INT NOT NULL  CONSTRAINT FK_Bloklar_Tur  REFERENCES dbo.MermerTurleri(TurID),
    OcakID          INT NOT NULL  CONSTRAINT FK_Bloklar_Ocak REFERENCES dbo.Ocaklar(OcakID),
    GelisTarihi     DATE NOT NULL CONSTRAINT DF_Bloklar_Tarih DEFAULT (CAST(GETDATE() AS DATE)),
    En_cm           DECIMAL(6,1)  NOT NULL CONSTRAINT CK_Blok_En   CHECK (En_cm BETWEEN 50 AND 400),
    Boy_cm          DECIMAL(6,1)  NOT NULL CONSTRAINT CK_Blok_Boy  CHECK (Boy_cm BETWEEN 50 AND 400),
    Yukseklik_cm    DECIMAL(6,1)  NOT NULL CONSTRAINT CK_Blok_Yuk  CHECK (Yukseklik_cm BETWEEN 50 AND 300),
    Agirlik_Ton     DECIMAL(6,2)  NOT NULL CONSTRAINT CK_Blok_Agr  CHECK (Agirlik_Ton > 0),
    AlisFiyati_TL   DECIMAL(12,2) NOT NULL CONSTRAINT CK_Blok_Fiyat CHECK (AlisFiyati_TL >= 0),
    -- Hesaplanmış (computed) sütun: m³ cinsinden hacim, diske yazılır (PERSISTED)
    Hacim_m3 AS CAST(En_cm * Boy_cm * Yukseklik_cm / 1000000.0 AS DECIMAL(8,3)) PERSISTED,
    Durum           NVARCHAR(15)  NOT NULL CONSTRAINT DF_Bloklar_Durum DEFAULT N'Ham'
                    CONSTRAINT CK_Blok_Durum CHECK (Durum IN (N'Ham', N'Kesildi'))
);
GO

CREATE TABLE dbo.Plakalar (
    PlakaID         INT IDENTITY(1,1) CONSTRAINT PK_Plakalar PRIMARY KEY,
    PlakaKod        NVARCHAR(40)  NOT NULL CONSTRAINT UQ_Plakalar_Kod UNIQUE,
    BlokID          INT NOT NULL  CONSTRAINT FK_Plakalar_Blok REFERENCES dbo.Bloklar(BlokID),
    KesimTarihi     DATE NOT NULL CONSTRAINT DF_Plakalar_Tarih DEFAULT (CAST(GETDATE() AS DATE)),
    Kalinlik_cm     DECIMAL(4,1)  NOT NULL CONSTRAINT CK_Plaka_Kal CHECK (Kalinlik_cm BETWEEN 1 AND 10),
    En_cm           DECIMAL(6,1)  NOT NULL CONSTRAINT CK_Plaka_En  CHECK (En_cm  > 0),
    Boy_cm          DECIMAL(6,1)  NOT NULL CONSTRAINT CK_Plaka_Boy CHECK (Boy_cm > 0),
    Alan_m2 AS CAST(En_cm * Boy_cm / 10000.0 AS DECIMAL(8,3)) PERSISTED,
    YuzeyIslemi     NVARCHAR(15)  NOT NULL CONSTRAINT DF_Plakalar_Yuzey DEFAULT N'Cilalı'
                    CONSTRAINT CK_Plaka_Yuzey CHECK (YuzeyIslemi IN (N'Cilalı', N'Honlu', N'Eskitme', N'Ham')),
    KaliteSinifi    CHAR(1)       NOT NULL CONSTRAINT DF_Plakalar_Kalite DEFAULT 'A'
                    CONSTRAINT CK_Plaka_Kalite CHECK (KaliteSinifi IN ('A', 'B', 'C')),
    Durum           NVARCHAR(15)  NOT NULL CONSTRAINT DF_Plakalar_Durum DEFAULT N'Stokta'
                    CONSTRAINT CK_Plaka_Durum CHECK (Durum IN (N'Stokta', N'Kasalandı', N'Sevk Edildi'))
);
GO

/* ---------- 3. SATIŞ TABLOLARI ---------- */

CREATE TABLE dbo.Musteriler (
    MusteriID       INT IDENTITY(1,1) CONSTRAINT PK_Musteriler PRIMARY KEY,
    FirmaAdi        NVARCHAR(100) NOT NULL CONSTRAINT UQ_Musteriler_Ad UNIQUE,
    Ulke            NVARCHAR(50)  NOT NULL DEFAULT N'Türkiye',
    Sehir           NVARCHAR(50)  NOT NULL,
    Telefon         VARCHAR(20)   NULL,
    Eposta          VARCHAR(100)  NULL CONSTRAINT CK_Musteri_Eposta CHECK (Eposta IS NULL OR Eposta LIKE '%_@_%._%')
);
GO

CREATE TABLE dbo.Siparisler (
    SiparisID       INT IDENTITY(1,1) CONSTRAINT PK_Siparisler PRIMARY KEY,
    MusteriID       INT NOT NULL CONSTRAINT FK_Siparis_Musteri REFERENCES dbo.Musteriler(MusteriID),
    TurID           INT NOT NULL CONSTRAINT FK_Siparis_Tur     REFERENCES dbo.MermerTurleri(TurID),
    SiparisTarihi   DATE NOT NULL CONSTRAINT DF_Siparis_Tarih DEFAULT (CAST(GETDATE() AS DATE)),
    Talep_m2        DECIMAL(10,2) NOT NULL CONSTRAINT CK_Siparis_Talep CHECK (Talep_m2 > 0),
    BirimFiyat_m2   DECIMAL(10,2) NOT NULL CONSTRAINT CK_Siparis_Fiyat CHECK (BirimFiyat_m2 > 0),
    Durum           NVARCHAR(15)  NOT NULL CONSTRAINT DF_Siparis_Durum DEFAULT N'Bekliyor'
                    CONSTRAINT CK_Siparis_Durum CHECK (Durum IN (N'Bekliyor', N'Kısmi Sevk', N'Tamamlandı', N'İptal'))
);
GO

CREATE TABLE dbo.Sevkiyatlar (
    SevkiyatID      INT IDENTITY(1,1) CONSTRAINT PK_Sevkiyatlar PRIMARY KEY,
    SiparisID       INT NOT NULL CONSTRAINT FK_Sevkiyat_Siparis REFERENCES dbo.Siparisler(SiparisID),
    SevkTarihi      DATE NOT NULL CONSTRAINT DF_Sevkiyat_Tarih DEFAULT (CAST(GETDATE() AS DATE)),
    AracPlaka       NVARCHAR(15) NOT NULL,
    ToplamKasa      INT NOT NULL DEFAULT 0,
    Toplam_m2       DECIMAL(10,2) NOT NULL DEFAULT 0
);
GO

/* ---------- 4. PAKETLEME TABLOLARI ---------- */

CREATE TABLE dbo.Kasalar (
    KasaID            INT IDENTITY(1,1) CONSTRAINT PK_Kasalar PRIMARY KEY,
    KasaKod           NVARCHAR(20)  NOT NULL CONSTRAINT UQ_Kasalar_Kod UNIQUE,
    TurID             INT NULL      CONSTRAINT FK_Kasa_Tur REFERENCES dbo.MermerTurleri(TurID), -- ilk plakada belirlenir
    OlusturmaTarihi   DATE NOT NULL CONSTRAINT DF_Kasa_Tarih DEFAULT (CAST(GETDATE() AS DATE)),
    Kapasite_m2       DECIMAL(6,2)  NOT NULL CONSTRAINT DF_Kasa_Kapasite DEFAULT 30
                      CONSTRAINT CK_Kasa_Kapasite CHECK (Kapasite_m2 BETWEEN 5 AND 60),
    ToplamPlakaSayisi INT NOT NULL  CONSTRAINT DF_Kasa_Adet DEFAULT 0,
    ToplamAlan_m2     DECIMAL(8,3)  NOT NULL CONSTRAINT DF_Kasa_Alan DEFAULT 0,
    Durum             NVARCHAR(15)  NOT NULL CONSTRAINT DF_Kasa_Durum DEFAULT N'Açık'
                      CONSTRAINT CK_Kasa_Durum CHECK (Durum IN (N'Açık', N'Kapalı', N'Sevk Edildi')),
    SevkiyatID        INT NULL CONSTRAINT FK_Kasa_Sevkiyat REFERENCES dbo.Sevkiyatlar(SevkiyatID),
    -- Tablo düzeyinde kısıt: toplam alan kapasiteyi aşamaz
    CONSTRAINT CK_Kasa_Doluluk CHECK (ToplamAlan_m2 <= Kapasite_m2)
);
GO

-- Kasa <-> Plaka eşleşmesi. Bir plaka yalnızca BİR kasaya girebilir (UNIQUE)
CREATE TABLE dbo.KasaDetay (
    KasaDetayID   INT IDENTITY(1,1) CONSTRAINT PK_KasaDetay PRIMARY KEY,
    KasaID        INT NOT NULL CONSTRAINT FK_KasaDetay_Kasa  REFERENCES dbo.Kasalar(KasaID),
    PlakaID       INT NOT NULL CONSTRAINT FK_KasaDetay_Plaka REFERENCES dbo.Plakalar(PlakaID)
                  CONSTRAINT UQ_KasaDetay_Plaka UNIQUE,
    EklemeTarihi  DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
);
GO

/* ---------- 5. GÜVENLİK VE DENETİM TABLOLARI ---------- */

CREATE TABLE dbo.Kullanicilar (
    KullaniciID   INT IDENTITY(1,1) CONSTRAINT PK_Kullanicilar PRIMARY KEY,
    KullaniciAdi  NVARCHAR(50)    NOT NULL CONSTRAINT UQ_Kullanici_Ad UNIQUE,
    AdSoyad       NVARCHAR(100)   NOT NULL,
    SifreHash     VARBINARY(32)   NOT NULL,        -- SHA2_256 özeti (şifre ASLA düz tutulmaz)
    Tuz           UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),  -- her kullanıcıya özel "salt"
    Yetki         NVARCHAR(15)    NOT NULL CONSTRAINT CK_Kullanici_Yetki CHECK (Yetki IN (N'Yönetici', N'Operatör')),
    Aktif         BIT             NOT NULL DEFAULT 1,
    HataliDeneme  TINYINT         NOT NULL DEFAULT 0,
    KilitBitis    DATETIME2(0)    NULL,            -- 5 hatalı denemede dolar; bu saate kadar giriş kapalı
    SonGiris      DATETIME2(0)    NULL
);
GO

-- Trigger ve prosedürlerin yazdığı işlem günlüğü (audit log)
CREATE TABLE dbo.IslemLog (
    LogID         BIGINT IDENTITY(1,1) CONSTRAINT PK_IslemLog PRIMARY KEY,
    Tarih         DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    Tablo         NVARCHAR(30)  NOT NULL,
    IslemTipi     NVARCHAR(20)  NOT NULL,
    KayitID       INT           NULL,
    Aciklama      NVARCHAR(400) NULL,
    Kullanici     NVARCHAR(50)  NOT NULL DEFAULT ISNULL(CAST(SESSION_CONTEXT(N'kullanici') AS NVARCHAR(50)), SUSER_SNAME())
);
GO

/* ---------- 6. İNDEKSLER ----------
   PRIMARY KEY ve UNIQUE kısıtları otomatik indeks oluşturur.
   Aşağıdakiler en sık kullanılan filtre/JOIN sütunları içindir.        */
CREATE NONCLUSTERED INDEX IX_Plakalar_Durum  ON dbo.Plakalar(Durum) INCLUDE (Alan_m2, BlokID);
CREATE NONCLUSTERED INDEX IX_Plakalar_Blok   ON dbo.Plakalar(BlokID);
CREATE NONCLUSTERED INDEX IX_Bloklar_Tur     ON dbo.Bloklar(TurID);
CREATE NONCLUSTERED INDEX IX_Kasalar_Durum   ON dbo.Kasalar(Durum) INCLUDE (TurID, ToplamAlan_m2);
CREATE NONCLUSTERED INDEX IX_Siparis_Musteri ON dbo.Siparisler(MusteriID);
CREATE NONCLUSTERED INDEX IX_Log_Tarih       ON dbo.IslemLog(Tarih DESC);
GO
