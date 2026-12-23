/* =====================================================================
   Dosya 03 : SEQUENCE ve saklı yordamlar (Stored Procedure)
   ---------------------------------------------------------------------
   Ortak kalıp (veri değiştiren tüm yordamlarda):
       SET XACT_ABORT ON;          -- çalışma zamanı hatasında tüm işlemi geri al
       BEGIN TRY
           BEGIN TRANSACTION;
               ... iş kuralı kontrolleri (ihlalde THROW) ...
               ... INSERT / UPDATE ...
           COMMIT;
       END TRY
       BEGIN CATCH
           IF @@TRANCOUNT > 0 ROLLBACK;   -- yarım kalan hiçbir değişiklik kalmaz
           THROW;                          -- hatayı uygulamaya ilet
       END CATCH
   Özel hata numaraları 50001-50099 aralığındadır.
   ===================================================================== */
USE MermerUretimVT;
GO

-- Kasa numaraları için sıra üreteci (IDENTITY'den bağımsız, yıllık kod üretiminde kullanılır)
IF OBJECT_ID(N'dbo.seq_KasaNo', N'SO') IS NULL
    CREATE SEQUENCE dbo.seq_KasaNo AS INT START WITH 1 INCREMENT BY 1;
GO

/* =========================== KULLANICI =========================== */

CREATE OR ALTER PROCEDURE dbo.sp_KullaniciEkle
    @KullaniciAdi NVARCHAR(50),
    @AdSoyad      NVARCHAR(100),
    @Sifre        NVARCHAR(100),
    @Yetki        NVARCHAR(15)
AS
BEGIN
    SET NOCOUNT ON;
    IF LEN(@Sifre) < 4
        THROW 50001, N'Şifre en az 4 karakter olmalıdır.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Kullanicilar WHERE KullaniciAdi = @KullaniciAdi)
        THROW 50002, N'Bu kullanıcı adı zaten kayıtlı.', 1;

    DECLARE @Tuz UNIQUEIDENTIFIER = NEWID();
    INSERT INTO dbo.Kullanicilar (KullaniciAdi, AdSoyad, SifreHash, Tuz, Yetki)
    VALUES (@KullaniciAdi, @AdSoyad, dbo.fn_SifreHash(@Sifre, @Tuz), @Tuz, @Yetki);

    INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama)
    VALUES (N'Kullanicilar', N'Ekleme', SCOPE_IDENTITY(), CONCAT(@KullaniciAdi, N' (', @Yetki, N') eklendi'));
END;
GO

-- Giriş: şifre özeti karşılaştırılır; 5 hatalı denemede hesap 15 dakika
-- kilitlenir, süre dolunca kilit kendiliğinden açılır
CREATE OR ALTER PROCEDURE dbo.sp_KullaniciGiris
    @KullaniciAdi NVARCHAR(50),
    @Sifre        NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ID INT, @Hash VARBINARY(32), @Tuz UNIQUEIDENTIFIER, @Aktif BIT,
            @Kilit DATETIME2(0), @Simdi DATETIME2(0) = SYSDATETIME(), @Mesaj NVARCHAR(200);

    SELECT @ID = KullaniciID, @Hash = SifreHash, @Tuz = Tuz, @Aktif = Aktif, @Kilit = KilitBitis
    FROM dbo.Kullanicilar WHERE KullaniciAdi = @KullaniciAdi;

    IF @ID IS NULL
        THROW 50003, N'Kullanıcı adı veya şifre hatalı.', 1;
    IF @Aktif = 0
        THROW 50004, N'Hesap pasif. Yöneticinize başvurun.', 1;

    IF @Kilit > @Simdi
    BEGIN
        SET @Mesaj = CONCAT(N'Çok fazla hatalı deneme. Hesap ',
            CEILING(DATEDIFF(SECOND, @Simdi, @Kilit) / 60.0), N' dakika sonra açılacak.');
        THROW 50005, @Mesaj, 1;
    END

    IF @Kilit IS NOT NULL       -- kilit süresi dolmuş: sayaç sıfırdan başlar
        UPDATE dbo.Kullanicilar SET HataliDeneme = 0, KilitBitis = NULL WHERE KullaniciID = @ID;

    IF @Hash <> dbo.fn_SifreHash(@Sifre, @Tuz)
    BEGIN
        UPDATE dbo.Kullanicilar
        SET HataliDeneme = HataliDeneme + 1,
            KilitBitis   = CASE WHEN HataliDeneme + 1 >= 5 THEN DATEADD(MINUTE, 15, @Simdi) END
        WHERE KullaniciID = @ID;
        THROW 50003, N'Kullanıcı adı veya şifre hatalı.', 1;
    END

    UPDATE dbo.Kullanicilar SET HataliDeneme = 0, KilitBitis = NULL, SonGiris = @Simdi WHERE KullaniciID = @ID;
    INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama, Kullanici)
    VALUES (N'Kullanicilar', N'Giriş', @ID, N'Başarılı giriş', @KullaniciAdi);

    SELECT KullaniciAdi, AdSoyad, Yetki FROM dbo.Kullanicilar WHERE KullaniciID = @ID;
END;
GO

/* =========================== ÜRETİM =========================== */

-- Ocaktan gelen bloğun kabulü. Ağırlık girilmezse yoğunluk x hacim ile hesaplanır.
CREATE OR ALTER PROCEDURE dbo.sp_BlokKabul
    @BlokKod      NVARCHAR(30),
    @TurID        INT,
    @OcakID       INT,
    @En_cm        DECIMAL(6,1),
    @Boy_cm       DECIMAL(6,1),
    @Yukseklik_cm DECIMAL(6,1),
    @AlisFiyati   DECIMAL(12,2),
    @Agirlik_Ton  DECIMAL(6,2) = NULL,
    @GelisTarihi  DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        IF EXISTS (SELECT 1 FROM dbo.Bloklar WHERE BlokKod = @BlokKod)
            THROW 50010, N'Bu blok kodu zaten kayıtlı.', 1;

        IF @Agirlik_Ton IS NULL
            SELECT @Agirlik_Ton = CAST(Yogunluk_ton_m3 * @En_cm * @Boy_cm * @Yukseklik_cm / 1000000.0 AS DECIMAL(6,2))
            FROM dbo.MermerTurleri WHERE TurID = @TurID;

        INSERT INTO dbo.Bloklar (BlokKod, TurID, OcakID, GelisTarihi, En_cm, Boy_cm, Yukseklik_cm, Agirlik_Ton, AlisFiyati_TL)
        VALUES (@BlokKod, @TurID, @OcakID, ISNULL(@GelisTarihi, CAST(GETDATE() AS DATE)),
                @En_cm, @Boy_cm, @Yukseklik_cm, @Agirlik_Ton, @AlisFiyati);

        DECLARE @YeniID INT = SCOPE_IDENTITY();
        INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama)
        VALUES (N'Bloklar', N'Ekleme', @YeniID, CONCAT(@BlokKod, N' kabul edildi, ', @Agirlik_Ton, N' ton'));

        COMMIT;
        SELECT @YeniID AS BlokID, @Agirlik_Ton AS Agirlik_Ton;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

-- Bir bloktan tek seferde N adet plaka keser (WHILE döngüsü + hacim kontrolü)
CREATE OR ALTER PROCEDURE dbo.sp_PlakaKes
    @BlokID       INT,
    @Adet         INT,
    @Kalinlik_cm  DECIMAL(4,1),
    @En_cm        DECIMAL(6,1),
    @Boy_cm       DECIMAL(6,1),
    @YuzeyIslemi  NVARCHAR(15) = N'Cilalı',
    @KaliteSinifi CHAR(1) = 'A',
    @KesimTarihi  DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @BlokKod NVARCHAR(30), @Hacim DECIMAL(10,4), @MaxBoyut DECIMAL(6,1),
                @Mevcut DECIMAL(10,4), @MevcutAdet INT;

        -- UPDLOCK: aynı bloğu aynı anda iki kişi kesemesin
        SELECT @BlokKod = BlokKod, @Hacim = Hacim_m3,
               @MaxBoyut = (SELECT MAX(v) FROM (VALUES (En_cm), (Boy_cm), (Yukseklik_cm)) AS d(v))
        FROM dbo.Bloklar WITH (UPDLOCK) WHERE BlokID = @BlokID;

        IF @BlokKod IS NULL
            THROW 50011, N'Blok bulunamadı.', 1;
        IF @Adet < 1 OR @Adet > 200
            THROW 50012, N'Adet 1 ile 200 arasında olmalıdır.', 1;
        IF @En_cm > @MaxBoyut OR @Boy_cm > @MaxBoyut
            THROW 50013, N'Plaka ölçüsü blok ölçülerinden büyük olamaz.', 1;

        SELECT @Mevcut = ISNULL(SUM(Alan_m2 * Kalinlik_cm / 100.0), 0), @MevcutAdet = COUNT(*)
        FROM dbo.Plakalar WHERE BlokID = @BlokID;

        -- Fiziksel kural: kesilen toplam hacim blok hacminin %95'ini aşamaz (testere payı)
        IF @Mevcut + @Adet * (@En_cm * @Boy_cm / 10000.0) * (@Kalinlik_cm / 100.0) > @Hacim * 0.95
        BEGIN
            DECLARE @Mesaj NVARCHAR(300) = CONCAT(N'Blokta yeterli hacim yok. Kalan kullanılabilir hacim: ',
                    CAST(@Hacim * 0.95 - @Mevcut AS DECIMAL(8,3)), N' m³');
            THROW 50014, @Mesaj, 1;
        END

        DECLARE @i INT = 1;
        WHILE @i <= @Adet
        BEGIN
            INSERT INTO dbo.Plakalar (PlakaKod, BlokID, KesimTarihi, Kalinlik_cm, En_cm, Boy_cm, YuzeyIslemi, KaliteSinifi)
            VALUES (CONCAT(@BlokKod, N'-P', RIGHT(CONCAT('000', @MevcutAdet + @i), 3)),
                    @BlokID, ISNULL(@KesimTarihi, CAST(GETDATE() AS DATE)),
                    @Kalinlik_cm, @En_cm, @Boy_cm, @YuzeyIslemi, @KaliteSinifi);
            SET @i += 1;
        END

        UPDATE dbo.Bloklar SET Durum = N'Kesildi' WHERE BlokID = @BlokID AND Durum <> N'Kesildi';

        COMMIT;
        SELECT @Adet AS KesilenAdet, dbo.fn_BlokFireOrani(@BlokID) AS GuncelFireOrani;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* =========================== PAKETLEME =========================== */

CREATE OR ALTER PROCEDURE dbo.sp_KasaAc
    @Kapasite_m2 DECIMAL(6,2) = 30,
    @Tarih       DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Tarih2 DATE = ISNULL(@Tarih, CAST(GETDATE() AS DATE));
    DECLARE @No INT;
    SET @No = NEXT VALUE FOR dbo.seq_KasaNo;
    DECLARE @Kod NVARCHAR(20) = CONCAT(N'KSA-', YEAR(@Tarih2), N'-', RIGHT(CONCAT('0000', @No), 4));

    INSERT INTO dbo.Kasalar (KasaKod, Kapasite_m2, OlusturmaTarihi) VALUES (@Kod, @Kapasite_m2, @Tarih2);
    SELECT CAST(SCOPE_IDENTITY() AS INT) AS KasaID, @Kod AS KasaKod;
END;
GO

-- Plakayı kasaya yerleştirir. 4 iş kuralı kontrol edilir; biri bile
-- ihlal edilirse hiçbir tabloya yazılmaz (atomiklik).
CREATE OR ALTER PROCEDURE dbo.sp_PlakaKasala
    @PlakaID INT,
    @KasaID  INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @PlakaDurum NVARCHAR(15), @Alan DECIMAL(8,3), @PlakaTur INT,
                @KasaDurum NVARCHAR(15), @KasaTur INT, @Doluluk DECIMAL(8,3), @Kapasite DECIMAL(6,2);

        SELECT @PlakaDurum = p.Durum, @Alan = p.Alan_m2, @PlakaTur = b.TurID
        FROM dbo.Plakalar p WITH (UPDLOCK) JOIN dbo.Bloklar b ON b.BlokID = p.BlokID
        WHERE p.PlakaID = @PlakaID;

        SELECT @KasaDurum = Durum, @KasaTur = TurID, @Doluluk = ToplamAlan_m2, @Kapasite = Kapasite_m2
        FROM dbo.Kasalar WITH (UPDLOCK) WHERE KasaID = @KasaID;

        IF @PlakaDurum IS NULL      THROW 50020, N'Plaka bulunamadı.', 1;
        IF @PlakaDurum <> N'Stokta' THROW 50021, N'Plaka stokta değil (daha önce kasalanmış veya sevk edilmiş).', 1;
        IF @KasaDurum IS NULL       THROW 50022, N'Kasa bulunamadı.', 1;
        IF @KasaDurum <> N'Açık'    THROW 50023, N'Kasa kapalı; yalnızca açık kasaya plaka eklenebilir.', 1;
        IF @KasaTur IS NOT NULL AND @KasaTur <> @PlakaTur
                                    THROW 50024, N'Bir kasaya yalnızca tek tür mermer konabilir.', 1;
        IF @Doluluk + @Alan > @Kapasite
        BEGIN
            DECLARE @Mesaj NVARCHAR(300) = CONCAT(N'Kasa kapasitesi aşılıyor. Kalan: ',
                    CAST(@Kapasite - @Doluluk AS DECIMAL(6,2)), N' m², plaka: ', CAST(@Alan AS DECIMAL(6,2)), N' m²');
            THROW 50025, @Mesaj, 1;
        END

        INSERT INTO dbo.KasaDetay (KasaID, PlakaID) VALUES (@KasaID, @PlakaID);

        UPDATE dbo.Plakalar SET Durum = N'Kasalandı' WHERE PlakaID = @PlakaID;

        UPDATE dbo.Kasalar
        SET ToplamPlakaSayisi = ToplamPlakaSayisi + 1,
            ToplamAlan_m2     = ToplamAlan_m2 + @Alan,
            TurID             = ISNULL(TurID, @PlakaTur)
        WHERE KasaID = @KasaID;          -- %90 doluluğu geçerse trigger kasayı kapatır

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_KasaKapat
    @KasaID INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Durum NVARCHAR(15), @Adet INT;
    SELECT @Durum = Durum, @Adet = ToplamPlakaSayisi FROM dbo.Kasalar WHERE KasaID = @KasaID;

    IF @Durum IS NULL       THROW 50026, N'Kasa bulunamadı.', 1;
    IF @Durum <> N'Açık'    THROW 50027, N'Kasa zaten kapalı.', 1;
    IF @Adet = 0            THROW 50028, N'Boş kasa kapatılamaz.', 1;

    UPDATE dbo.Kasalar SET Durum = N'Kapalı' WHERE KasaID = @KasaID;
    INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama)
    VALUES (N'Kasalar', N'Kapatma', @KasaID, N'Kasa elle kapatıldı');
END;
GO

/* =========================== SATIŞ =========================== */

CREATE OR ALTER PROCEDURE dbo.sp_SiparisOlustur
    @MusteriID     INT,
    @TurID         INT,
    @Talep_m2      DECIMAL(10,2),
    @BirimFiyat_m2 DECIMAL(10,2) = NULL,     -- girilmezse türün liste fiyatı
    @SiparisTarihi DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Musteriler WHERE MusteriID = @MusteriID)
        THROW 50030, N'Müşteri bulunamadı.', 1;

    IF @BirimFiyat_m2 IS NULL
        SELECT @BirimFiyat_m2 = SatisFiyati_m2 FROM dbo.MermerTurleri WHERE TurID = @TurID;

    INSERT INTO dbo.Siparisler (MusteriID, TurID, SiparisTarihi, Talep_m2, BirimFiyat_m2)
    VALUES (@MusteriID, @TurID, ISNULL(@SiparisTarihi, CAST(GETDATE() AS DATE)), @Talep_m2, @BirimFiyat_m2);

    SELECT CAST(SCOPE_IDENTITY() AS INT) AS SiparisID;
END;
GO

-- Bir siparişe ait kasaları tek seferde sevk eder.
-- @KasaListesi: virgülle ayrılmış KasaID listesi, ör. '4,7,9'
CREATE OR ALTER PROCEDURE dbo.sp_SevkiyatOlustur
    @SiparisID   INT,
    @AracPlaka   NVARCHAR(15),
    @KasaListesi NVARCHAR(MAX),
    @SevkTarihi  DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SipTur INT, @SipDurum NVARCHAR(15), @Talep DECIMAL(10,2);
        SELECT @SipTur = TurID, @SipDurum = Durum, @Talep = Talep_m2
        FROM dbo.Siparisler WITH (UPDLOCK) WHERE SiparisID = @SiparisID;

        IF @SipTur IS NULL                            THROW 50031, N'Sipariş bulunamadı.', 1;
        IF @SipDurum IN (N'Tamamlandı', N'İptal')    THROW 50032, N'Tamamlanmış veya iptal edilmiş siparişe sevkiyat yapılamaz.', 1;

        -- Virgüllü listeyi tabloya çevir (STRING_SPLIT)
        DECLARE @Kasalar TABLE (KasaID INT PRIMARY KEY);
        INSERT INTO @Kasalar (KasaID)
        SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(value)) AS INT)
        FROM STRING_SPLIT(@KasaListesi, ',')
        WHERE TRY_CAST(LTRIM(RTRIM(value)) AS INT) IS NOT NULL;

        IF NOT EXISTS (SELECT 1 FROM @Kasalar)
            THROW 50033, N'Sevk edilecek kasa seçilmedi.', 1;
        IF EXISTS (SELECT 1 FROM @Kasalar x LEFT JOIN dbo.Kasalar k ON k.KasaID = x.KasaID
                   WHERE k.KasaID IS NULL OR k.Durum <> N'Kapalı')
            THROW 50034, N'Listede bulunmayan veya kapatılmamış kasa var. Yalnızca kapalı kasalar sevk edilir.', 1;
        IF EXISTS (SELECT 1 FROM @Kasalar x JOIN dbo.Kasalar k ON k.KasaID = x.KasaID WHERE k.TurID <> @SipTur)
            THROW 50035, N'Kasalardaki mermer türü siparişteki türle uyuşmuyor.', 1;

        DECLARE @Adet INT, @M2 DECIMAL(10,2);
        SELECT @Adet = COUNT(*), @M2 = SUM(k.ToplamAlan_m2)
        FROM @Kasalar x JOIN dbo.Kasalar k ON k.KasaID = x.KasaID;

        INSERT INTO dbo.Sevkiyatlar (SiparisID, SevkTarihi, AracPlaka, ToplamKasa, Toplam_m2)
        VALUES (@SiparisID, ISNULL(@SevkTarihi, CAST(GETDATE() AS DATE)), @AracPlaka, @Adet, @M2);
        DECLARE @SevkiyatID INT = SCOPE_IDENTITY();

        UPDATE k SET Durum = N'Sevk Edildi', SevkiyatID = @SevkiyatID
        FROM dbo.Kasalar k JOIN @Kasalar x ON x.KasaID = k.KasaID;

        UPDATE p SET Durum = N'Sevk Edildi'
        FROM dbo.Plakalar p
        JOIN dbo.KasaDetay kd ON kd.PlakaID = p.PlakaID
        JOIN @Kasalar x       ON x.KasaID   = kd.KasaID;

        -- Toplam sevk edilen miktar talebi karşıladıysa sipariş tamamlanır
        UPDATE dbo.Siparisler
        SET Durum = CASE WHEN (SELECT SUM(Toplam_m2) FROM dbo.Sevkiyatlar WHERE SiparisID = @SiparisID) >= @Talep
                         THEN N'Tamamlandı' ELSE N'Kısmi Sevk' END
        WHERE SiparisID = @SiparisID;

        COMMIT;
        SELECT @SevkiyatID AS SevkiyatID, @Adet AS KasaSayisi, @M2 AS Toplam_m2;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SiparisIptal
    @SiparisID INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Sevkiyatlar WHERE SiparisID = @SiparisID)
        THROW 50036, N'Sevkiyatı yapılmış sipariş iptal edilemez.', 1;
    UPDATE dbo.Siparisler SET Durum = N'İptal' WHERE SiparisID = @SiparisID AND Durum = N'Bekliyor';
    IF @@ROWCOUNT = 0
        THROW 50037, N'Yalnızca bekleyen siparişler iptal edilebilir.', 1;
END;
GO

/* =========================== RAPORLAR =========================== */

-- Yönetici paneli için tek satırlık özet (alt sorgular)
CREATE OR ALTER PROCEDURE dbo.sp_DashboardOzet
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        (SELECT COUNT(*) FROM dbo.Bloklar WHERE Durum = N'Ham')                            AS BekleyenBlok,
        (SELECT ISNULL(SUM(Agirlik_Ton), 0) FROM dbo.Bloklar WHERE Durum = N'Ham')         AS BekleyenTon,
        (SELECT COUNT(*) FROM dbo.Plakalar WHERE Durum = N'Stokta')                        AS StoktakiPlaka,
        (SELECT ISNULL(SUM(Alan_m2), 0) FROM dbo.Plakalar WHERE Durum IN (N'Stokta', N'Kasalandı')) AS SatilabilirStok_m2,
        (SELECT ISNULL(SUM(TahminiDeger_TL), 0) FROM dbo.vw_StokDurumu)                    AS StokDegeri_TL,
        (SELECT AVG(FireOrani_Yuzde) FROM dbo.vw_UretimVerimlilikRaporu WHERE Durum = N'Kesildi') AS OrtalamaFire,
        (SELECT COUNT(*) FROM dbo.Kasalar WHERE Durum = N'Kapalı')                         AS SevkeHazirKasa,
        (SELECT COUNT(*) FROM dbo.Siparisler WHERE Durum IN (N'Bekliyor', N'Kısmi Sevk'))  AS AcikSiparis,
        (SELECT ISNULL(SUM(s.Toplam_m2 * sp.BirimFiyat_m2), 0)
           FROM dbo.Sevkiyatlar s JOIN dbo.Siparisler sp ON sp.SiparisID = s.SiparisID)    AS SevkEdilenCiro_TL;
END;
GO

-- Seçilen yıl için mermer türü x ay üretim matrisi (PIVOT)
CREATE OR ALTER PROCEDURE dbo.sp_AylikUretimRaporu
    @Yil INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TurAdi,
           ISNULL([1],0) AS Ocak,  ISNULL([2],0) AS Subat, ISNULL([3],0) AS Mart,
           ISNULL([4],0) AS Nisan, ISNULL([5],0) AS Mayis, ISNULL([6],0) AS Haziran,
           ISNULL([7],0) AS Temmuz, ISNULL([8],0) AS Agustos, ISNULL([9],0) AS Eylul,
           ISNULL([10],0) AS Ekim, ISNULL([11],0) AS Kasim, ISNULL([12],0) AS Aralik,
           ISNULL([1],0)+ISNULL([2],0)+ISNULL([3],0)+ISNULL([4],0)+ISNULL([5],0)+ISNULL([6],0)
          +ISNULL([7],0)+ISNULL([8],0)+ISNULL([9],0)+ISNULL([10],0)+ISNULL([11],0)+ISNULL([12],0) AS YilToplam
    FROM (
        SELECT t.TurAdi, MONTH(p.KesimTarihi) AS Ay, p.Alan_m2
        FROM dbo.Plakalar p
        JOIN dbo.Bloklar b       ON b.BlokID = p.BlokID
        JOIN dbo.MermerTurleri t ON t.TurID  = b.TurID
        WHERE YEAR(p.KesimTarihi) = @Yil
    ) AS Kaynak
    PIVOT (SUM(Alan_m2) FOR Ay IN ([1],[2],[3],[4],[5],[6],[7],[8],[9],[10],[11],[12])) AS Pvt
    ORDER BY YilToplam DESC;
END;
GO

-- Müşteri analizi: pencere (window) fonksiyonları ile sıralama ve pay
CREATE OR ALTER PROCEDURE dbo.sp_MusteriAnalizi
AS
BEGIN
    SET NOCOUNT ON;
    WITH Ciro AS (                                   -- CTE
        SELECT m.FirmaAdi, m.Ulke,
               COUNT(DISTINCT s.SiparisID)                       AS SiparisSayisi,
               SUM(sv.Toplam_m2)                                 AS SevkEdilen_m2,
               SUM(sv.Toplam_m2 * s.BirimFiyat_m2)               AS Ciro_TL
        FROM dbo.Musteriler m
        JOIN dbo.Siparisler s   ON s.MusteriID = m.MusteriID
        JOIN dbo.Sevkiyatlar sv ON sv.SiparisID = s.SiparisID
        GROUP BY m.FirmaAdi, m.Ulke
    )
    SELECT RANK() OVER (ORDER BY Ciro_TL DESC)                          AS Sira,
           FirmaAdi, Ulke, SiparisSayisi, SevkEdilen_m2, Ciro_TL,
           CAST(100.0 * Ciro_TL / SUM(Ciro_TL) OVER () AS DECIMAL(5,1))  AS CiroPayi_Yuzde,
           CAST(100.0 * SUM(Ciro_TL) OVER (ORDER BY Ciro_TL DESC ROWS UNBOUNDED PRECEDING)
                / SUM(Ciro_TL) OVER () AS DECIMAL(5,1))                  AS KumulatifPay_Yuzde
    FROM Ciro
    ORDER BY Sira;
END;
GO
