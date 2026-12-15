/* =====================================================================
   Dosya 04 : Tetikleyiciler (TRIGGER)
   - AFTER UPDATE      : kasa %90 dolunca otomatik kapanır
   - AFTER INSERT/UPDATE: plaka hareketleri günlüğe yazılır (inserted/deleted)
   - INSTEAD OF DELETE : plakası kesilmiş blok silinemez
   - AFTER UPDATE      : sipariş durum değişiklikleri günlüğe yazılır
   - DDL (DATABASE)    : tablo silme/değiştirme engellenir
   ===================================================================== */
USE MermerUretimVT;
GO

-- 1) Kasa doluluğu kapasitenin %90'ına ulaşınca kasa "Kapalı" olur
CREATE OR ALTER TRIGGER dbo.trg_KasaKapasiteKontrol
ON dbo.Kasalar
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(ToplamAlan_m2) RETURN;

    DECLARE @Kapanan TABLE (KasaID INT PRIMARY KEY, Doluluk DECIMAL(5,1));

    INSERT INTO @Kapanan (KasaID, Doluluk)
    SELECT i.KasaID, CAST(100.0 * i.ToplamAlan_m2 / i.Kapasite_m2 AS DECIMAL(5,1))
    FROM inserted i
    WHERE i.Durum = N'Açık'
      AND i.ToplamAlan_m2 >= i.Kapasite_m2 * 0.90;

    IF NOT EXISTS (SELECT 1 FROM @Kapanan) RETURN;

    UPDATE k SET Durum = N'Kapalı'
    FROM dbo.Kasalar k JOIN @Kapanan x ON x.KasaID = k.KasaID;

    INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama)
    SELECT N'Kasalar', N'Otomatik Kapatma', KasaID, CONCAT(N'Doluluk %', Doluluk, N' → kasa kapatıldı')
    FROM @Kapanan;
END;
GO

-- 2) Plaka eklenince ve durumu değişince günlük kaydı
CREATE OR ALTER TRIGGER dbo.trg_Plakalar_HareketLog
ON dbo.Plakalar
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- deleted tablosu boşsa işlem INSERT'tir
    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama)
        SELECT N'Plakalar', N'Kesim', i.PlakaID,
               CONCAT(i.PlakaKod, N' kesildi (', i.Alan_m2, N' m², ', i.YuzeyIslemi, N')')
        FROM inserted i;
        RETURN;
    END

    -- UPDATE: yalnızca durum değişen satırlar
    INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama)
    SELECT N'Plakalar', N'Durum Değişimi', i.PlakaID,
           CONCAT(i.PlakaKod, N': ', d.Durum, N' → ', i.Durum)
    FROM inserted i
    JOIN deleted d ON d.PlakaID = i.PlakaID
    WHERE i.Durum <> d.Durum;
END;
GO

-- 3) Silme koruması: plakası olan blok silinemez, olmayan silinir ve loglanır
CREATE OR ALTER TRIGGER dbo.trg_Bloklar_SilmeKorumasi
ON dbo.Bloklar
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM deleted d JOIN dbo.Plakalar p ON p.BlokID = d.BlokID)
        THROW 50040, N'Bu bloktan plaka kesilmiş; üretim geçmişi korunmak için silinemez.', 1;

    DELETE b FROM dbo.Bloklar b JOIN deleted d ON d.BlokID = b.BlokID;

    INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama)
    SELECT N'Bloklar', N'Silme', d.BlokID, CONCAT(d.BlokKod, N' silindi') FROM deleted d;
END;
GO

-- 4) Sipariş durum değişikliği günlüğü
CREATE OR ALTER TRIGGER dbo.trg_Siparisler_DurumLog
ON dbo.Siparisler
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(Durum) RETURN;
    INSERT INTO dbo.IslemLog (Tablo, IslemTipi, KayitID, Aciklama)
    SELECT N'Siparisler', N'Durum Değişimi', i.SiparisID, CONCAT(d.Durum, N' → ', i.Durum)
    FROM inserted i JOIN deleted d ON d.SiparisID = i.SiparisID
    WHERE i.Durum <> d.Durum;
END;
GO

-- 5) DDL tetikleyicisi: canlı veritabanında tablo silinmesini/değiştirilmesini engeller
--    (geliştirme için kapatmak:  DISABLE TRIGGER trg_DDL_TabloKoruma ON DATABASE;)
CREATE OR ALTER TRIGGER trg_DDL_TabloKoruma
ON DATABASE
FOR DROP_TABLE, ALTER_TABLE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Olay XML = EVENTDATA();
    DECLARE @Mesaj NVARCHAR(400) = CONCAT(N'Tablo yapısı değiştirilemez: ',
        @Olay.value('(/EVENT_INSTANCE/ObjectName)[1]', 'NVARCHAR(128)'),
        N'. Önce trg_DDL_TabloKoruma devre dışı bırakılmalıdır.');
    ROLLBACK;
    THROW 50050, @Mesaj, 1;
END;
GO
