/* =====================================================================
   Dosya 02 : Kullanıcı tanımlı fonksiyonlar (UDF) ve görünümler (VIEW)
   ===================================================================== */
USE MermerUretimVT;
GO

/* ---------- SKALER FONKSİYONLAR ---------- */

-- Şifreyi kullanıcıya özel tuz ile birleştirip SHA2-256 özetini döndürür
CREATE OR ALTER FUNCTION dbo.fn_SifreHash (@Sifre NVARCHAR(100), @Tuz UNIQUEIDENTIFIER)
RETURNS VARBINARY(32)
AS
BEGIN
    RETURN HASHBYTES('SHA2_256', CONCAT(CAST(@Tuz AS NVARCHAR(36)), @Sifre));
END;
GO

-- Bir bloğun fire (kayıp) oranı: 1 - (kesilen plakaların hacmi / blok hacmi)
-- Hiç kesim yapılmamışsa NULL döner.
CREATE OR ALTER FUNCTION dbo.fn_BlokFireOrani (@BlokID INT)
RETURNS DECIMAL(5,2)
AS
BEGIN
    DECLARE @BlokHacim DECIMAL(10,4), @PlakaHacim DECIMAL(10,4);

    SELECT @BlokHacim = Hacim_m3 FROM dbo.Bloklar WHERE BlokID = @BlokID;

    SELECT @PlakaHacim = SUM(Alan_m2 * Kalinlik_cm / 100.0)
    FROM dbo.Plakalar WHERE BlokID = @BlokID;

    IF @PlakaHacim IS NULL OR @BlokHacim IS NULL OR @BlokHacim = 0
        RETURN NULL;

    RETURN CAST(100.0 * (1 - @PlakaHacim / @BlokHacim) AS DECIMAL(5,2));
END;
GO

-- Kalite sınıfına göre fiyat katsayısı (A = tam fiyat)
CREATE OR ALTER FUNCTION dbo.fn_KaliteKatsayisi (@Kalite CHAR(1))
RETURNS DECIMAL(3,2)
AS
BEGIN
    RETURN CASE @Kalite WHEN 'A' THEN 1.00 WHEN 'B' THEN 0.85 WHEN 'C' THEN 0.60 ELSE 0 END;
END;
GO

/* ---------- TABLO DÖNDÜREN FONKSİYONLAR ---------- */

-- (Inline TVF) Bir bloktan kesilen tüm plakalar
CREATE OR ALTER FUNCTION dbo.fn_BlokPlakalari (@BlokID INT)
RETURNS TABLE
AS
RETURN
(
    SELECT p.PlakaKod, p.KesimTarihi, p.Kalinlik_cm, p.En_cm, p.Boy_cm,
           p.Alan_m2, p.YuzeyIslemi, p.KaliteSinifi, p.Durum, k.KasaKod
    FROM dbo.Plakalar p
    LEFT JOIN dbo.KasaDetay kd ON kd.PlakaID = p.PlakaID
    LEFT JOIN dbo.Kasalar   k  ON k.KasaID   = kd.KasaID
    WHERE p.BlokID = @BlokID
);
GO

-- (Inline TVF) Bir müşterinin sipariş geçmişi
CREATE OR ALTER FUNCTION dbo.fn_MusteriSiparisGecmisi (@MusteriID INT)
RETURNS TABLE
AS
RETURN
(
    SELECT s.SiparisID, s.SiparisTarihi, t.TurAdi, s.Talep_m2, s.BirimFiyat_m2,
           s.Talep_m2 * s.BirimFiyat_m2 AS Tutar_TL, s.Durum
    FROM dbo.Siparisler s
    JOIN dbo.MermerTurleri t ON t.TurID = s.TurID
    WHERE s.MusteriID = @MusteriID
);
GO

-- (Çok ifadeli / multi-statement TVF) Tarih aralığında tür bazında üretim özeti
CREATE OR ALTER FUNCTION dbo.fn_DonemUretimOzeti (@Baslangic DATE, @Bitis DATE)
RETURNS @Sonuc TABLE (
    TurAdi          NVARCHAR(50),
    KesilenBlok     INT,
    PlakaAdedi      INT,
    Uretim_m2       DECIMAL(12,2),
    OrtalamaFire    DECIMAL(5,2)
)
AS
BEGIN
    INSERT INTO @Sonuc (TurAdi, KesilenBlok, PlakaAdedi, Uretim_m2)
    SELECT t.TurAdi, COUNT(DISTINCT p.BlokID), COUNT(*), SUM(p.Alan_m2)
    FROM dbo.Plakalar p
    JOIN dbo.Bloklar b       ON b.BlokID = p.BlokID
    JOIN dbo.MermerTurleri t ON t.TurID  = b.TurID
    WHERE p.KesimTarihi BETWEEN @Baslangic AND @Bitis
    GROUP BY t.TurAdi;

    -- İkinci adım: her tür için ortalama fire oranını güncelle
    UPDATE s
    SET OrtalamaFire = x.Ort
    FROM @Sonuc s
    JOIN (
        SELECT t.TurAdi, AVG(dbo.fn_BlokFireOrani(b.BlokID)) AS Ort
        FROM dbo.Bloklar b JOIN dbo.MermerTurleri t ON t.TurID = b.TurID
        WHERE b.Durum = N'Kesildi'
        GROUP BY t.TurAdi
    ) x ON x.TurAdi = s.TurAdi;

    RETURN;
END;
GO

/* ---------- GÖRÜNÜMLER (VIEW) ---------- */

-- Blok bazında verimlilik: kaç plaka, kaç m², fire oranı
CREATE OR ALTER VIEW dbo.vw_UretimVerimlilikRaporu
AS
SELECT  b.BlokID, b.BlokKod, t.TurAdi, o.OcakAdi, b.GelisTarihi,
        b.Hacim_m3, b.Agirlik_Ton, b.Durum,
        COUNT(p.PlakaID)                 AS PlakaSayisi,
        ISNULL(SUM(p.Alan_m2), 0)        AS Uretilen_m2,
        dbo.fn_BlokFireOrani(b.BlokID)   AS FireOrani_Yuzde
FROM dbo.Bloklar b
JOIN dbo.MermerTurleri t ON t.TurID  = b.TurID
JOIN dbo.Ocaklar o       ON o.OcakID = b.OcakID
LEFT JOIN dbo.Plakalar p ON p.BlokID = b.BlokID
GROUP BY b.BlokID, b.BlokKod, t.TurAdi, o.OcakAdi, b.GelisTarihi,
         b.Hacim_m3, b.Agirlik_Ton, b.Durum;
GO

-- Satılabilir stok (Stokta + Kasalandı) ve tahmini değeri
CREATE OR ALTER VIEW dbo.vw_StokDurumu
AS
SELECT  t.TurAdi, p.YuzeyIslemi, p.KaliteSinifi, p.Durum,
        COUNT(*)                     AS PlakaAdedi,
        SUM(p.Alan_m2)               AS Toplam_m2,
        SUM(p.Alan_m2 * t.SatisFiyati_m2 * dbo.fn_KaliteKatsayisi(p.KaliteSinifi)) AS TahminiDeger_TL
FROM dbo.Plakalar p
JOIN dbo.Bloklar b       ON b.BlokID = p.BlokID
JOIN dbo.MermerTurleri t ON t.TurID  = b.TurID
WHERE p.Durum IN (N'Stokta', N'Kasalandı')
GROUP BY t.TurAdi, p.YuzeyIslemi, p.KaliteSinifi, p.Durum;
GO

-- Kasaların doluluk oranı ve gittiği müşteri
CREATE OR ALTER VIEW dbo.vw_KasaListesi
AS
SELECT  k.KasaID, k.KasaKod, t.TurAdi, k.OlusturmaTarihi, k.ToplamPlakaSayisi,
        k.ToplamAlan_m2, k.Kapasite_m2,
        CAST(100.0 * k.ToplamAlan_m2 / k.Kapasite_m2 AS DECIMAL(5,1)) AS Doluluk_Yuzde,
        k.Durum, sv.SevkTarihi, m.FirmaAdi AS Musteri
FROM dbo.Kasalar k
LEFT JOIN dbo.MermerTurleri t ON t.TurID      = k.TurID
LEFT JOIN dbo.Sevkiyatlar sv  ON sv.SevkiyatID = k.SevkiyatID
LEFT JOIN dbo.Siparisler s    ON s.SiparisID   = sv.SiparisID
LEFT JOIN dbo.Musteriler m    ON m.MusteriID   = s.MusteriID;
GO

-- Sipariş takibi: ne kadar istendi, ne kadar gönderildi, ne kaldı
CREATE OR ALTER VIEW dbo.vw_SiparisTakip
AS
SELECT  s.SiparisID, m.FirmaAdi, m.Ulke, t.TurAdi, s.SiparisTarihi,
        s.Talep_m2,
        ISNULL(sv.Sevk_m2, 0)                         AS SevkEdilen_m2,
        CASE WHEN s.Talep_m2 - ISNULL(sv.Sevk_m2, 0) < 0 THEN 0
             ELSE s.Talep_m2 - ISNULL(sv.Sevk_m2, 0) END AS Kalan_m2,
        s.BirimFiyat_m2,
        CAST(s.Talep_m2 * s.BirimFiyat_m2 AS DECIMAL(14,2)) AS SiparisTutari_TL,
        s.Durum
FROM dbo.Siparisler s
JOIN dbo.Musteriler m    ON m.MusteriID = s.MusteriID
JOIN dbo.MermerTurleri t ON t.TurID     = s.TurID
OUTER APPLY (SELECT SUM(Toplam_m2) AS Sevk_m2
             FROM dbo.Sevkiyatlar WHERE SiparisID = s.SiparisID) sv;
GO
