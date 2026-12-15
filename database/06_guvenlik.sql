/* =====================================================================
   Dosya 06 : Güvenlik (DCL) — rol tabanlı yetkilendirme
   ---------------------------------------------------------------------
   Uygulamadaki iki rolün veritabanı karşılıkları:
     rol_Yonetici : tüm görünümleri okur, tüm yordamları çalıştırır
     rol_Operator : yalnızca üretim yordamlarını çalıştırır; tablolara
                    doğrudan yazamaz, hiçbir şeyi silemez
   İlke: kullanıcı tabloya değil, iş kuralını uygulayan YORDAMA yetkilidir.
   ===================================================================== */
USE master;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'mermer_operator')
    CREATE LOGIN mermer_operator WITH PASSWORD = N'Operator_2026!', CHECK_POLICY = ON;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'mermer_yonetici')
    CREATE LOGIN mermer_yonetici WITH PASSWORD = N'Yonetici_2026!', CHECK_POLICY = ON;
GO

USE MermerUretimVT;
GO
IF DATABASE_PRINCIPAL_ID(N'rol_Operator') IS NULL CREATE ROLE rol_Operator;
IF DATABASE_PRINCIPAL_ID(N'rol_Yonetici') IS NULL CREATE ROLE rol_Yonetici;
GO

-- Operatör: okuma (tanım tabloları + stok görünümleri) ve üretim yordamları
GRANT SELECT ON dbo.MermerTurleri          TO rol_Operator;
GRANT SELECT ON dbo.Ocaklar                TO rol_Operator;
GRANT SELECT ON dbo.vw_StokDurumu          TO rol_Operator;
GRANT SELECT ON dbo.vw_KasaListesi         TO rol_Operator;
GRANT SELECT ON dbo.vw_UretimVerimlilikRaporu TO rol_Operator;
GRANT EXECUTE ON dbo.sp_BlokKabul          TO rol_Operator;
GRANT EXECUTE ON dbo.sp_PlakaKes           TO rol_Operator;
GRANT EXECUTE ON dbo.sp_KasaAc             TO rol_Operator;
GRANT EXECUTE ON dbo.sp_PlakaKasala        TO rol_Operator;
GRANT EXECUTE ON dbo.sp_KasaKapat          TO rol_Operator;
GRANT EXECUTE ON dbo.sp_KullaniciGiris     TO rol_Operator;
DENY  DELETE ON SCHEMA::dbo                TO rol_Operator;
DENY  INSERT, UPDATE ON SCHEMA::dbo        TO rol_Operator;   -- değişiklik sadece yordamlarla
DENY  SELECT ON dbo.Kullanicilar           TO rol_Operator;   -- şifre özetleri gizli
GO

-- Yönetici: şemadaki her şeyi okur ve çalıştırır, yine de doğrudan silemez
GRANT SELECT, EXECUTE ON SCHEMA::dbo TO rol_Yonetici;
DENY  DELETE ON SCHEMA::dbo          TO rol_Yonetici;
GO

IF DATABASE_PRINCIPAL_ID(N'mermer_operator') IS NULL
    CREATE USER mermer_operator FOR LOGIN mermer_operator;
IF DATABASE_PRINCIPAL_ID(N'mermer_yonetici') IS NULL
    CREATE USER mermer_yonetici FOR LOGIN mermer_yonetici;
ALTER ROLE rol_Operator ADD MEMBER mermer_operator;
ALTER ROLE rol_Yonetici ADD MEMBER mermer_yonetici;
GO

/* Deneme (sa ile bağlıyken):
   EXECUTE AS USER = 'mermer_operator';
       SELECT TOP 1 * FROM dbo.Kullanicilar;      -- HATA: SELECT izni reddedildi
       DELETE FROM dbo.Plakalar WHERE 1 = 0;      -- HATA: DELETE izni reddedildi
       SELECT TOP 5 * FROM dbo.vw_StokDurumu;     -- çalışır
   REVERT;
*/
