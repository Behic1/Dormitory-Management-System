/* =====================================================================
   DOSYA      : 01_Veritabani.sql
   PROJE      : Yurt Yönetim Sistemi
   DBMS       : Microsoft SQL Server (T-SQL)
   AMAÇ       : YurtYonetimDB veritabanını oluşturur.
   ÇALIŞTIRMA : SSMS'te "master" üzerinde, 01, 02, 03, 05, 06 ve 09 sırasıyla çalıştırılır.
                Bu dosya İLK çalıştırılacak dosyadır.

   NEDEN Latin1_General_100_CI_AS?
   - Turkish_CI_AS gibi Türkçe collation'larda 'I' ile 'i' farklı harf
     sayılır (I ~ ı, İ ~ i). Bu yüzden tablo/kolon adlarını farklı
     büyük-küçük harfle yazmak (ör. "Izinler" yerine "izinler")
     "Invalid object name" hatası verebilir.
   - Latin1_General_100_CI_AS'de bu sorun yoktur; Türkçe karakterler
     (ç, ğ, ö, ş, ü, İ, ı) NVARCHAR sütunlarında sorunsuz saklanır.
   - CI = büyük/küçük harf duyarsız, AS = aksan duyarlı.
   ===================================================================== */

-- Henüz proje veritabanı olmayabileceği için önce master'a bağlanıyorum.
-- GO, SSMS'in önceki komut grubunu sunucuya göndermesini sağlar.
USE master;
GO

-- Veritabanı zaten varsa tekrar oluşturmaz (veri kaybını önlemek için silme yapılmaz).
-- DB_ID, erişebildiğim veritabanının numarasını verir. Sonuç NULL ise oluşturmayı deniyorum.
IF DB_ID(N'YurtYonetimDB') IS NULL
BEGIN
    CREATE DATABASE YurtYonetimDB
        COLLATE Latin1_General_100_CI_AS;
    PRINT N'YurtYonetimDB oluşturuldu.';
END
ELSE
BEGIN
    PRINT N'YurtYonetimDB zaten var; oluşturma atlandı.';
END
GO

-- Tarih biçimi sorunlarını (gg.aa.yyyy / yyyy-aa-gg) önlemek için
-- örnek veri ve testlerde her zaman 'YYYYMMDD' veya 'YYYY-MM-DD' kullanılır.
-- SIMPLE örnek veritabanının kurtarma modelini belirler. ROLLBACK işlemi bu modelde de kullanılabilir.
ALTER DATABASE YurtYonetimDB SET RECOVERY SIMPLE;
GO
