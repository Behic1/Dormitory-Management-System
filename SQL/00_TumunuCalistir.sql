/* SQL klasöründen SQLCMD ile çalıştırılır. 02 mevcut proje tablolarını siler.
   Kurulum sırası 01, 02, 03, 05, 06 ve 09. 04, 07 ve 08 ayrı çalıştırılır. */
-- Bu dosya SQLCMD modunda çalışır. :r satırları verilen dosyaları sırayla okur.
-- 02 mevcut tabloları siler. Sadece sorgu göstereceksem 04 dosyasını açarım.
:on error exit
:r 01_Veritabani.sql
:r 02_Tablolar.sql
:r 03_OrnekVeriler.sql
:r 05_StoredProcedures.sql
:r 06_Triggers.sql
:r 09_Goruntuler.sql
PRINT N'KURULUM TAMAM: veritabanı, tablolar, örnek veri, prosedürler, trigger''lar ve görünümler hazır.';
