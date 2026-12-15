/* =====================================================================
   Dosya 07 : Rapor ve analiz sorguları (DQL örnek seti)
   Her sorgu bağımsız çalıştırılabilir. Başlıkta kullanılan T-SQL özelliği yazılıdır.
   ===================================================================== */
USE MermerUretimVT;
GO

/* S1 — INNER JOIN + GROUP BY + HAVING
   Ortalama fire oranı %30'un üzerinde olan mermer türleri                */
SELECT t.TurAdi,
       COUNT(*)                                  AS KesilenBlok,
       CAST(AVG(dbo.fn_BlokFireOrani(b.BlokID)) AS DECIMAL(5,2)) AS OrtFire_Yuzde
FROM dbo.Bloklar b
JOIN dbo.MermerTurleri t ON t.TurID = b.TurID
WHERE b.Durum = N'Kesildi'
GROUP BY t.TurAdi
HAVING AVG(dbo.fn_BlokFireOrani(b.BlokID)) > 30
ORDER BY OrtFire_Yuzde DESC;
GO

/* S2 — LEFT JOIN + IS NULL (anti-join)
   Hiç sipariş vermemiş müşteriler                                         */
SELECT m.FirmaAdi, m.Sehir
FROM dbo.Musteriler m
LEFT JOIN dbo.Siparisler s ON s.MusteriID = m.MusteriID
WHERE s.SiparisID IS NULL;
GO

/* S3 — NOT EXISTS (ilişkili alt sorgu)
   Kesilmiş ama hiçbir plakası henüz satılmamış (sevk edilmemiş) bloklar   */
SELECT b.BlokKod, b.GelisTarihi
FROM dbo.Bloklar b
WHERE b.Durum = N'Kesildi'
  AND NOT EXISTS (SELECT 1 FROM dbo.Plakalar p
                  WHERE p.BlokID = b.BlokID AND p.Durum = N'Sevk Edildi');
GO

/* S4 — Skaler alt sorgu
   Ortalamanın üzerinde ağırlığa sahip bloklar                             */
SELECT BlokKod, Agirlik_Ton
FROM dbo.Bloklar
WHERE Agirlik_Ton > (SELECT AVG(Agirlik_Ton) FROM dbo.Bloklar)
ORDER BY Agirlik_Ton DESC;
GO

/* S5 — CTE + ROW_NUMBER() OVER (PARTITION BY)
   Her mermer türünün en verimli (en düşük fireli) 2 bloğu                 */
WITH Sirali AS (
    SELECT TurAdi, BlokKod, FireOrani_Yuzde,
           ROW_NUMBER() OVER (PARTITION BY TurAdi ORDER BY FireOrani_Yuzde) AS Sira
    FROM dbo.vw_UretimVerimlilikRaporu
    WHERE FireOrani_Yuzde IS NOT NULL
)
SELECT TurAdi, BlokKod, FireOrani_Yuzde
FROM Sirali WHERE Sira <= 2
ORDER BY TurAdi, Sira;
GO

/* S6 — Pencere fonksiyonu LAG()
   Aylık üretim (m²) ve bir önceki aya göre değişim yüzdesi                */
WITH Aylik AS (
    SELECT DATEFROMPARTS(YEAR(KesimTarihi), MONTH(KesimTarihi), 1) AS Ay,
           SUM(Alan_m2) AS Uretim_m2
    FROM dbo.Plakalar
    GROUP BY DATEFROMPARTS(YEAR(KesimTarihi), MONTH(KesimTarihi), 1)
)
SELECT FORMAT(Ay, 'MMMM yyyy', 'tr-TR') AS Donem,
       Uretim_m2,
       LAG(Uretim_m2) OVER (ORDER BY Ay)  AS OncekiAy_m2,
       CAST(100.0 * (Uretim_m2 - LAG(Uretim_m2) OVER (ORDER BY Ay))
            / NULLIF(LAG(Uretim_m2) OVER (ORDER BY Ay), 0) AS DECIMAL(6,1)) AS Degisim_Yuzde
FROM Aylik
ORDER BY Ay;
GO

/* S7 — Özyinelemeli (recursive) CTE
   Aralık ayının her günü için kesim yapılan plaka sayısı (boş günler 0)   */
WITH Gunler AS (
    SELECT CAST('2026-12-01' AS DATE) AS Gun
    UNION ALL
    SELECT DATEADD(DAY, 1, Gun) FROM Gunler WHERE Gun < '2026-12-31'
)
SELECT g.Gun, FORMAT(g.Gun, 'dddd', 'tr-TR') AS GunAdi, COUNT(p.PlakaID) AS KesilenPlaka
FROM Gunler g
LEFT JOIN dbo.Plakalar p ON p.KesimTarihi = g.Gun
GROUP BY g.Gun
ORDER BY g.Gun
OPTION (MAXRECURSION 40);
GO

/* S8 — CROSS APPLY + tablo döndüren fonksiyon
   Her müşterinin en büyük siparişi                                        */
SELECT m.FirmaAdi, x.SiparisTarihi, x.TurAdi, x.Talep_m2, x.Tutar_TL
FROM dbo.Musteriler m
CROSS APPLY (SELECT TOP 1 * FROM dbo.fn_MusteriSiparisGecmisi(m.MusteriID)
             ORDER BY Tutar_TL DESC) x
ORDER BY x.Tutar_TL DESC;
GO

/* S9 — UNION ALL ile birleşik hareket dökümü (blok girişi + sevkiyat)     */
SELECT GelisTarihi AS Tarih, N'Blok Girişi' AS Hareket, BlokKod AS Belge, Hacim_m3 AS Miktar, N'm³' AS Birim
FROM dbo.Bloklar
UNION ALL
SELECT SevkTarihi, N'Sevkiyat', CONCAT(N'SVK-', SevkiyatID), Toplam_m2, N'm²'
FROM dbo.Sevkiyatlar
ORDER BY Tarih DESC;
GO

/* S10 — CASE ile sınıflandırma: kasaların doluluk seviyeleri              */
SELECT CASE WHEN Doluluk_Yuzde >= 90 THEN N'Dolu (≥%90)'
            WHEN Doluluk_Yuzde >= 50 THEN N'Yarı dolu'
            ELSE N'Az dolu' END AS Seviye,
       COUNT(*) AS KasaSayisi
FROM dbo.vw_KasaListesi
GROUP BY CASE WHEN Doluluk_Yuzde >= 90 THEN N'Dolu (≥%90)'
              WHEN Doluluk_Yuzde >= 50 THEN N'Yarı dolu'
              ELSE N'Az dolu' END;
GO

/* S11 — Saklı yordam ve fonksiyon çağrıları                              */
EXEC dbo.sp_AylikUretimRaporu @Yil = 2026;
EXEC dbo.sp_MusteriAnalizi;
SELECT * FROM dbo.fn_DonemUretimOzeti('2026-07-01', '2026-12-31');
SELECT * FROM dbo.fn_BlokPlakalari(1);
GO

/* S12 — Sistem katalog görünümleri: projedeki veritabanı nesneleri        */
SELECT type_desc AS NesneTuru, COUNT(*) AS Adet
FROM sys.objects
WHERE is_ms_shipped = 0 AND type IN ('U','V','P','FN','IF','TF','TR','SO')
GROUP BY type_desc
ORDER BY Adet DESC;
GO
