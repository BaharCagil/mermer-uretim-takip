/* =====================================================================
   Dosya 08 : Sunum demo senaryosu — iş kuralları ve transaction
   ---------------------------------------------------------------------
   Her adım TRY/CATCH içinde çalışır; hata mesajı ekrana basılır.
   Hatalı işlemlerin veritabanında HİÇBİR iz bırakmadığı, önce/sonra
   sayımlarıyla gösterilir. Demo sonunda veriler değişmemiş olur.
   ===================================================================== */
USE MermerUretimVT;
GO
SET NOCOUNT ON;

PRINT N'===== DEMO 1: Kapasite aşımı — transaction geri alınır =====';
-- 6 m²'lik küçük bir deneme kasası açılır, büyük bir plaka konur
DECLARE @K TABLE (KasaID INT, KasaKod NVARCHAR(20));
DECLARE @Kasa INT, @Plaka1 INT, @Plaka2 INT;
INSERT INTO @K EXEC dbo.sp_KasaAc @Kapasite_m2 = 6;
SELECT @Kasa = KasaID FROM @K;
SELECT TOP 1 @Plaka1 = PlakaID FROM dbo.Plakalar WHERE Durum = N'Stokta' ORDER BY Alan_m2 DESC;
EXEC dbo.sp_PlakaKasala @Plaka1, @Kasa;                         -- ilk plaka sığar (~4,5 m²)

SELECT TOP 1 @Plaka2 = p.PlakaID FROM dbo.Plakalar p JOIN dbo.Bloklar b ON b.BlokID = p.BlokID
WHERE p.Durum = N'Stokta' AND b.TurID = (SELECT TurID FROM dbo.Kasalar WHERE KasaID = @Kasa)
ORDER BY p.Alan_m2 DESC;

DECLARE @Once INT = (SELECT COUNT(*) FROM dbo.KasaDetay);
BEGIN TRY
    EXEC dbo.sp_PlakaKasala @Plaka2, @Kasa;                     -- ikincisi sığmaz
END TRY
BEGIN CATCH
    PRINT CONCAT(N'  HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
DECLARE @Sonra INT = (SELECT COUNT(*) FROM dbo.KasaDetay);
DECLARE @Durum2 NVARCHAR(15) = (SELECT Durum FROM dbo.Plakalar WHERE PlakaID = @Plaka2);
PRINT CONCAT(N'  KasaDetay satır sayısı önce: ', @Once, N'  sonra: ', @Sonra,
             N'  | 2. plakanın durumu hâlâ: ', @Durum2);

-- Deneme kasasını temizle (veriler demo öncesi hâline döner)
DELETE FROM dbo.KasaDetay WHERE KasaID = @Kasa;
UPDATE dbo.Plakalar SET Durum = N'Stokta' WHERE PlakaID = @Plaka1;
DELETE FROM dbo.Kasalar WHERE KasaID = @Kasa;
GO

PRINT N'===== DEMO 2: Aynı plakayı ikinci kez kasalama =====';
DECLARE @Plaka INT = (SELECT TOP 1 PlakaID FROM dbo.Plakalar WHERE Durum = N'Kasalandı');
DECLARE @Kasa  INT = (SELECT TOP 1 KasaID  FROM dbo.Kasalar  WHERE Durum = N'Açık');
BEGIN TRY
    EXEC dbo.sp_PlakaKasala @Plaka, @Kasa;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'  HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
GO

PRINT N'===== DEMO 3: Farklı türden kasa ile sevkiyat — hiçbir tablo değişmez =====';
DECLARE @Siparis INT = (SELECT TOP 1 SiparisID FROM dbo.Siparisler WHERE Durum IN (N'Bekliyor', N'Kısmi Sevk'));
DECLARE @SipTur  INT = (SELECT TurID FROM dbo.Siparisler WHERE SiparisID = @Siparis);
-- 1 uygun + 1 yanlış türde kapalı kasa
DECLARE @Liste NVARCHAR(100) = CONCAT(
    (SELECT TOP 1 KasaID FROM dbo.Kasalar WHERE Durum = N'Kapalı' AND TurID =  @SipTur), N',',
    (SELECT TOP 1 KasaID FROM dbo.Kasalar WHERE Durum = N'Kapalı' AND TurID <> @SipTur));
DECLARE @SevkOnce INT = (SELECT COUNT(*) FROM dbo.Sevkiyatlar),
        @KapaliOnce INT = (SELECT COUNT(*) FROM dbo.Kasalar WHERE Durum = N'Kapalı');
BEGIN TRY
    EXEC dbo.sp_SevkiyatOlustur @Siparis, N'23 DEMO 01', @Liste;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'  HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
DECLARE @SevkSonra INT = (SELECT COUNT(*) FROM dbo.Sevkiyatlar),
        @KapaliSonra INT = (SELECT COUNT(*) FROM dbo.Kasalar WHERE Durum = N'Kapalı');
PRINT CONCAT(N'  Sevkiyat sayısı ', @SevkOnce, N' → ', @SevkSonra,
             N' | Kapalı kasa ', @KapaliOnce, N' → ', @KapaliSonra);
GO

PRINT N'===== DEMO 4: Plakası kesilmiş bloğu silme (INSTEAD OF trigger) =====';
BEGIN TRY
    DELETE FROM dbo.Bloklar WHERE BlokID = 1;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'  HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
GO

PRINT N'===== DEMO 5: CHECK kısıtı — negatif ölçü girilemez =====';
BEGIN TRY
    EXEC dbo.sp_BlokKabul N'BLK-DEMO', 1, 1, -150, 280, 140, 1000;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'  HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
GO

PRINT N'===== DEMO 6: DDL trigger — tablo silinemez =====';
BEGIN TRY
    DROP TABLE dbo.IslemLog;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'  HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
GO

PRINT N'===== DEMO 7: 5 hatalı giriş — hesap 15 dakika kilitlenir, sonra açılır =====';
EXEC dbo.sp_KullaniciEkle N'demo_kilit', N'Kilit Denemesi', N'dogru1', N'Operatör';
DECLARE @i INT = 1;
WHILE @i <= 5
BEGIN
    BEGIN TRY
        EXEC dbo.sp_KullaniciGiris N'demo_kilit', N'yanlis';
    END TRY
    BEGIN CATCH
        PRINT CONCAT(N'  ', @i, N'. deneme — HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH
    SET @i += 1;
END
BEGIN TRY
    EXEC dbo.sp_KullaniciGiris N'demo_kilit', N'dogru1';        -- şifre doğru ama hesap kilitli
    PRINT N'  BEKLENMEDİK: kilitli hesap giriş yaptı';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'  Doğru şifre, kilitliyken — HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
-- 15 dakika geçmiş gibi yap
UPDATE dbo.Kullanicilar SET KilitBitis = DATEADD(MINUTE, -1, SYSDATETIME()) WHERE KullaniciAdi = N'demo_kilit';
BEGIN TRY
    EXEC dbo.sp_KullaniciGiris N'demo_kilit', N'dogru1';
    PRINT N'  Süre dolunca: giriş başarılı';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'  BEKLENMEDİK HATA ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
DELETE FROM dbo.Kullanicilar WHERE KullaniciAdi = N'demo_kilit';
GO

PRINT N'===== Son 8 log kaydı =====';
SELECT TOP 8 Tarih, Tablo, IslemTipi, Aciklama, Kullanici FROM dbo.IslemLog ORDER BY LogID DESC;
GO
