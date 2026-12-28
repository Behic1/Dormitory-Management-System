/* =====================================================================
   DOSYA   : Kurulum_Kontrol.sql
   AMAÇ    : Kurulumun TAM yapılıp yapılmadığını tek bakışta gösterir.
   NASIL   : SSMS'te açıp F5. Her satırda "Beklenen" ile "Bulunan" aynı olmalı.
             Farklı olan satır, kurulumun nerede kaldığını söyler.
   ===================================================================== */
USE YurtYonetimDB;
GO
-- Bu sorgu sayıları karşılaştırır. Uygulama kurallarının çalışıp çalışmadığını 08_Testler.sql ile deniyorum.
SELECT Kontrol, Beklenen, Bulunan,
       CASE WHEN Beklenen = Bulunan THEN N'TAMAM' ELSE N'EKSİK  <-- bu adımı yeniden çalıştırın' END AS Durum,
       Dosya
FROM (VALUES
    (N'Tablo sayısı',          18, (SELECT COUNT(*) FROM sys.tables),                                  N'02_Tablolar.sql'),
    (N'Öğrenci kaydı',         20, (SELECT COUNT(*) FROM dbo.Ogrenciler),                              N'03_OrnekVeriler.sql'),
    (N'Borç kaydı',            56, (SELECT COUNT(*) FROM dbo.Borclar),                                 N'03_OrnekVeriler.sql'),
    (N'Stored procedure',      20, (SELECT COUNT(*) FROM sys.procedures),                              N'05_StoredProcedures.sql'),
    (N'Trigger',               12, (SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped = 0),        N'06_Triggers.sql'),
    (N'Görünüm (view)',         7, (SELECT COUNT(*) FROM sys.views WHERE is_ms_shipped = 0),           N'09_Goruntuler.sql')
) AS k(Kontrol, Beklenen, Bulunan, Dosya);
GO
