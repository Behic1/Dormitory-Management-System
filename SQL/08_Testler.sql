/* =====================================================================
   DOSYA      : 08_Testler.sql
   PROJE      : Yurt Yönetim Sistemi
   AMAÇ       : Stored Procedure, Trigger, Transaction ve kısıtlamaları BAŞARILI ve
                HATALI senaryolarla otomatik sınamak. Her testin sonucu PASS/FAIL
                olarak tek bir tabloda toplanır.
   ÇALIŞTIRMA : 01-06 ve 09 çalıştırıldıktan sonra, DOSYAYI TEK SEFERDE (F5) çalıştırın.
                Sonuç sekmesinde önce tüm testlerin listesi, sonra özet görünür.
   BAŞLANGIÇ  : 03 örnek verisi üzerinde, 07 ve arayüz denemelerinden önce çalıştırılır.
   Her testten sonra kayıt değişiklikleri geri alınır. Sıra ve kimlik
   numaralarında atlamalar olabilir.

   İKİ KALIP
     HATALI (NEG): işlem çalıştırılır, BELİRLİ HATA NUMARASI beklenir.
        Hata gelmezse veya başka hata gelirse FAIL.
     BAŞARILI (POS): işlem çalıştırılır, sonuç okunup beklenen metinle karşılaştırılır.

   ===================================================================== */

USE YurtYonetimDB;
GO
-- Bağlantı ayarlarını filtreli indekslerle uyumlu tutuyorum.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ARITHABORT ON;
GO

SET NOCOUNT ON;

-- Bu tablo değişkeni yalnızca bu çalıştırmada kullanılır. Her test için sonucu ayrı satırda saklıyorum.
DECLARE @Sonuc TABLE
(
    TestNo      VARCHAR(8)     NOT NULL,
    Grup        NVARCHAR(40)   NOT NULL,
    Senaryo     NVARCHAR(200)  NOT NULL,
    Beklenen    NVARCHAR(200)  NOT NULL,
    Gerceklesen NVARCHAR(400)  NULL,
    Sonuc       VARCHAR(4)     NOT NULL
);

-- Test boyunca kullanılan yardımcı değişkenler
DECLARE @a INT, @b INT, @c INT, @e DECIMAL(10,2), @s1 NVARCHAR(30);
DECLARE @gercek NVARCHAR(400), @hn INT, @hm NVARCHAR(400);

-- T01 [Öğrenci] Geçerli öğrenci ekleme (usp_OgrenciEkle)
-- Önce eklenen satırdan gerçek sonucu okuyorum. Sonra örnek kayıtları korumak için geri alıyorum.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciEkle @OgrenciNo = '20269001', @TCKimlikNo = '30000000011', @Ad = N'Deniz', @Soyad = N'Test', @Cinsiyet = 'K', @DogumTarihi = '20060505', @Telefon = '05051112233', @Eposta = 'deniz.test@ogr.example.edu.tr', @BolumID = 1, @Sinif = 1, @VeliAdSoyad = N'Veli Test', @VeliTelefon = '05337778899', @YeniOgrenciID = @a OUTPUT;
    SET @gercek = (SELECT CONCAT(COUNT(*), N' kayıt; AktifMi=', MAX(CAST(AktifMi AS INT))) FROM dbo.Ogrenciler WHERE OgrenciID = @a);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T01', N'Öğrenci', N'Geçerli öğrenci ekleme (usp_OgrenciEkle)', N'1 kayıt; AktifMi=1', @gercek,
                               CASE WHEN @gercek = N'1 kayıt; AktifMi=1' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T01', N'Öğrenci', N'Geçerli öğrenci ekleme (usp_OgrenciEkle)', N'1 kayıt; AktifMi=1', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T02 [Öğrenci] Aynı T.C. kimlik numarasıyla ikinci öğrenci (prosedür)
-- Kayıt kabul edilirse test başarısızdır. Sadece tekrarlanan kimliğe ait 51002 kodu bu testi geçirir.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciEkle @OgrenciNo = '20269001', @TCKimlikNo = '10000007919', @Ad = N'Deniz', @Soyad = N'Test', @Cinsiyet = 'K', @DogumTarihi = '20060505', @Telefon = '05051112233', @Eposta = 'deniz.test@ogr.example.edu.tr', @BolumID = 1, @Sinif = 1, @VeliAdSoyad = N'Veli Test', @VeliTelefon = '05337778899';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T02', N'Öğrenci', N'Aynı T.C. kimlik numarasıyla ikinci öğrenci (prosedür)', N'Hata 51002', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T02', N'Öğrenci', N'Aynı T.C. kimlik numarasıyla ikinci öğrenci (prosedür)', N'Hata 51002', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51002 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T03 [Öğrenci] Geçersiz T.C. kimlik numarası (11 haneli değil)
-- 51001 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciEkle @OgrenciNo = '20269001', @TCKimlikNo = '12345', @Ad = N'Deniz', @Soyad = N'Test', @Cinsiyet = 'K', @DogumTarihi = '20060505', @Telefon = '05051112233', @Eposta = 'deniz.test@ogr.example.edu.tr', @BolumID = 1, @Sinif = 1, @VeliAdSoyad = N'Veli Test', @VeliTelefon = '05337778899';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T03', N'Öğrenci', N'Geçersiz T.C. kimlik numarası (11 haneli değil)', N'Hata 51001', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T03', N'Öğrenci', N'Geçersiz T.C. kimlik numarası (11 haneli değil)', N'Hata 51001', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51001 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T04 [Öğrenci] Geçersiz cinsiyet değeriyle doğrudan INSERT (CHECK kısıtı)
-- 547 bir kısıt ihlalidir. Hangi CHECK veya yabancı anahtarın ihlal edildiği hata mesajında yazar.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Ogrenciler (OgrenciNo, TCKimlikNo, Ad, Soyad, Cinsiyet, DogumTarihi, Telefon, Eposta, BolumID, Sinif, VeliAdSoyad, VeliTelefon) VALUES ('20269002', '30000000029', N'Test', N'Kisi', 'X', '20060101', '05051112244', 'test.kisi@ogr.example.edu.tr', 1, 1, N'Veli', '05337778800');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T04', N'Öğrenci', N'Geçersiz cinsiyet değeriyle doğrudan INSERT (CHECK kısıtı)', N'Hata 547', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T04', N'Öğrenci', N'Geçersiz cinsiyet değeriyle doğrudan INSERT (CHECK kısıtı)', N'Hata 547', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 547 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T05 [Öğrenci] Aynı T.C. ile doğrudan INSERT (UNIQUE kısıtı)
-- 2627 aynı kimlik numarasını yeniden eklemeye çalışınca UNIQUE kısıtından gelir.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Ogrenciler (OgrenciNo, TCKimlikNo, Ad, Soyad, Cinsiyet, DogumTarihi, Telefon, Eposta, BolumID, Sinif, VeliAdSoyad, VeliTelefon) VALUES ('20269002', '10000007919', N'Test', N'Kisi', 'K', '20060101', '05051112244', 'test.kisi@ogr.example.edu.tr', 1, 1, N'Veli', '05337778800');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T05', N'Öğrenci', N'Aynı T.C. ile doğrudan INSERT (UNIQUE kısıtı)', N'Hata 2627', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T05', N'Öğrenci', N'Aynı T.C. ile doğrudan INSERT (UNIQUE kısıtı)', N'Hata 2627', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 2627 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T06 [Öğrenci] Var olmayan bölümle öğrenci ekleme
-- 51005 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciEkle @OgrenciNo = '20269001', @TCKimlikNo = '30000000011', @Ad = N'Deniz', @Soyad = N'Test', @Cinsiyet = 'K', @DogumTarihi = '20060505', @Telefon = '05051112233', @Eposta = 'deniz.test@ogr.example.edu.tr', @BolumID = 999, @Sinif = 1, @VeliAdSoyad = N'Veli Test', @VeliTelefon = '05337778899';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T06', N'Öğrenci', N'Var olmayan bölümle öğrenci ekleme', N'Hata 51005', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T06', N'Öğrenci', N'Var olmayan bölümle öğrenci ekleme', N'Hata 51005', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51005 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T07 [Öğrenci] Öğrenci güncelleme ve işlem geçmişi kaydı (usp_OgrenciGuncelle + trigger)
-- Telefon ve işlem geçmişi birlikte kontrol edilir. Son kısımdaki 1, bir günlük kaydı demektir.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciGuncelle @OgrenciID = 20, @Ad = N'Tuna', @Soyad = N'Erdem', @Telefon = '05059990000', @Eposta = 'tuna.erdem@ogr.example.edu.tr', @BolumID = 1, @Sinif = 1, @VeliAdSoyad = N'Salih Erdem', @VeliTelefon = '05337770000';
    SET @gercek = (SELECT CONCAT(o.Telefon, N'|', (SELECT COUNT(*) FROM dbo.IslemGecmisi WHERE TabloAdi = N'Ogrenciler' AND KayitID = 20 AND IslemTuru = 'UPDATE')) FROM dbo.Ogrenciler AS o WHERE o.OgrenciID = 20);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T07', N'Öğrenci', N'Öğrenci güncelleme ve işlem geçmişi kaydı (usp_OgrenciGuncelle + trigger)', N'05059990000|1', @gercek,
                               CASE WHEN @gercek = N'05059990000|1' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T07', N'Öğrenci', N'Öğrenci güncelleme ve işlem geçmişi kaydı (usp_OgrenciGuncelle + trigger)', N'05059990000|1', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T08 [Öğrenci] Yurtta olmayan öğrenciyi pasifleştirme (usp_OgrenciPasifle)
-- Geri almadan önce okuduğum değer 0 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciPasifle @OgrenciID = 20;
    SET @gercek = (SELECT CAST(AktifMi AS NVARCHAR(5)) FROM dbo.Ogrenciler WHERE OgrenciID = 20);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T08', N'Öğrenci', N'Yurtta olmayan öğrenciyi pasifleştirme (usp_OgrenciPasifle)', N'0', @gercek,
                               CASE WHEN @gercek = N'0' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T08', N'Öğrenci', N'Yurtta olmayan öğrenciyi pasifleştirme (usp_OgrenciPasifle)', N'0', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T09 [Öğrenci] Yurtta kalan öğrenciyi pasifleştirme
-- 51008 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciPasifle @OgrenciID = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T09', N'Öğrenci', N'Yurtta kalan öğrenciyi pasifleştirme', N'Hata 51008', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T09', N'Öğrenci', N'Yurtta kalan öğrenciyi pasifleştirme', N'Hata 51008', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51008 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T10 [Öğrenci] DELETE komutu fiziksel silme yerine pasifleştirir (INSTEAD OF DELETE)
-- Bir kayıt kalmalı, aktifliği 0 olmalı ve silme denemesi günlüğe bir kez yazılmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    DELETE FROM dbo.Ogrenciler WHERE OgrenciID = 20;
    SET @gercek = (SELECT CONCAT((SELECT COUNT(*) FROM dbo.Ogrenciler WHERE OgrenciID = 20), N'|', (SELECT CAST(AktifMi AS NVARCHAR(5)) FROM dbo.Ogrenciler WHERE OgrenciID = 20), N'|', (SELECT COUNT(*) FROM dbo.IslemGecmisi WHERE TabloAdi = N'Ogrenciler' AND KayitID = 20 AND IslemTuru = 'DELETE')));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T10', N'Öğrenci', N'DELETE komutu fiziksel silme yerine pasifleştirir (INSTEAD OF DELETE)', N'1|0|1', @gercek,
                               CASE WHEN @gercek = N'1|0|1' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T10', N'Öğrenci', N'DELETE komutu fiziksel silme yerine pasifleştirir (INSTEAD OF DELETE)', N'1|0|1', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T11 [Öğrenci] Yurtta kalan öğrenciyi DELETE ile silme
-- 52030 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    DELETE FROM dbo.Ogrenciler WHERE OgrenciID = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T11', N'Öğrenci', N'Yurtta kalan öğrenciyi DELETE ile silme', N'Hata 52030', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T11', N'Öğrenci', N'Yurtta kalan öğrenciyi DELETE ile silme', N'Hata 52030', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52030 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T12 [Öğrenci] Yurtta kalan öğrenciyi UPDATE ile pasifleştirme
-- 52032 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Ogrenciler SET AktifMi = 0 WHERE OgrenciID = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T12', N'Öğrenci', N'Yurtta kalan öğrenciyi UPDATE ile pasifleştirme', N'Hata 52032', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T12', N'Öğrenci', N'Yurtta kalan öğrenciyi UPDATE ile pasifleştirme', N'Hata 52032', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52032 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T13 [Öğrenci] Yurtta kalan öğrencinin cinsiyetini değiştirme
-- 52031 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Ogrenciler SET Cinsiyet = 'E' WHERE OgrenciID = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T13', N'Öğrenci', N'Yurtta kalan öğrencinin cinsiyetini değiştirme', N'Hata 52031', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T13', N'Öğrenci', N'Yurtta kalan öğrencinin cinsiyetini değiştirme', N'Hata 52031', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52031 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T14 [Yerleştirme] Başarılı yerleştirme: Tuna -> B202 yatak 1 (yatak Dolu, ilk ay borcu açılır)
-- Dolu, 1 ve 3200.00 sırasıyla yatak durumunu, açılan borç sayısını ve tutarını gösterir.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 20, @YatakID = 20, @KonaklamaID = @a OUTPUT, @BorcID = @b OUTPUT;
    SET @gercek = (SELECT CONCAT((SELECT Durum FROM dbo.Yataklar WHERE YatakID = 20), N'|', (SELECT COUNT(*) FROM dbo.Borclar WHERE KonaklamaID = @a), N'|', (SELECT Tutar FROM dbo.Borclar WHERE BorcID = @b)));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T14', N'Yerleştirme', N'Başarılı yerleştirme: Tuna -> B202 yatak 1 (yatak Dolu, ilk ay borcu açılır)', N'Dolu|1|3200.00', @gercek,
                               CASE WHEN @gercek = N'Dolu|1|3200.00' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T14', N'Yerleştirme', N'Başarılı yerleştirme: Tuna -> B202 yatak 1 (yatak Dolu, ilk ay borcu açılır)', N'Dolu|1|3200.00', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T15 [Yerleştirme] Dolu yatağa yerleştirme (B101-1: Mehmet)
-- 51014 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 19, @YatakID = 10;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T15', N'Yerleştirme', N'Dolu yatağa yerleştirme (B101-1: Mehmet)', N'Hata 51014', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T15', N'Yerleştirme', N'Dolu yatağa yerleştirme (B101-1: Mehmet)', N'Hata 51014', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51014 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T16 [Yerleştirme] Kapasitesi dolu odaya yerleştirme (B201)
-- 51018 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 19, @YatakID = 18;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T16', N'Yerleştirme', N'Kapasitesi dolu odaya yerleştirme (B201)', N'Hata 51018', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T16', N'Yerleştirme', N'Kapasitesi dolu odaya yerleştirme (B201)', N'Hata 51018', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51018 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T17 [Yerleştirme] Kız öğrenciyi erkek binasına yerleştirme
-- 51017 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 6, @YatakID = 20;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T17', N'Yerleştirme', N'Kız öğrenciyi erkek binasına yerleştirme', N'Hata 51017', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T17', N'Yerleştirme', N'Kız öğrenciyi erkek binasına yerleştirme', N'Hata 51017', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51017 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T18 [Yerleştirme] Bakımdaki yatağa yerleştirme (C102-4)
-- 51015 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 19, @YatakID = 27;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T18', N'Yerleştirme', N'Bakımdaki yatağa yerleştirme (C102-4)', N'Hata 51015', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T18', N'Yerleştirme', N'Bakımdaki yatağa yerleştirme (C102-4)', N'Hata 51015', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51015 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T19 [Yerleştirme] Pasif (mezun) öğrenciyi yerleştirme
-- 51011 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 5, @YatakID = 7;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T19', N'Yerleştirme', N'Pasif (mezun) öğrenciyi yerleştirme', N'Hata 51011', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T19', N'Yerleştirme', N'Pasif (mezun) öğrenciyi yerleştirme', N'Hata 51011', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51011 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T20 [Yerleştirme] Zaten yurtta kalan öğrenciyi tekrar yerleştirme
-- 51012 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 1, @YatakID = 5;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T20', N'Yerleştirme', N'Zaten yurtta kalan öğrenciyi tekrar yerleştirme', N'Hata 51012', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T20', N'Yerleştirme', N'Zaten yurtta kalan öğrenciyi tekrar yerleştirme', N'Hata 51012', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51012 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T21 [Yerleştirme] Var olmayan öğrenciyi yerleştirme
-- 51010 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 999, @YatakID = 20;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T21', N'Yerleştirme', N'Var olmayan öğrenciyi yerleştirme', N'Hata 51010', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T21', N'Yerleştirme', N'Var olmayan öğrenciyi yerleştirme', N'Hata 51010', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51010 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T22 [Yerleştirme] Var olmayan yatağa yerleştirme
-- 51013 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciYerlestir @OgrenciID = 19, @YatakID = 999;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T22', N'Yerleştirme', N'Var olmayan yatağa yerleştirme', N'Hata 51013', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T22', N'Yerleştirme', N'Var olmayan yatağa yerleştirme', N'Hata 51013', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51013 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T23 [Yerleştirme] Doğrudan INSERT: dolu yatağa ikinci aktif öğrenci (benzersiz indeks)
-- 2601 filtreli benzersiz indeksten gelir. Aynı yatağa ikinci açık kayıt eklenemez.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi) VALUES (19, 10, '20261220');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T23', N'Yerleştirme', N'Doğrudan INSERT: dolu yatağa ikinci aktif öğrenci (benzersiz indeks)', N'Hata 2601', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T23', N'Yerleştirme', N'Doğrudan INSERT: dolu yatağa ikinci aktif öğrenci (benzersiz indeks)', N'Hata 2601', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 2601 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T24 [Yerleştirme] Doğrudan INSERT: cinsiyet-bina uyumsuzluğu (trigger)
-- 52003 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi) VALUES (6, 21, '20261220');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T24', N'Yerleştirme', N'Doğrudan INSERT: cinsiyet-bina uyumsuzluğu (trigger)', N'Hata 52003', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T24', N'Yerleştirme', N'Doğrudan INSERT: cinsiyet-bina uyumsuzluğu (trigger)', N'Hata 52003', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52003 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T25 [Yerleştirme] Doğrudan INSERT: bakımdaki yatak (trigger)
-- 52002 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi) VALUES (19, 27, '20261220');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T25', N'Yerleştirme', N'Doğrudan INSERT: bakımdaki yatak (trigger)', N'Hata 52002', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T25', N'Yerleştirme', N'Doğrudan INSERT: bakımdaki yatak (trigger)', N'Hata 52002', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52002 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T26 [Yerleştirme] Doğrudan INSERT: yatakta tarih çakışması (trigger)
-- 52005 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi, CikisTarihi) VALUES (20, 10, '20261001', '20261010');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T26', N'Yerleştirme', N'Doğrudan INSERT: yatakta tarih çakışması (trigger)', N'Hata 52005', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T26', N'Yerleştirme', N'Doğrudan INSERT: yatakta tarih çakışması (trigger)', N'Hata 52005', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52005 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T27 [Yerleştirme] Doğrudan INSERT: öğrencide tarih çakışması (trigger)
-- 52006 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi, CikisTarihi) VALUES (1, 5, '20261001', '20261005');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T27', N'Yerleştirme', N'Doğrudan INSERT: öğrencide tarih çakışması (trigger)', N'Hata 52006', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T27', N'Yerleştirme', N'Doğrudan INSERT: öğrencide tarih çakışması (trigger)', N'Hata 52006', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52006 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T28 [Yerleştirme] Konaklama kaydının yatağını doğrudan UPDATE ile değiştirme
-- 52010 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Konaklamalar SET YatakID = (SELECT TOP 1 YatakID FROM dbo.Yataklar WHERE Durum = 'Bos' ORDER BY YatakID) WHERE KonaklamaID = 4;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T28', N'Yerleştirme', N'Konaklama kaydının yatağını doğrudan UPDATE ile değiştirme', N'Hata 52010', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T28', N'Yerleştirme', N'Konaklama kaydının yatağını doğrudan UPDATE ile değiştirme', N'Hata 52010', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52010 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T29 [Yerleştirme] Kapanmış konaklamayı yeniden açma
-- 52012 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Konaklamalar SET CikisTarihi = NULL WHERE KonaklamaID = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T29', N'Yerleştirme', N'Kapanmış konaklamayı yeniden açma', N'Hata 52012', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T29', N'Yerleştirme', N'Kapanmış konaklamayı yeniden açma', N'Hata 52012', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52012 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T30 [Yerleştirme] Konaklama kaydını silme (geçmiş korunur)
-- 52100 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi, CikisTarihi) VALUES (20, 21, '20260101', '20260201');
    DELETE FROM dbo.Konaklamalar WHERE OgrenciID = 20;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T30', N'Yerleştirme', N'Konaklama kaydını silme (geçmiş korunur)', N'Hata 52100', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T30', N'Yerleştirme', N'Konaklama kaydını silme (geçmiş korunur)', N'Hata 52100', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52100 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T31 [Oda değişikliği] Başarılı oda değişikliği: Mustafa B101-3 -> B102-3 (3 tablo birlikte)
-- Eski yatak boş, yenisi dolu olmalı. Tek bir açık konaklama ve bir değişiklik kaydı bekliyorum.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdaDegistir @OgrenciID = 10, @YeniYatakID = 16, @Neden = N'Test', @PersonelID = 2, @YeniKonaklamaID = @a OUTPUT;
    SET @gercek = (SELECT CONCAT((SELECT Durum FROM dbo.Yataklar WHERE YatakID = 12), N'|', (SELECT Durum FROM dbo.Yataklar WHERE YatakID = 16), N'|', (SELECT COUNT(*) FROM dbo.Konaklamalar WHERE OgrenciID = 10 AND CikisTarihi IS NULL), N'|', (SELECT COUNT(*) FROM dbo.OdaDegisiklikleri WHERE YeniKonaklamaID = @a)));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T31', N'Oda değişikliği', N'Başarılı oda değişikliği: Mustafa B101-3 -> B102-3 (3 tablo birlikte)', N'Bos|Dolu|1|1', @gercek,
                               CASE WHEN @gercek = N'Bos|Dolu|1|1' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T31', N'Oda değişikliği', N'Başarılı oda değişikliği: Mustafa B101-3 -> B102-3 (3 tablo birlikte)', N'Bos|Dolu|1|1', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T32 [Oda değişikliği] Dolu yatağa oda değişikliği
-- 51023 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdaDegistir @OgrenciID = 10, @YeniYatakID = 10, @Neden = N'Test', @PersonelID = 2;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T32', N'Oda değişikliği', N'Dolu yatağa oda değişikliği', N'Hata 51023', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T32', N'Oda değişikliği', N'Dolu yatağa oda değişikliği', N'Hata 51023', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51023 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T33 [Oda değişikliği] Aktif konaklaması olmayan öğrencinin oda değişikliği
-- 51020 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdaDegistir @OgrenciID = 20, @YeniYatakID = 20, @Neden = N'Test', @PersonelID = 2;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T33', N'Oda değişikliği', N'Aktif konaklaması olmayan öğrencinin oda değişikliği', N'Hata 51020', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T33', N'Oda değişikliği', N'Aktif konaklaması olmayan öğrencinin oda değişikliği', N'Hata 51020', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51020 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T34 [Oda değişikliği] Kız öğrenciyi erkek binasındaki yatağa taşıma
-- 51025 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdaDegistir @OgrenciID = 1, @YeniYatakID = 16, @Neden = N'Test', @PersonelID = 2;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T34', N'Oda değişikliği', N'Kız öğrenciyi erkek binasındaki yatağa taşıma', N'Hata 51025', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T34', N'Oda değişikliği', N'Kız öğrenciyi erkek binasındaki yatağa taşıma', N'Hata 51025', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51025 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T35 [Oda değişikliği] Aynı yatağa 'değişiklik'
-- 51024 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdaDegistir @OgrenciID = 10, @YeniYatakID = 12, @Neden = N'Test', @PersonelID = 2;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T35', N'Oda değişikliği', N'Aynı yatağa ''değişiklik''', N'Hata 51024', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T35', N'Oda değişikliği', N'Aynı yatağa ''değişiklik''', N'Hata 51024', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51024 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T36 [Oda değişikliği] Pasif personelle oda değişikliği
-- 51021 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdaDegistir @OgrenciID = 10, @YeniYatakID = 16, @Neden = N'Test', @PersonelID = 8;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T36', N'Oda değişikliği', N'Pasif personelle oda değişikliği', N'Hata 51021', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T36', N'Oda değişikliği', N'Pasif personelle oda değişikliği', N'Hata 51021', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51021 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T37 [Oda değişikliği] Nedensiz oda değişikliği
-- 51028 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdaDegistir @OgrenciID = 10, @YeniYatakID = 16, @Neden = N'  ', @PersonelID = 2;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T37', N'Oda değişikliği', N'Nedensiz oda değişikliği', N'Hata 51028', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T37', N'Oda değişikliği', N'Nedensiz oda değişikliği', N'Hata 51028', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51028 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T38 [Oda değişikliği] Hatalı oda değişikliği hiçbir izi bırakmaz (atomiklik)
-- Geçersiz personel ön kontrolde reddedilir. İşlem ortasındaki hatayı ayrıca 07 senaryo 2 gösterir.
BEGIN TRY
    BEGIN TRANSACTION;
    BEGIN TRY EXEC dbo.usp_OdaDegistir @OgrenciID = 10, @YeniYatakID = 16, @Neden = N'Test', @PersonelID = 8; END TRY BEGIN CATCH END CATCH;
    SET @gercek = (SELECT CAST(YatakID AS NVARCHAR(10)) FROM dbo.Konaklamalar WHERE OgrenciID = 10 AND CikisTarihi IS NULL);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T38', N'Oda değişikliği', N'Hatalı oda değişikliği hiçbir izi bırakmaz (atomiklik)', N'12', @gercek,
                               CASE WHEN @gercek = N'12' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T38', N'Oda değişikliği', N'Hatalı oda değişikliği hiçbir izi bırakmaz (atomiklik)', N'12', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T39 [Oda değişikliği] Tutarsız oda değişikliği kaydı (farklı öğrenciler, kapanmamış konaklama)
-- 52070 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.OdaDegisiklikleri (EskiKonaklamaID, YeniKonaklamaID, Neden, IslemYapanPersonelID) VALUES (4, 5, N'Test', 2);
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T39', N'Oda değişikliği', N'Tutarsız oda değişikliği kaydı (farklı öğrenciler, kapanmamış konaklama)', N'Hata 52070', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T39', N'Oda değişikliği', N'Tutarsız oda değişikliği kaydı (farklı öğrenciler, kapanmamış konaklama)', N'Hata 52070', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52070 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T40 [Ödeme] Kısmi ödeme sonra kalanı ödeme: Kismi -> Odendi (usp_OdemeAl + trigger)
-- İlk 1.000 TL sonrası borç kısmi. 2.200 TL daha ödenince borç kapanır ve kalan 0 olur.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @a = (SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 16 AND b.Donem = '20260901');
    EXEC dbo.usp_OdemeAl @BorcID = @a, @Tutar = 1000, @OdemeYontemi = 'Nakit', @PersonelID = 6;
    SET @s1 = (SELECT Durum FROM dbo.Borclar WHERE BorcID = @a);
    EXEC dbo.usp_OdemeAl @BorcID = @a, @Tutar = 2200, @OdemeYontemi = 'Havale', @PersonelID = 6, @KalanBorc = @e OUTPUT;
    SET @gercek = (SELECT CONCAT(@s1, N'|', (SELECT Durum FROM dbo.Borclar WHERE BorcID = @a), N'|', @e));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T40', N'Ödeme', N'Kısmi ödeme sonra kalanı ödeme: Kismi -> Odendi (usp_OdemeAl + trigger)', N'Kismi|Odendi|0.00', @gercek,
                               CASE WHEN @gercek = N'Kismi|Odendi|0.00' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T40', N'Ödeme', N'Kısmi ödeme sonra kalanı ödeme: Kismi -> Odendi (usp_OdemeAl + trigger)', N'Kismi|Odendi|0.00', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T41 [Ödeme] Negatif tutarlı ödeme (prosedür)
-- 51031 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @c = (SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 16 AND b.Donem = '20260901');
    EXEC dbo.usp_OdemeAl @BorcID = @c, @Tutar = -500, @OdemeYontemi = 'Nakit', @PersonelID = 6;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T41', N'Ödeme', N'Negatif tutarlı ödeme (prosedür)', N'Hata 51031', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T41', N'Ödeme', N'Negatif tutarlı ödeme (prosedür)', N'Hata 51031', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51031 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T42 [Ödeme] Var olmayan borca ödeme
-- 51030 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdemeAl @BorcID = 99999, @Tutar = 100, @OdemeYontemi = 'Nakit', @PersonelID = 6;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T42', N'Ödeme', N'Var olmayan borca ödeme', N'Hata 51030', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T42', N'Ödeme', N'Var olmayan borca ödeme', N'Hata 51030', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51030 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T43 [Ödeme] Kalan borçtan fazla ödeme (prosedür)
-- 51035 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @c = (SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 16 AND b.Donem = '20260901');
    EXEC dbo.usp_OdemeAl @BorcID = @c, @Tutar = 5000, @OdemeYontemi = 'Nakit', @PersonelID = 6;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T43', N'Ödeme', N'Kalan borçtan fazla ödeme (prosedür)', N'Hata 51035', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T43', N'Ödeme', N'Kalan borçtan fazla ödeme (prosedür)', N'Hata 51035', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51035 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T44 [Ödeme] Tamamen ödenmiş borca ödeme
-- 51034 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @c = (SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 1 AND b.Donem = '20260901');
    EXEC dbo.usp_OdemeAl @BorcID = @c, @Tutar = 100, @OdemeYontemi = 'Nakit', @PersonelID = 6;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T44', N'Ödeme', N'Tamamen ödenmiş borca ödeme', N'Hata 51034', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T44', N'Ödeme', N'Tamamen ödenmiş borca ödeme', N'Hata 51034', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51034 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T45 [Ödeme] Doğrudan INSERT: negatif ödeme (CHECK kısıtı)
-- 547 bir kısıt ihlalidir. Hangi CHECK veya yabancı anahtarın ihlal edildiği hata mesajında yazar.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Odemeler (BorcID, Tutar, OdemeYontemi, MakbuzNo, AlanPersonelID) VALUES ((SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 16 AND b.Donem = '20260901'), -5, 'Nakit', 'T-NEG-1', 6);
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T45', N'Ödeme', N'Doğrudan INSERT: negatif ödeme (CHECK kısıtı)', N'Hata 547', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T45', N'Ödeme', N'Doğrudan INSERT: negatif ödeme (CHECK kısıtı)', N'Hata 547', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 547 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T46 [Ödeme] Doğrudan INSERT: var olmayan borç (FOREIGN KEY)
-- 547 bir kısıt ihlalidir. Hangi CHECK veya yabancı anahtarın ihlal edildiği hata mesajında yazar.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Odemeler (BorcID, Tutar, OdemeYontemi, MakbuzNo, AlanPersonelID) VALUES (99999, 100, 'Nakit', 'T-FK-1', 6);
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T46', N'Ödeme', N'Doğrudan INSERT: var olmayan borç (FOREIGN KEY)', N'Hata 547', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T46', N'Ödeme', N'Doğrudan INSERT: var olmayan borç (FOREIGN KEY)', N'Hata 547', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 547 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T47 [Ödeme] Doğrudan INSERT: fazla ödeme (trigger)
-- 52020 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Odemeler (BorcID, Tutar, OdemeYontemi, MakbuzNo, AlanPersonelID) VALUES ((SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 16 AND b.Donem = '20260901'), 9999, 'Nakit', 'T-OVR-1', 6);
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T47', N'Ödeme', N'Doğrudan INSERT: fazla ödeme (trigger)', N'Hata 52020', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T47', N'Ödeme', N'Doğrudan INSERT: fazla ödeme (trigger)', N'Hata 52020', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52020 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T48 [Ödeme] Ödeme silinince borç durumu geri hesaplanır ve silme kaydedilir (DELETE trigger)
-- Ödeme silinince durum yeniden hesaplanmalı ve bir silme kaydı görülmeli.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @a = (SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 1 AND b.Donem = '20260901');
    DELETE FROM dbo.Odemeler WHERE BorcID = @a;
    SET @gercek = (SELECT CONCAT((SELECT Durum FROM dbo.Borclar WHERE BorcID = @a), N'|', (SELECT COUNT(*) FROM dbo.IslemGecmisi WHERE TabloAdi = N'Odemeler' AND IslemTuru = 'DELETE')));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T48', N'Ödeme', N'Ödeme silinince borç durumu geri hesaplanır ve silme kaydedilir (DELETE trigger)', N'Odenmedi|1', @gercek,
                               CASE WHEN @gercek = N'Odenmedi|1' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T48', N'Ödeme', N'Ödeme silinince borç durumu geri hesaplanır ve silme kaydedilir (DELETE trigger)', N'Odenmedi|1', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T49 [Ödeme] Ödeme tutarı güncellenince borç durumu yeniden hesaplanır (UPDATE trigger)
-- Geri almadan önce okuduğum değer Odendi olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @a = (SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 4 AND b.Donem = '20261101');
    UPDATE dbo.Odemeler SET Tutar = 2400 WHERE BorcID = @a;
    SET @gercek = (SELECT Durum FROM dbo.Borclar WHERE BorcID = @a);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T49', N'Ödeme', N'Ödeme tutarı güncellenince borç durumu yeniden hesaplanır (UPDATE trigger)', N'Odendi', @gercek,
                               CASE WHEN @gercek = N'Odendi' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T49', N'Ödeme', N'Ödeme tutarı güncellenince borç durumu yeniden hesaplanır (UPDATE trigger)', N'Odendi', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T50 [Ödeme] Sebepsiz ödeme silme (usp_OdemeSil)
-- 51037 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OdemeSil @OdemeID = 1, @Sebep = N'';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T50', N'Ödeme', N'Sebepsiz ödeme silme (usp_OdemeSil)', N'Hata 51037', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T50', N'Ödeme', N'Sebepsiz ödeme silme (usp_OdemeSil)', N'Hata 51037', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51037 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T51 [Ödeme] Ödeme silme prosedürü (usp_OdemeSil)
-- Geri almadan önce okuduğum değer Odenmedi olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @a = (SELECT b.BorcID FROM dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID WHERE k.OgrenciID = 1 AND b.Donem = '20260901');
    SET @b = (SELECT OdemeID FROM dbo.Odemeler WHERE BorcID = @a);
    EXEC dbo.usp_OdemeSil @OdemeID = @b, @Sebep = N'Test: yanlış girildi';
    SET @gercek = (SELECT Durum FROM dbo.Borclar WHERE BorcID = @a);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T51', N'Ödeme', N'Ödeme silme prosedürü (usp_OdemeSil)', N'Odenmedi', @gercek,
                               CASE WHEN @gercek = N'Odenmedi' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T51', N'Ödeme', N'Ödeme silme prosedürü (usp_OdemeSil)', N'Odenmedi', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T52 [Ödeme] Aylık borç oluşturma ve tekrarında çift kayıt açmama (usp_AylikBorcOlustur)
-- Aynı ayı iki kez işliyorum. İlk çağrı 13 kayıt açar, ikinci çağrı hiç kayıt açmaz.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_AylikBorcOlustur @Donem = '20270101', @EklenenSayi = @a OUTPUT;
    EXEC dbo.usp_AylikBorcOlustur @Donem = '20270101', @EklenenSayi = @b OUTPUT;
    SET @gercek = (SELECT CONCAT(@a, N'|', @b));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T52', N'Ödeme', N'Aylık borç oluşturma ve tekrarında çift kayıt açmama (usp_AylikBorcOlustur)', N'13|0', @gercek,
                               CASE WHEN @gercek = N'13|0' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T52', N'Ödeme', N'Aylık borç oluşturma ve tekrarında çift kayıt açmama (usp_AylikBorcOlustur)', N'13|0', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T53 [Ödeme] Ayın ilk günü olmayan borç dönemi
-- 51040 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_AylikBorcOlustur @Donem = '20270115';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T53', N'Ödeme', N'Ayın ilk günü olmayan borç dönemi', N'Hata 51040', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T53', N'Ödeme', N'Ayın ilk günü olmayan borç dönemi', N'Hata 51040', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51040 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T54 [İzin] Geçerli izin talebi (usp_IzinOlustur): durum Beklemede
-- Geri almadan önce okuduğum değer Beklemede olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_IzinOlustur @OgrenciID = 8, @IzinTuru = 'HaftaSonu', @BaslangicTarihi = '2027-01-08T14:00:00', @BitisTarihi = '2027-01-10T20:00:00', @Neden = N'Aile ziyareti', @IzinID = @a OUTPUT;
    SET @gercek = (SELECT Durum FROM dbo.Izinler WHERE IzinID = @a);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T54', N'İzin', N'Geçerli izin talebi (usp_IzinOlustur): durum Beklemede', N'Beklemede', @gercek,
                               CASE WHEN @gercek = N'Beklemede' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T54', N'İzin', N'Geçerli izin talebi (usp_IzinOlustur): durum Beklemede', N'Beklemede', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T55 [İzin] Bitişi başlangıçtan önce olan izin
-- 51051 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_IzinOlustur @OgrenciID = 8, @IzinTuru = 'Mazeret', @BaslangicTarihi = '2027-01-10T14:00:00', @BitisTarihi = '2027-01-09T14:00:00', @Neden = N'Test';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T55', N'İzin', N'Bitişi başlangıçtan önce olan izin', N'Hata 51051', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T55', N'İzin', N'Bitişi başlangıçtan önce olan izin', N'Hata 51051', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51051 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T56 [İzin] Yurtta kalmayan öğrenciye izin (prosedür)
-- 51050 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_IzinOlustur @OgrenciID = 20, @IzinTuru = 'Mazeret', @BaslangicTarihi = '2027-01-08T14:00:00', @BitisTarihi = '2027-01-09T14:00:00', @Neden = N'Test';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T56', N'İzin', N'Yurtta kalmayan öğrenciye izin (prosedür)', N'Hata 51050', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T56', N'İzin', N'Yurtta kalmayan öğrenciye izin (prosedür)', N'Hata 51050', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51050 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T57 [İzin] Çakışan izin (Zeynep'in bekleyen izniyle)
-- 51053 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_IzinOlustur @OgrenciID = 3, @IzinTuru = 'Gunluk', @BaslangicTarihi = '2026-12-22T12:00:00', @BitisTarihi = '2026-12-22T20:00:00', @Neden = N'Test';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T57', N'İzin', N'Çakışan izin (Zeynep''in bekleyen izniyle)', N'Hata 51053', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T57', N'İzin', N'Çakışan izin (Zeynep''in bekleyen izniyle)', N'Hata 51053', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51053 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T58 [İzin] Günlük izin iki güne yayılamaz
-- 51054 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_IzinOlustur @OgrenciID = 8, @IzinTuru = 'Gunluk', @BaslangicTarihi = '2027-01-08T14:00:00', @BitisTarihi = '2027-01-09T14:00:00', @Neden = N'Test';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T58', N'İzin', N'Günlük izin iki güne yayılamaz', N'Hata 51054', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T58', N'İzin', N'Günlük izin iki güne yayılamaz', N'Hata 51054', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51054 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T59 [İzin] Bekleyen izni onaylama (usp_IzinKararVer)
-- Onay durumu ve işlemi yapan personelin numarası birlikte doğrulanır.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_IzinKararVer @IzinID = 5, @Karar = 'Onaylandi', @PersonelID = 2;
    SET @gercek = (SELECT CONCAT(Durum, N'|', OnaylayanPersonelID) FROM dbo.Izinler WHERE IzinID = 5);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T59', N'İzin', N'Bekleyen izni onaylama (usp_IzinKararVer)', N'Onaylandi|2', @gercek,
                               CASE WHEN @gercek = N'Onaylandi|2' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T59', N'İzin', N'Bekleyen izni onaylama (usp_IzinKararVer)', N'Onaylandi|2', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T60 [İzin] Reddedilmiş izni tekrar onaylama (prosedür)
-- 51061 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_IzinKararVer @IzinID = 7, @Karar = 'Onaylandi', @PersonelID = 2;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T60', N'İzin', N'Reddedilmiş izni tekrar onaylama (prosedür)', N'Hata 51061', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T60', N'İzin', N'Reddedilmiş izni tekrar onaylama (prosedür)', N'Hata 51061', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51061 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T61 [İzin] Reddedilmiş izni doğrudan UPDATE ile onaylama (trigger)
-- 52042 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Izinler SET Durum = 'Onaylandi' WHERE IzinID = 7;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T61', N'İzin', N'Reddedilmiş izni doğrudan UPDATE ile onaylama (trigger)', N'Hata 52042', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T61', N'İzin', N'Reddedilmiş izni doğrudan UPDATE ile onaylama (trigger)', N'Hata 52042', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52042 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T62 [İzin] Onaylayan personel olmadan onay (CHECK kısıtı)
-- 547 bir kısıt ihlalidir. Hangi CHECK veya yabancı anahtarın ihlal edildiği hata mesajında yazar.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Izinler SET Durum = 'Onaylandi' WHERE IzinID = 5;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T62', N'İzin', N'Onaylayan personel olmadan onay (CHECK kısıtı)', N'Hata 547', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T62', N'İzin', N'Onaylayan personel olmadan onay (CHECK kısıtı)', N'Hata 547', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 547 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T63 [İzin] Doğrudan INSERT: yurtta kalmayan öğrenciye izin (trigger)
-- 52040 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Izinler (OgrenciID, IzinTuru, BaslangicTarihi, BitisTarihi, Neden) VALUES (20, 'Mazeret', '2027-01-08T14:00:00', '2027-01-09T14:00:00', N'Test');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T63', N'İzin', N'Doğrudan INSERT: yurtta kalmayan öğrenciye izin (trigger)', N'Hata 52040', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T63', N'İzin', N'Doğrudan INSERT: yurtta kalmayan öğrenciye izin (trigger)', N'Hata 52040', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52040 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T64 [İzin] Doğrudan INSERT: çakışan izin (trigger)
-- 52041 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Izinler (OgrenciID, IzinTuru, BaslangicTarihi, BitisTarihi, Neden) VALUES (3, 'Gunluk', '2026-12-22T12:00:00', '2026-12-22T20:00:00', N'Test');
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T64', N'İzin', N'Doğrudan INSERT: çakışan izin (trigger)', N'Hata 52041', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T64', N'İzin', N'Doğrudan INSERT: çakışan izin (trigger)', N'Hata 52041', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52041 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T65 [Giriş-çıkış] Gündüz çıkışı (izin gerekmez)
-- Geri almadan önce okuduğum değer 3 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_GirisCikisKaydet @OgrenciID = 1, @HareketTuru = 'Cikis', @PersonelID = 7, @HareketZamani = '2026-12-22T10:00:00';
    SET @gercek = (SELECT CAST(COUNT(*) AS NVARCHAR(10)) FROM dbo.GirisCikis WHERE OgrenciID = 1);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T65', N'Giriş-çıkış', N'Gündüz çıkışı (izin gerekmez)', N'3', @gercek,
                               CASE WHEN @gercek = N'3' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T65', N'Giriş-çıkış', N'Gündüz çıkışı (izin gerekmez)', N'3', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T66 [Giriş-çıkış] İzinsiz gece çıkışı (23:00-06:00)
-- 52052 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_GirisCikisKaydet @OgrenciID = 2, @HareketTuru = 'Cikis', @PersonelID = 7, @HareketZamani = '2026-12-22T23:30:00';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T66', N'Giriş-çıkış', N'İzinsiz gece çıkışı (23:00-06:00)', N'Hata 52052', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T66', N'Giriş-çıkış', N'İzinsiz gece çıkışı (23:00-06:00)', N'Hata 52052', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52052 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T67 [Giriş-çıkış] Art arda iki çıkış kaydı
-- 52051 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_GirisCikisKaydet @OgrenciID = 9, @HareketTuru = 'Cikis', @PersonelID = 3, @HareketZamani = '2026-12-19T10:00:00';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T67', N'Giriş-çıkış', N'Art arda iki çıkış kaydı', N'Hata 52051', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T67', N'Giriş-çıkış', N'Art arda iki çıkış kaydı', N'Hata 52051', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52051 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T68 [Giriş-çıkış] Onaylı izinle gece çıkışı (Hakan, izin 11)
-- Önce giriş kaydı ekliyorum. Sonraki gece çıkışında onaylı izin 11 kullanılmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_GirisCikisKaydet @OgrenciID = 15, @HareketTuru = 'Giris', @PersonelID = 3, @HareketZamani = '2026-12-21T09:00:00';
    EXEC dbo.usp_GirisCikisKaydet @OgrenciID = 15, @HareketTuru = 'Cikis', @PersonelID = 4, @IzinID = 11, @HareketZamani = '2026-12-24T23:30:00';
    SET @gercek = (SELECT CAST(COUNT(*) AS NVARCHAR(10)) FROM dbo.GirisCikis WHERE OgrenciID = 15);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T68', N'Giriş-çıkış', N'Onaylı izinle gece çıkışı (Hakan, izin 11)', N'3', @gercek,
                               CASE WHEN @gercek = N'3' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T68', N'Giriş-çıkış', N'Onaylı izinle gece çıkışı (Hakan, izin 11)', N'3', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T69 [Giriş-çıkış] Yurtta kalmayan öğrenci için hareket kaydı
-- 51070 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_GirisCikisKaydet @OgrenciID = 20, @HareketTuru = 'Cikis', @PersonelID = 3;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T69', N'Giriş-çıkış', N'Yurtta kalmayan öğrenci için hareket kaydı', N'Hata 51070', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T69', N'Giriş-çıkış', N'Yurtta kalmayan öğrenci için hareket kaydı', N'Hata 51070', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51070 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T70 [Giriş-çıkış] Giriş kaydına izin bağlama
-- 52053 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_GirisCikisKaydet @OgrenciID = 9, @HareketTuru = 'Giris', @PersonelID = 3, @IzinID = 3, @HareketZamani = '2026-12-21T10:00:00';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T70', N'Giriş-çıkış', N'Giriş kaydına izin bağlama', N'Hata 52053', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T70', N'Giriş-çıkış', N'Giriş kaydına izin bağlama', N'Hata 52053', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52053 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T71 [Giriş-çıkış] Pasif personelle hareket kaydı
-- 51071 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_GirisCikisKaydet @OgrenciID = 1, @HareketTuru = 'Cikis', @PersonelID = 8, @HareketZamani = '2026-12-22T10:00:00';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T71', N'Giriş-çıkış', N'Pasif personelle hareket kaydı', N'Hata 51071', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T71', N'Giriş-çıkış', N'Pasif personelle hareket kaydı', N'Hata 51071', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51071 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T72 [Ayrılma] Ödenmemiş borcu olan öğrencinin ayrılması (Oğuz)
-- 51084 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_YurttanAyril @OgrenciID = 16, @AyrilmaNedeni = 'KendiIstegi', @PersonelID = 2, @OdaTeslimEdildiMi = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T72', N'Ayrılma', N'Ödenmemiş borcu olan öğrencinin ayrılması (Oğuz)', N'Hata 51084', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T72', N'Ayrılma', N'Ödenmemiş borcu olan öğrencinin ayrılması (Oğuz)', N'Hata 51084', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51084 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T73 [Ayrılma] Odayı teslim etmeden ayrılma
-- 51085 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_YurttanAyril @OgrenciID = 1, @AyrilmaNedeni = 'KendiIstegi', @PersonelID = 2, @OdaTeslimEdildiMi = 0;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T73', N'Ayrılma', N'Odayı teslim etmeden ayrılma', N'Hata 51085', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T73', N'Ayrılma', N'Odayı teslim etmeden ayrılma', N'Hata 51085', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51085 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T74 [Ayrılma] Başarılı ayrılış: konaklama kapanır, yatak Bos olur (Ayşe)
-- Bir ayrılma kaydı olmalı. Yatak boş ve açık konaklama sayısı sıfır olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_YurttanAyril @OgrenciID = 1, @AyrilmaNedeni = 'KendiIstegi', @PersonelID = 2, @OdaTeslimEdildiMi = 1, @AyrilmaID = @a OUTPUT;
    SET @gercek = (SELECT CONCAT((SELECT COUNT(*) FROM dbo.AyrilmaKayitlari WHERE AyrilmaID = @a), N'|', (SELECT Durum FROM dbo.Yataklar WHERE YatakID = 1), N'|', (SELECT COUNT(*) FROM dbo.Konaklamalar WHERE OgrenciID = 1 AND CikisTarihi IS NULL)));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T74', N'Ayrılma', N'Başarılı ayrılış: konaklama kapanır, yatak Bos olur (Ayşe)', N'1|Bos|0', @gercek,
                               CASE WHEN @gercek = N'1|Bos|0' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T74', N'Ayrılma', N'Başarılı ayrılış: konaklama kapanır, yatak Bos olur (Ayşe)', N'1|Bos|0', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T75 [Ayrılma] Mezuniyet ayrılışında öğrenci pasifleşir (Elif)
-- Geri almadan önce okuduğum değer 0 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_YurttanAyril @OgrenciID = 2, @AyrilmaNedeni = 'Mezuniyet', @PersonelID = 2, @OdaTeslimEdildiMi = 1;
    SET @gercek = (SELECT CAST(AktifMi AS NVARCHAR(5)) FROM dbo.Ogrenciler WHERE OgrenciID = 2);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T75', N'Ayrılma', N'Mezuniyet ayrılışında öğrenci pasifleşir (Elif)', N'0', @gercek,
                               CASE WHEN @gercek = N'0' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T75', N'Ayrılma', N'Mezuniyet ayrılışında öğrenci pasifleşir (Elif)', N'0', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T76 [Ayrılma] Aktif konaklaması olmayan öğrencinin ayrılışı
-- 51080 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_YurttanAyril @OgrenciID = 5, @AyrilmaNedeni = 'Diger', @PersonelID = 2, @OdaTeslimEdildiMi = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T76', N'Ayrılma', N'Aktif konaklaması olmayan öğrencinin ayrılışı', N'Hata 51080', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T76', N'Ayrılma', N'Aktif konaklaması olmayan öğrencinin ayrılışı', N'Hata 51080', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51080 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T77 [Ayrılma] Giriş tarihinden önceki ayrılma tarihi (prosedür)
-- 51083 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_YurttanAyril @OgrenciID = 1, @AyrilmaNedeni = 'KendiIstegi', @PersonelID = 2, @OdaTeslimEdildiMi = 1, @AyrilmaTarihi = '20260101';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T77', N'Ayrılma', N'Giriş tarihinden önceki ayrılma tarihi (prosedür)', N'Hata 51083', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T77', N'Ayrılma', N'Giriş tarihinden önceki ayrılma tarihi (prosedür)', N'Hata 51083', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51083 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T78 [Ayrılma] Doğrudan INSERT: kapanmış konaklama için ayrılma kaydı (trigger)
-- 52060 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.AyrilmaKayitlari (KonaklamaID, AyrilmaTarihi, AyrilmaNedeni, IslemYapanPersonelID) VALUES (13, '20261110', 'Diger', 2);
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T78', N'Ayrılma', N'Doğrudan INSERT: kapanmış konaklama için ayrılma kaydı (trigger)', N'Hata 52060', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T78', N'Ayrılma', N'Doğrudan INSERT: kapanmış konaklama için ayrılma kaydı (trigger)', N'Hata 52060', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52060 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T79 [Ayrılma] Doğrudan INSERT: giriş tarihinden önce ayrılma (trigger)
-- 52061 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.AyrilmaKayitlari (KonaklamaID, AyrilmaTarihi, AyrilmaNedeni, IslemYapanPersonelID) VALUES (4, '20260101', 'Diger', 2);
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T79', N'Ayrılma', N'Doğrudan INSERT: giriş tarihinden önce ayrılma (trigger)', N'Hata 52061', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T79', N'Ayrılma', N'Doğrudan INSERT: giriş tarihinden önce ayrılma (trigger)', N'Hata 52061', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52061 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T80 [Oda ve yatak] Kapasitesini aşan yatak ekleme (B201 kapasite 2)
-- 52080 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Yataklar (OdaID, YatakNo) VALUES (7, 3);
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T80', N'Oda ve yatak', N'Kapasitesini aşan yatak ekleme (B201 kapasite 2)', N'Hata 52080', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T80', N'Oda ve yatak', N'Kapasitesini aşan yatak ekleme (B201 kapasite 2)', N'Hata 52080', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52080 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T81 [Oda ve yatak] Oda kapasitesini yerleşik öğrenci sayısının altına düşürme
-- 52090 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Odalar SET Kapasite = 1 WHERE OdaID = 5;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T81', N'Oda ve yatak', N'Oda kapasitesini yerleşik öğrenci sayısının altına düşürme', N'Hata 52090', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T81', N'Oda ve yatak', N'Oda kapasitesini yerleşik öğrenci sayısının altına düşürme', N'Hata 52090', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52090 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T82 [Oda ve yatak] Dolu yatağı elle 'Bos' yapma
-- 52083 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Yataklar SET Durum = 'Bos' WHERE YatakID = 10;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T82', N'Oda ve yatak', N'Dolu yatağı elle ''Bos'' yapma', N'Hata 52083', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T82', N'Oda ve yatak', N'Dolu yatağı elle ''Bos'' yapma', N'Hata 52083', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52083 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T83 [Oda ve yatak] Dolu yatağı doğrudan bakıma alma
-- 52082 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Yataklar SET Durum = 'Bakimda' WHERE YatakID = 10;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T83', N'Oda ve yatak', N'Dolu yatağı doğrudan bakıma alma', N'Hata 52082', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T83', N'Oda ve yatak', N'Dolu yatağı doğrudan bakıma alma', N'Hata 52082', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52082 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T84 [Oda ve yatak] Boş yatağı bakıma alma ve kaydetme (usp_YatakBakimDurumu)
-- Bakım durumunun yanında işlem geçmişine de bir satır eklendiğini kontrol ediyorum.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_YatakBakimDurumu @YatakID = 20, @Bakimda = 1;
    SET @gercek = (SELECT CONCAT((SELECT Durum FROM dbo.Yataklar WHERE YatakID = 20), N'|', (SELECT COUNT(*) FROM dbo.IslemGecmisi WHERE TabloAdi = N'Yataklar' AND KayitID = 20)));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T84', N'Oda ve yatak', N'Boş yatağı bakıma alma ve kaydetme (usp_YatakBakimDurumu)', N'Bakimda|1', @gercek,
                               CASE WHEN @gercek = N'Bakimda|1' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T84', N'Oda ve yatak', N'Boş yatağı bakıma alma ve kaydetme (usp_YatakBakimDurumu)', N'Bakimda|1', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T85 [Oda ve yatak] Dolu yatağı prosedürle bakıma alma
-- 51141 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_YatakBakimDurumu @YatakID = 10, @Bakimda = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T85', N'Oda ve yatak', N'Dolu yatağı prosedürle bakıma alma', N'Hata 51141', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T85', N'Oda ve yatak', N'Dolu yatağı prosedürle bakıma alma', N'Hata 51141', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51141 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T86 [Oda ve yatak] İçinde öğrenci olan odayı kapatma
-- 52091 kodu tetikleyiciden gelir. Kural 06_Triggers.sql içinde uygulanıyor.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Odalar SET AktifMi = 0 WHERE OdaID = 1;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T86', N'Oda ve yatak', N'İçinde öğrenci olan odayı kapatma', N'Hata 52091', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T86', N'Oda ve yatak', N'İçinde öğrenci olan odayı kapatma', N'Hata 52091', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 52091 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T87 [Personel] Personele görev atama (usp_PersonelGorevAta)
-- Geri almadan önce okuduğum değer 1 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_PersonelGorevAta @PersonelID = 3, @GorevID = 4, @BinaID = 2, @Vardiya = 'Aksam';
    SET @gercek = (SELECT CAST(COUNT(*) AS NVARCHAR(10)) FROM dbo.PersonelGorevleri WHERE PersonelID = 3 AND GorevID = 4 AND Vardiya = 'Aksam');
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T87', N'Personel', N'Personele görev atama (usp_PersonelGorevAta)', N'1', @gercek,
                               CASE WHEN @gercek = N'1' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T87', N'Personel', N'Personele görev atama (usp_PersonelGorevAta)', N'1', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T88 [Personel] Aynı görev atamasını tekrarlama
-- 51090 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_PersonelGorevAta @PersonelID = 3, @GorevID = 3, @BinaID = 2, @Vardiya = 'Gunduz';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T88', N'Personel', N'Aynı görev atamasını tekrarlama', N'Hata 51090', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T88', N'Personel', N'Aynı görev atamasını tekrarlama', N'Hata 51090', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51090 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T89 [Personel] Personeli pasifleştirme: görevleri de biter (2 tablo)
-- Personel aktifliği ve devam eden görev sayısı sıfıra düşmeli.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_PersonelPasifle @PersonelID = 7;
    SET @gercek = (SELECT CONCAT((SELECT CAST(AktifMi AS NVARCHAR(5)) FROM dbo.Personeller WHERE PersonelID = 7), N'|', (SELECT COUNT(*) FROM dbo.PersonelGorevleri WHERE PersonelID = 7 AND BitisTarihi IS NULL)));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T89', N'Personel', N'Personeli pasifleştirme: görevleri de biter (2 tablo)', N'0|0', @gercek,
                               CASE WHEN @gercek = N'0|0' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T89', N'Personel', N'Personeli pasifleştirme: görevleri de biter (2 tablo)', N'0|0', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T90 [Personel] Aynı T.C. ile personel ekleme
-- 51101 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_PersonelEkle @TCKimlikNo = '20000000010', @Ad = N'Test', @Soyad = N'Personel', @Telefon = '05301111111', @Eposta = 'test.personel@yurt.example.com';
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T90', N'Personel', N'Aynı T.C. ile personel ekleme', N'Hata 51101', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T90', N'Personel', N'Aynı T.C. ile personel ekleme', N'Hata 51101', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51101 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T91 [Personel] Yeni personel ekleme
-- Yeni personelin adıyla aktiflik değerini aynı satırdan kontrol ediyorum.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_PersonelEkle @TCKimlikNo = '20000000094', @Ad = N'Test', @Soyad = N'Personel', @Telefon = '05301111111', @Eposta = 'test.personel@yurt.example.com', @PersonelID = @a OUTPUT;
    SET @gercek = (SELECT CONCAT(Ad, N' ', Soyad, N'|', CAST(AktifMi AS NVARCHAR(5))) FROM dbo.Personeller WHERE PersonelID = @a);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T91', N'Personel', N'Yeni personel ekleme', N'Test Personel|1', @gercek,
                               CASE WHEN @gercek = N'Test Personel|1' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T91', N'Personel', N'Yeni personel ekleme', N'Test Personel|1', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T92 [Rapor ve görünüm] Boş yatak raporu (tümü)
-- Geri almadan önce okuduğum değer 13 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @t1 TABLE (YatakID INT, BinaID INT, BinaAdi NVARCHAR(50), BinaTuru CHAR(1), OdaNo VARCHAR(10), YatakNo TINYINT, TarifeAdi NVARCHAR(60), AylikUcret DECIMAL(10,2));
    INSERT INTO @t1 EXEC dbo.usp_BosYataklariListele;
    SET @gercek = (SELECT CAST(COUNT(*) AS NVARCHAR(10)) FROM @t1);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T92', N'Rapor ve görünüm', N'Boş yatak raporu (tümü)', N'13', @gercek,
                               CASE WHEN @gercek = N'13' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T92', N'Rapor ve görünüm', N'Boş yatak raporu (tümü)', N'13', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T93 [Rapor ve görünüm] Boş yatak raporu (yalnızca erkek binaları)
-- Geri almadan önce okuduğum değer 8 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @t2 TABLE (YatakID INT, BinaID INT, BinaAdi NVARCHAR(50), BinaTuru CHAR(1), OdaNo VARCHAR(10), YatakNo TINYINT, TarifeAdi NVARCHAR(60), AylikUcret DECIMAL(10,2));
    INSERT INTO @t2 EXEC dbo.usp_BosYataklariListele @BinaTuru = 'E';
    SET @gercek = (SELECT CAST(COUNT(*) AS NVARCHAR(10)) FROM @t2);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T93', N'Rapor ve görünüm', N'Boş yatak raporu (yalnızca erkek binaları)', N'8', @gercek,
                               CASE WHEN @gercek = N'8' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T93', N'Rapor ve görünüm', N'Boş yatak raporu (yalnızca erkek binaları)', N'8', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T94 [Rapor ve görünüm] Borçlu öğrenciler raporu
-- İlk sayı borçlu öğrenci adedi, ikincisi en yüksek bakiye.
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @t3 TABLE (OgrenciID INT, AdSoyad NVARCHAR(101), ToplamBorc DECIMAL(12,2), ToplamOdenen DECIMAL(12,2), KalanBorc DECIMAL(12,2));
    INSERT INTO @t3 EXEC dbo.usp_OgrenciBorcRaporu;
    SET @gercek = (SELECT CONCAT(COUNT(*), N'|', MAX(KalanBorc)) FROM @t3);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T94', N'Rapor ve görünüm', N'Borçlu öğrenciler raporu', N'8|12800.00', @gercek,
                               CASE WHEN @gercek = N'8|12800.00' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T94', N'Rapor ve görünüm', N'Borçlu öğrenciler raporu', N'8|12800.00', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T95 [Rapor ve görünüm] Var olmayan öğrencinin borç raporu
-- 51130 kodu prosedürden gelir. Kontrolü 05_StoredProcedures.sql içinde bulabilirim.
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_OgrenciBorcRaporu @OgrenciID = 999;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T95', N'Rapor ve görünüm', N'Var olmayan öğrencinin borç raporu', N'Hata 51130', N'Hata OLUŞMADI', 'FAIL');
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T95', N'Rapor ve görünüm', N'Var olmayan öğrencinin borç raporu', N'Hata 51130', CONCAT(N'Hata ', @hn, N': ', @hm),
                               CASE WHEN @hn = 51130 THEN 'PASS' ELSE 'FAIL' END);
END CATCH;

-- T96 [Rapor ve görünüm] Oda değişikliği yapan öğrencinin konaklama geçmişi
-- Geri almadan önce okuduğum değer 2 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @t4 TABLE (KonaklamaID INT, BinaAdi NVARCHAR(50), OdaNo VARCHAR(10), YatakNo TINYINT, GirisTarihi DATE, CikisTarihi DATE, KalisGunu INT, Durum NVARCHAR(20), AyrilmaNedeni VARCHAR(15), Not1 NVARCHAR(200));
    INSERT INTO @t4 EXEC dbo.usp_OgrenciKonaklamaGecmisi @OgrenciID = 13;
    SET @gercek = (SELECT CAST(COUNT(*) AS NVARCHAR(10)) FROM @t4);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T96', N'Rapor ve görünüm', N'Oda değişikliği yapan öğrencinin konaklama geçmişi', N'2', @gercek,
                               CASE WHEN @gercek = N'2' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T96', N'Rapor ve görünüm', N'Oda değişikliği yapan öğrencinin konaklama geçmişi', N'2', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T97 [Rapor ve görünüm] vw_AktifKonaklamalar satır sayısı
-- Geri almadan önce okuduğum değer 13 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @a = 0;
    SET @gercek = (SELECT CAST(COUNT(*) AS NVARCHAR(10)) FROM dbo.vw_AktifKonaklamalar);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T97', N'Rapor ve görünüm', N'vw_AktifKonaklamalar satır sayısı', N'13', @gercek,
                               CASE WHEN @gercek = N'13' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T97', N'Rapor ve görünüm', N'vw_AktifKonaklamalar satır sayısı', N'13', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T98 [Rapor ve görünüm] vw_BorcDurumu toplam kalan borç
-- 151.200 TL borçtan 116.600 TL ödeme çıkınca 34.600 TL kalmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @a = 0;
    SET @gercek = (SELECT CAST(SUM(Kalan) AS NVARCHAR(30)) FROM dbo.vw_BorcDurumu);
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T98', N'Rapor ve görünüm', N'vw_BorcDurumu toplam kalan borç', N'34600.00', @gercek,
                               CASE WHEN @gercek = N'34600.00' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T98', N'Rapor ve görünüm', N'vw_BorcDurumu toplam kalan borç', N'34600.00', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- T99 [Rapor ve görünüm] vw_YatakDurumu: dolu yatak sayısı ile aktif konaklama sayısı eşit
-- Dolu yatak sayısı ve açık konaklama sayısı ayrı ayrı 13 olmalı.
BEGIN TRY
    BEGIN TRANSACTION;
    SET @a = 0;
    SET @gercek = (SELECT CONCAT((SELECT COUNT(*) FROM dbo.vw_YatakDurumu WHERE Durum = 'Dolu'), N'|', (SELECT COUNT(*) FROM dbo.Konaklamalar WHERE CikisTarihi IS NULL)));
    ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T99', N'Rapor ve görünüm', N'vw_YatakDurumu: dolu yatak sayısı ile aktif konaklama sayısı eşit', N'13|13', @gercek,
                               CASE WHEN @gercek = N'13|13' THEN 'PASS' ELSE 'FAIL' END);
END TRY
BEGIN CATCH
    SET @hn = ERROR_NUMBER(); SET @hm = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    INSERT INTO @Sonuc VALUES ('T99', N'Rapor ve görünüm', N'vw_YatakDurumu: dolu yatak sayısı ile aktif konaklama sayısı eşit', N'13|13', CONCAT(N'BEKLENMEYEN HATA ', @hn, N': ', @hm), 'FAIL');
END CATCH;

-- ===================================================================
-- SONUÇLAR
-- ===================================================================
-- İlk sonuç tablosunda beklenen değer ile işlemden okunan gerçek değer yan yana.
SELECT TestNo, Grup, Senaryo, Beklenen, Gerceklesen, Sonuc
FROM   @Sonuc
ORDER BY TestNo;

-- Geçerli işlemin doğru sonuç vermesi de geçersiz işlemin doğru hatayla reddedilmesi de başarıdır.
SELECT COUNT(*)                                          AS ToplamTest,
       SUM(CASE WHEN Sonuc = 'PASS' THEN 1 ELSE 0 END)   AS Basarili,
       SUM(CASE WHEN Sonuc = 'FAIL' THEN 1 ELSE 0 END)   AS Basarisiz
FROM   @Sonuc;

-- Başarısız testler varsa yalnızca onları göster (boş dönmesi beklenir)
SELECT TestNo, Senaryo, Beklenen, Gerceklesen
FROM   @Sonuc
WHERE  Sonuc = 'FAIL'
ORDER BY TestNo;
GO
