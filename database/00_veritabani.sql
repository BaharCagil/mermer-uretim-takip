/* =====================================================================
   MERMER ÜRETİM VE STOK TAKİP ERP  —  VTYS Dönem Projesi
   Dosya 00 : Veritabanının (yeniden) oluşturulması
   Hazırlayanlar : Bahar Çağıl (250291001), Asya Berker (250291017)
   ---------------------------------------------------------------------
   DİKKAT: Bu betik MermerUretimVT veritabanı varsa SİLER ve sıfırdan
   kurar. Örnek veri 05 numaralı dosyadan tekrar yüklenir.
   ===================================================================== */
USE master;
GO

IF DB_ID(N'MermerUretimVT') IS NOT NULL
BEGIN
    -- Açık bağlantıları kopararak veritabanını tek kullanıcıya al ve sil
    ALTER DATABASE MermerUretimVT SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE MermerUretimVT;
END
GO

-- Türkçe karşılaştırma kuralı: ı/İ, ş, ğ doğru sıralanır ve büyük/küçük
-- harfe duyarsız aranır (CI = Case Insensitive, AS = Accent Sensitive)
CREATE DATABASE MermerUretimVT COLLATE Turkish_CI_AS;
GO
