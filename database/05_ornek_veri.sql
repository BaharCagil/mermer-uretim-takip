/* =====================================================================
   Dosya 05 : Örnek veri (Temmuz - Aralık 2026 arası kurgusal işletme verisi)
   ---------------------------------------------------------------------
   Veriler doğrudan INSERT ile değil, mümkün olduğunca SAKLI YORDAMLAR
   üzerinden yüklenir; böylece tüm iş kuralları, trigger'lar ve log
   kayıtları gerçek kullanımdaki gibi çalışır.
   Müşteri firmaları ve fiyatlar kurgusaldır.
   ===================================================================== */
USE MermerUretimVT;
GO
SET NOCOUNT ON;

INSERT INTO dbo.Ocaklar (OcakAdi, Il, Ilce) VALUES
 (N'Alacakaya Ocağı', N'Elazığ', N'Alacakaya'),
 (N'İscehisar Ocağı', N'Afyonkarahisar', N'İscehisar'),
 (N'Milas Ocağı', N'Muğla', N'Milas'),
 (N'Kaklık Ocağı', N'Denizli', N'Honaz'),
 (N'Bucak Ocağı', N'Burdur', N'Bucak');

INSERT INTO dbo.MermerTurleri (TurAdi, RenkKodu, Yogunluk_ton_m3, SatisFiyati_m2) VALUES
 (N'Elazığ Vişne',      '#6A1128', 2.70, 1450),
 (N'Afyon Beyaz',       '#BFC5CC', 2.71, 1150),
 (N'Muğla Beyaz',       '#8E9AA6', 2.70,  980),
 (N'Denizli Traverten', '#C19A6B', 2.45,  720),
 (N'Burdur Bej',        '#D8B98A', 2.68,  850);
GO

-- Kullanıcılar (şifreler SHA2-256 + tuz ile saklanır)
EXEC dbo.sp_KullaniciEkle N'admin',     N'Bahar Çağıl',     N'1234', N'Yönetici';
EXEC dbo.sp_KullaniciEkle N'asya',      N'Asya Berker',     N'1234', N'Yönetici';
EXEC dbo.sp_KullaniciEkle N'saha_isci', N'Saha Operatörü',  N'0000', N'Operatör';
GO

-- ---------- BLOK KABULÜ (sp_BlokKabul) ----------
EXEC dbo.sp_BlokKabul N'BLK-26-001', 1, 1, 160, 300, 170, 175400.00, NULL, '2026-07-01';
EXEC dbo.sp_BlokKabul N'BLK-26-002', 2, 2, 150, 300, 170, 127400.00, NULL, '2026-07-08';
EXEC dbo.sp_BlokKabul N'BLK-26-003', 1, 1, 180, 290, 140, 141300.00, NULL, '2026-07-19';
EXEC dbo.sp_BlokKabul N'BLK-26-004', 3, 3, 140, 280, 130, 68200.00, NULL, '2026-07-23';
EXEC dbo.sp_BlokKabul N'BLK-26-005', 4, 4, 190, 280, 140, 65900.00, NULL, '2026-08-03';
EXEC dbo.sp_BlokKabul N'BLK-26-006', 2, 2, 160, 290, 170, 133000.00, NULL, '2026-08-10';
EXEC dbo.sp_BlokKabul N'BLK-26-007', 5, 5, 140, 300, 170, 79400.00, NULL, '2026-08-17';
EXEC dbo.sp_BlokKabul N'BLK-26-008', 1, 1, 150, 310, 170, 160900.00, NULL, '2026-08-26';
EXEC dbo.sp_BlokKabul N'BLK-26-009', 3, 3, 160, 290, 160, 93700.00, NULL, '2026-09-01';
EXEC dbo.sp_BlokKabul N'BLK-26-010', 4, 4, 140, 290, 170, 65100.00, NULL, '2026-09-10';
EXEC dbo.sp_BlokKabul N'BLK-26-011', 2, 2, 170, 300, 150, 133200.00, NULL, '2026-09-18';
EXEC dbo.sp_BlokKabul N'BLK-26-012', 1, 1, 180, 300, 130, 149200.00, NULL, '2026-09-25';
EXEC dbo.sp_BlokKabul N'BLK-26-013', 5, 5, 140, 310, 170, 90100.00, NULL, '2026-10-01';
EXEC dbo.sp_BlokKabul N'BLK-26-014', 3, 3, 190, 300, 160, 122500.00, NULL, '2026-10-07';
EXEC dbo.sp_BlokKabul N'BLK-26-015', 4, 4, 150, 260, 160, 57700.00, NULL, '2026-10-18';
EXEC dbo.sp_BlokKabul N'BLK-26-016', 2, 2, 180, 290, 150, 130200.00, NULL, '2026-10-25';
EXEC dbo.sp_BlokKabul N'BLK-26-017', 1, 1, 170, 290, 140, 140200.00, NULL, '2026-11-02';
EXEC dbo.sp_BlokKabul N'BLK-26-018', 5, 5, 140, 260, 140, 60100.00, NULL, '2026-11-09';
EXEC dbo.sp_BlokKabul N'BLK-26-019', 4, 4, 180, 290, 150, 75200.00, NULL, '2026-11-17';
EXEC dbo.sp_BlokKabul N'BLK-26-020', 3, 3, 190, 290, 160, 119200.00, NULL, '2026-11-24';
EXEC dbo.sp_BlokKabul N'BLK-26-021', 1, 1, 170, 300, 130, 146600.00, NULL, '2026-12-03';
EXEC dbo.sp_BlokKabul N'BLK-26-022', 2, 2, 170, 260, 160, 120200.00, NULL, '2026-12-09';
GO

-- ---------- PLAKA KESİMİ (sp_PlakaKes) ----------
EXEC dbo.sp_PlakaKes 1, 40, 2, 160, 290, N'Cilalı', 'A', '2026-07-13';
EXEC dbo.sp_PlakaKes 1, 10, 2, 160, 290, N'Cilalı', 'B', '2026-07-13';
EXEC dbo.sp_PlakaKes 1, 5, 2, 160, 290, N'Cilalı', 'C', '2026-07-13';
EXEC dbo.sp_PlakaKes 2, 38, 2, 160, 290, N'Honlu', 'A', '2026-07-19';
EXEC dbo.sp_PlakaKes 2, 9, 2, 160, 290, N'Honlu', 'B', '2026-07-19';
EXEC dbo.sp_PlakaKes 2, 5, 2, 160, 290, N'Honlu', 'C', '2026-07-19';
EXEC dbo.sp_PlakaKes 3, 41, 2, 130, 280, N'Cilalı', 'A', '2026-07-24';
EXEC dbo.sp_PlakaKes 3, 15, 2, 130, 280, N'Cilalı', 'B', '2026-07-24';
EXEC dbo.sp_PlakaKes 3, 7, 2, 130, 280, N'Cilalı', 'C', '2026-07-24';
EXEC dbo.sp_PlakaKes 4, 31, 2, 120, 270, N'Cilalı', 'A', '2026-07-27';
EXEC dbo.sp_PlakaKes 4, 10, 2, 120, 270, N'Cilalı', 'B', '2026-07-27';
EXEC dbo.sp_PlakaKes 4, 5, 2, 120, 270, N'Cilalı', 'C', '2026-07-27';
EXEC dbo.sp_PlakaKes 5, 38, 2, 130, 270, N'Ham', 'A', '2026-08-10';
EXEC dbo.sp_PlakaKes 5, 17, 2, 130, 270, N'Ham', 'B', '2026-08-10';
EXEC dbo.sp_PlakaKes 5, 8, 2, 130, 270, N'Ham', 'C', '2026-08-10';
EXEC dbo.sp_PlakaKes 6, 34, 2, 160, 280, N'Honlu', 'A', '2026-08-18';
EXEC dbo.sp_PlakaKes 6, 13, 2, 160, 280, N'Honlu', 'B', '2026-08-18';
EXEC dbo.sp_PlakaKes 6, 6, 2, 160, 280, N'Honlu', 'C', '2026-08-18';
EXEC dbo.sp_PlakaKes 7, 29, 2, 160, 290, N'Eskitme', 'A', '2026-08-23';
EXEC dbo.sp_PlakaKes 7, 13, 2, 160, 290, N'Eskitme', 'B', '2026-08-23';
EXEC dbo.sp_PlakaKes 7, 6, 2, 160, 290, N'Eskitme', 'C', '2026-08-23';
EXEC dbo.sp_PlakaKes 8, 28, 3, 160, 300, N'Honlu', 'A', '2026-08-31';
EXEC dbo.sp_PlakaKes 8, 7, 3, 160, 300, N'Honlu', 'B', '2026-08-31';
EXEC dbo.sp_PlakaKes 8, 3, 3, 160, 300, N'Honlu', 'C', '2026-08-31';
EXEC dbo.sp_PlakaKes 9, 24, 3, 150, 280, N'Cilalı', 'A', '2026-09-09';
EXEC dbo.sp_PlakaKes 9, 10, 3, 150, 280, N'Cilalı', 'B', '2026-09-09';
EXEC dbo.sp_PlakaKes 9, 5, 3, 150, 280, N'Cilalı', 'C', '2026-09-09';
EXEC dbo.sp_PlakaKes 10, 32, 2, 160, 280, N'Eskitme', 'A', '2026-09-20';
EXEC dbo.sp_PlakaKes 10, 12, 2, 160, 280, N'Eskitme', 'B', '2026-09-20';
EXEC dbo.sp_PlakaKes 10, 6, 2, 160, 280, N'Eskitme', 'C', '2026-09-20';
EXEC dbo.sp_PlakaKes 11, 43, 2, 140, 290, N'Cilalı', 'A', '2026-09-22';
EXEC dbo.sp_PlakaKes 11, 11, 2, 140, 290, N'Cilalı', 'B', '2026-09-22';
EXEC dbo.sp_PlakaKes 11, 5, 2, 140, 290, N'Cilalı', 'C', '2026-09-22';
EXEC dbo.sp_PlakaKes 12, 28, 3, 120, 290, N'Cilalı', 'A', '2026-09-29';
EXEC dbo.sp_PlakaKes 12, 11, 3, 120, 290, N'Cilalı', 'B', '2026-09-29';
EXEC dbo.sp_PlakaKes 12, 5, 3, 120, 290, N'Cilalı', 'C', '2026-09-29';
EXEC dbo.sp_PlakaKes 13, 24, 3, 160, 300, N'Cilalı', 'A', '2026-10-06';
EXEC dbo.sp_PlakaKes 13, 8, 3, 160, 300, N'Cilalı', 'B', '2026-10-06';
EXEC dbo.sp_PlakaKes 13, 4, 3, 160, 300, N'Cilalı', 'C', '2026-10-06';
EXEC dbo.sp_PlakaKes 14, 42, 2, 150, 290, N'Cilalı', 'A', '2026-10-13';
EXEC dbo.sp_PlakaKes 14, 16, 2, 150, 290, N'Cilalı', 'B', '2026-10-13';
EXEC dbo.sp_PlakaKes 14, 7, 2, 150, 290, N'Cilalı', 'C', '2026-10-13';
EXEC dbo.sp_PlakaKes 15, 24, 3, 150, 250, N'Eskitme', 'A', '2026-10-23';
EXEC dbo.sp_PlakaKes 15, 7, 3, 150, 250, N'Eskitme', 'B', '2026-10-23';
EXEC dbo.sp_PlakaKes 15, 4, 3, 150, 250, N'Eskitme', 'C', '2026-10-23';
EXEC dbo.sp_PlakaKes 16, 44, 2, 140, 280, N'Cilalı', 'A', '2026-10-29';
EXEC dbo.sp_PlakaKes 16, 12, 2, 140, 280, N'Cilalı', 'B', '2026-10-29';
EXEC dbo.sp_PlakaKes 16, 6, 2, 140, 280, N'Cilalı', 'C', '2026-10-29';
EXEC dbo.sp_PlakaKes 17, 38, 2, 130, 280, N'Honlu', 'A', '2026-11-13';
EXEC dbo.sp_PlakaKes 17, 12, 2, 130, 280, N'Honlu', 'B', '2026-11-13';
EXEC dbo.sp_PlakaKes 17, 6, 2, 130, 280, N'Honlu', 'C', '2026-11-13';
EXEC dbo.sp_PlakaKes 18, 30, 2, 130, 250, N'Eskitme', 'A', '2026-11-15';
EXEC dbo.sp_PlakaKes 18, 13, 2, 130, 250, N'Eskitme', 'B', '2026-11-15';
EXEC dbo.sp_PlakaKes 18, 6, 2, 130, 250, N'Eskitme', 'C', '2026-11-15';
EXEC dbo.sp_PlakaKes 19, 30, 3, 140, 280, N'Eskitme', 'A', '2026-11-27';
EXEC dbo.sp_PlakaKes 19, 11, 3, 140, 280, N'Eskitme', 'B', '2026-11-27';
EXEC dbo.sp_PlakaKes 19, 5, 3, 140, 280, N'Eskitme', 'C', '2026-11-27';
EXEC dbo.sp_PlakaKes 20, 43, 2, 150, 280, N'Honlu', 'A', '2026-12-03';
EXEC dbo.sp_PlakaKes 20, 14, 2, 150, 280, N'Honlu', 'B', '2026-12-03';
EXEC dbo.sp_PlakaKes 20, 7, 2, 150, 280, N'Honlu', 'C', '2026-12-03';
GO

-- ---------- KASALAMA (CURSOR + TRY/CATCH ile sp_PlakaKasala) ----------
-- 20 Kasım'dan önce kesilen plakalar tür tür kasalanır. Kapasite aşımı
-- hatası (50025) yakalanırsa kasa elle kapatılıp yenisi açılır.
DECLARE @PlakaID INT, @TurID INT, @KesimTarihi DATE, @KasaID INT = NULL, @OncekiTur INT = -1;
DECLARE @Yeni TABLE (KasaID INT, KasaKod NVARCHAR(20));

DECLARE crs CURSOR LOCAL FAST_FORWARD FOR
    SELECT p.PlakaID, b.TurID, p.KesimTarihi
    FROM dbo.Plakalar p JOIN dbo.Bloklar b ON b.BlokID = p.BlokID
    WHERE p.KesimTarihi < '2026-11-20' AND p.Durum = N'Stokta'
    ORDER BY b.TurID, p.KesimTarihi, p.PlakaID;

OPEN crs;
FETCH NEXT FROM crs INTO @PlakaID, @TurID, @KesimTarihi;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF @TurID <> @OncekiTur
       OR @KasaID IS NULL
       OR (SELECT Durum FROM dbo.Kasalar WHERE KasaID = @KasaID) <> N'Açık'
    BEGIN
        IF @KasaID IS NOT NULL AND (SELECT Durum FROM dbo.Kasalar WHERE KasaID = @KasaID) = N'Açık'
            EXEC dbo.sp_KasaKapat @KasaID;          -- tür değişti: yarım kasayı kapat
        DELETE FROM @Yeni;
        INSERT INTO @Yeni EXEC dbo.sp_KasaAc 30, @KesimTarihi;
        SELECT @KasaID = KasaID FROM @Yeni;
        SET @OncekiTur = @TurID;
    END

    BEGIN TRY
        EXEC dbo.sp_PlakaKasala @PlakaID, @KasaID;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 50025 THROW;           -- yalnızca kapasite hatasını yönet
        EXEC dbo.sp_KasaKapat @KasaID;
        DELETE FROM @Yeni;
        INSERT INTO @Yeni EXEC dbo.sp_KasaAc 30, @KesimTarihi;
        SELECT @KasaID = KasaID FROM @Yeni;
        EXEC dbo.sp_PlakaKasala @PlakaID, @KasaID;
    END CATCH

    FETCH NEXT FROM crs INTO @PlakaID, @TurID, @KesimTarihi;
END
CLOSE crs;
DEALLOCATE crs;

-- Kasa tarihini içindeki son plakanın kesim tarihinden 2 gün sonraya çek (gerçekçilik)
UPDATE k SET OlusturmaTarihi = DATEADD(DAY, 2, x.SonKesim)
FROM dbo.Kasalar k
JOIN (SELECT kd.KasaID, MAX(p.KesimTarihi) AS SonKesim
      FROM dbo.KasaDetay kd JOIN dbo.Plakalar p ON p.PlakaID = kd.PlakaID
      GROUP BY kd.KasaID) x ON x.KasaID = k.KasaID;
GO

-- ---------- MÜŞTERİLER VE SİPARİŞLER ----------
INSERT INTO dbo.Musteriler (FirmaAdi, Ulke, Sehir, Telefon, Eposta) VALUES
 (N'Harput Yapı Market',        N'Türkiye', N'Elazığ',   '0424 000 10 01', 'satin@harputyapi.example'),
 (N'Ankara Konut İnşaat A.Ş.',  N'Türkiye', N'Ankara',   '0312 000 20 02', 'tedarik@ankarakonut.example'),
 (N'Ege Mimarlık Ltd.',         N'Türkiye', N'İzmir',    '0232 000 30 03', 'proje@egemimarlik.example'),
 (N'Boğaziçi Otel Grubu',       N'Türkiye', N'İstanbul', '0212 000 40 04', 'satinalma@bogaziciotel.example'),
 (N'Gulf Stone Trading LLC',    N'BAE',     N'Dubai',    '+971 4 000 0005', 'orders@gulfstone.example'),
 (N'Doha Interiors W.L.L.',     N'Katar',   N'Doha',     '+974 4 000 0006', 'buy@dohainteriors.example'),
 (N'Baltic Build Sp. z o.o.',   N'Polonya', N'Gdańsk',   '+48 58 000 0007', 'zakupy@balticbuild.example'),
 (N'Rhein Naturstein GmbH',     N'Almanya', N'Köln',     '+49 221 000 008', 'einkauf@rheinstein.example'),
 (N'Kafkas Dekorasyon',         N'Türkiye', N'Erzurum',  '0442 000 90 09', NULL);
GO



EXEC dbo.sp_SiparisOlustur 5, 1, 420, 1520, '2026-10-02';
EXEC dbo.sp_SiparisOlustur 4, 1, 180, NULL, '2026-10-14';
EXEC dbo.sp_SiparisOlustur 1, 4, 140, NULL, '2026-10-20';
EXEC dbo.sp_SiparisOlustur 8, 2, 300, 1190, '2026-10-25';
EXEC dbo.sp_SiparisOlustur 2, 3, 260, NULL, '2026-11-03';
EXEC dbo.sp_SiparisOlustur 6, 1, 240, 1500, '2026-11-09';
EXEC dbo.sp_SiparisOlustur 3, 5, 150, NULL, '2026-11-12';
EXEC dbo.sp_SiparisOlustur 7, 4, 220, 700, '2026-11-18';
EXEC dbo.sp_SiparisOlustur 5, 2, 200, 1180, '2026-11-24';
EXEC dbo.sp_SiparisOlustur 9, 5, 90, NULL, '2026-12-01';
EXEC dbo.sp_SiparisOlustur 2, 1, 160, NULL, '2026-12-04';
EXEC dbo.sp_SiparisOlustur 4, 3, 120, NULL, '2026-12-09';
GO

-- ---------- SEVKİYATLAR (sp_SevkiyatOlustur) ----------
-- Her sevkiyat için siparişin türündeki kapalı kasalar, kümülatif m² (pencere
-- fonksiyonu SUM() OVER) hedefi aşmayacak şekilde seçilir.
DECLARE @Plan TABLE (Sira INT IDENTITY, SiparisID INT, Oran DECIMAL(4,2), Tarih DATE, Arac NVARCHAR(15));
INSERT INTO @Plan (SiparisID, Oran, Tarih, Arac) VALUES
 (1, 0.55, '2026-11-20', N'23 ABC 101'),
 (1, 0.50, '2026-12-03', N'23 ABC 101'),
 (2, 1.05, '2026-11-25', N'34 KLM 552'),
 (3, 1.05, '2026-11-27', N'23 DEF 220'),
 (4, 0.60, '2026-12-01', N'06 TRK 900'),
 (5, 1.05, '2026-12-05', N'06 TRK 901'),
 (6, 0.45, '2026-12-08', N'23 ABC 101'),
 (7, 1.05, '2026-12-10', N'35 EGE 300');

DECLARE @i INT = 1, @Son INT = (SELECT MAX(Sira) FROM @Plan),
        @Sip INT, @Oran DECIMAL(4,2), @Tarih DATE, @Arac NVARCHAR(15), @Tur INT, @Hedef DECIMAL(10,2), @Liste NVARCHAR(MAX);
WHILE @i <= @Son
BEGIN
    SELECT @Sip = SiparisID, @Oran = Oran, @Tarih = Tarih, @Arac = Arac FROM @Plan WHERE Sira = @i;
    SELECT @Tur = TurID, @Hedef = Talep_m2 * @Oran FROM dbo.Siparisler WHERE SiparisID = @Sip;

    SELECT @Liste = STRING_AGG(CAST(KasaID AS NVARCHAR(10)), ',')
    FROM (SELECT KasaID,
                 SUM(ToplamAlan_m2) OVER (ORDER BY KasaID ROWS UNBOUNDED PRECEDING) AS Kumulatif
          FROM dbo.Kasalar
          WHERE Durum = N'Kapalı' AND TurID = @Tur AND OlusturmaTarihi <= @Tarih) x
    WHERE Kumulatif <= @Hedef;

    IF @Liste IS NOT NULL
        EXEC dbo.sp_SevkiyatOlustur @Sip, @Arac, @Liste, @Tarih;
    SET @i += 1;
END
GO

-- Bir sipariş müşteri tarafından iptal edildi
EXEC dbo.sp_SiparisIptal 12;
GO

-- Henüz kesilmemiş bir blok yanlış girilmiş: silinir (INSTEAD OF trigger izin verir)
EXEC dbo.sp_BlokKabul N'BLK-26-HATALI', 2, 2, 150, 280, 140, 50000, NULL, '2026-12-11';
DELETE FROM dbo.Bloklar WHERE BlokKod = N'BLK-26-HATALI';
GO
