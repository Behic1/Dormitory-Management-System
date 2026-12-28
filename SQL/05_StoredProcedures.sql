/* =====================================================================
   DOSYA      : 05_StoredProcedures.sql
   PROJE      : Yurt Yönetim Sistemi
   AMAÇ       : İş akışlarını tek bir çağrıyla, kontrollü ve geri alınabilir
                biçimde yürüten 20 Stored Procedure.
   ÇALIŞTIRMA : 02_Tablolar.sql'den sonra. (03 ve 04'ten bağımsız oluşturulur;
                ancak çalışırken 06_Triggers.sql'deki trigger'lar da gerekir.)
                Dosya tekrar çalıştırılabilir (CREATE OR ALTER).

   Prosedürlerdeki kontroller 51xxx, tetikleyicilerdeki kontroller 52xxx
   numaralı hataları döndürür. Bazı kurallar sadece prosedürde denetlenir.

   TRANSACTION DESENİ (birden fazla tabloya yazan prosedürlerde):
     - Dışarıda transaction yoksa prosedür kendi transaction'ını açar,
       başarılıysa COMMIT, hata olursa ROLLBACK yapar.
     - Dışarıda transaction varsa (ör. test dosyası) SAVE TRANSACTION ile
       kayıt noktası koyar. Dış işlem devam edebiliyorsa bu noktaya döner.
       Trigger tam ROLLBACK yapmışsa dış işlem de sona ermiştir.
     - Hata her durumda THROW ile üst katmana (arayüze/teste) iletilir.

   HATA KODLARI (THROW numaraları):
     51001-51009  Öğrenci: ekle / güncelle / pasifleştir / aktifleştir
     51010-51019  Yerleştirme
     51020-51029  Oda değişikliği
     51030-51039  Ödeme
     51040        Aylık borç oluşturma
     51050-51059  İzin oluşturma
     51060-51069  İzin kararı
     51070-51079  Giriş-çıkış kaydı
     51080-51089  Yurttan ayrılma
     51090-51119  Personel
     51120-51139  Raporlar
   ===================================================================== */

USE YurtYonetimDB;
GO
-- Bağlantı ayarlarını filtreli indekslerle uyumlu tutuyorum.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ARITHABORT ON;
GO

/* =====================================================================
   1) usp_OgrenciEkle  [EKLEME]  - Yeni öğrenci kaydı
   Not: Kayıt işleminin tüm girdi kontrollerini (T.C. kimlik,
   telefon, e-posta) buraya topladım ki hatalı veri hiç tabloya
   girmesin.
   Tek tabloya yazar (Ogrenciler). Önceden kontrol: zorunlu alanlar, TC biçimi,
   cinsiyet, bölümün varlığı, TC / öğrenci no / e-posta tekrarı.
   Çağrı:
     DECLARE @id INT;
     EXEC dbo.usp_OgrenciEkle @OgrenciNo='20269999', @TCKimlikNo='12345678901',
          @Ad=N'Deniz', @Soyad=N'Yurt', @Cinsiyet='K', @DogumTarihi='20060101',
          @Telefon='05051234567', @Eposta='deniz.yurt@ogr.example.edu.tr',
          @BolumID=1, @Sinif=1, @VeliAdSoyad=N'Veli Yurt', @VeliTelefon='05337654321',
          @YeniOgrenciID=@id OUTPUT;
   ===================================================================== */
-- CREATE OR ALTER varsa tanımı günceller. Prosedürü çalıştırmak için ayrıca EXEC gerekir.
CREATE OR ALTER PROCEDURE dbo.usp_OgrenciEkle
    @OgrenciNo      VARCHAR(20),
    @TCKimlikNo     CHAR(11),
    @Ad             NVARCHAR(50),
    @Soyad          NVARCHAR(50),
    @Cinsiyet       CHAR(1),
    @DogumTarihi    DATE,
    @Telefon        VARCHAR(15),
    @Eposta         VARCHAR(100),
    @BolumID        INT,
    @Sinif          TINYINT,
    @VeliAdSoyad    NVARCHAR(100),
    @VeliTelefon    VARCHAR(15),
    @YeniOgrenciID  INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    -- NOCOUNT, etkilenen satır sayısı mesajlarını kapatır. SELECT sonuçları yine döner.
    -- 1) Zorunlu alan ve biçim kontrolleri
    -- LTRIM ve RTRIM iki uçtaki boşlukları kaldırır. ISNULL eksik değeri boş metin gibi kontrol eder.
    IF ISNULL(LTRIM(RTRIM(@OgrenciNo)), '') = '' OR ISNULL(LTRIM(RTRIM(@Ad)), N'') = N''
       OR ISNULL(LTRIM(RTRIM(@Soyad)), N'') = N'' OR ISNULL(LTRIM(RTRIM(@VeliAdSoyad)), N'') = N''
        THROW 51001, N'Öğrenci no, ad, soyad ve veli adı boş bırakılamaz.', 1;
    IF @TCKimlikNo IS NULL OR @TCKimlikNo NOT LIKE '[1-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
        THROW 51001, N'T.C. kimlik numarası 11 haneli olmalı, yalnızca rakam içermeli ve 0 ile başlamamalıdır.', 1;
    IF @Cinsiyet IS NULL OR @Cinsiyet NOT IN ('K', 'E')
        THROW 51001, N'Cinsiyet K (kız) veya E (erkek) olmalıdır.', 1;
    IF @Telefon IS NULL OR LEN(@Telefon) NOT BETWEEN 10 AND 15 OR @Telefon LIKE '%[^0-9]%'
       OR @VeliTelefon IS NULL OR LEN(@VeliTelefon) NOT BETWEEN 10 AND 15 OR @VeliTelefon LIKE '%[^0-9]%'
        THROW 51001, N'Telefon numaraları yalnızca rakamdan oluşmalı ve 10-15 hane olmalıdır.', 1;
    IF @Eposta IS NULL OR @Eposta NOT LIKE '%_@_%._%'
        THROW 51001, N'E-posta adresi geçerli biçimde olmalıdır.', 1;
    IF @DogumTarihi IS NULL OR @DogumTarihi < '19500101' OR @DogumTarihi > CAST(GETDATE() AS DATE)
        THROW 51001, N'Doğum tarihi 1950 ile bugün arasında olmalıdır.', 1;
    IF @Sinif IS NULL OR @Sinif > 6
        THROW 51001, N'Sınıf 0 (hazırlık) ile 6 arasında olmalıdır.', 1;

    -- 2) Varlık ve tekrar kontrolleri
    -- EXISTS yalnızca kayıt var mı diye bakar. SELECT 1 burada herhangi bir sütun okumaya gerek olmadığını anlatır.
    IF NOT EXISTS (SELECT 1 FROM dbo.Bolumler WHERE BolumID = @BolumID)
        THROW 51005, N'Seçilen bölüm bulunamadı.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Ogrenciler WHERE TCKimlikNo = @TCKimlikNo)
        THROW 51002, N'Bu T.C. kimlik numarasıyla kayıtlı bir öğrenci zaten var.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Ogrenciler WHERE OgrenciNo = @OgrenciNo)
        THROW 51003, N'Bu öğrenci numarasıyla kayıtlı bir öğrenci zaten var.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Ogrenciler WHERE Eposta = @Eposta)
        THROW 51004, N'Bu e-posta adresiyle kayıtlı bir öğrenci zaten var.', 1;

    -- 3) Kayıt
    INSERT INTO dbo.Ogrenciler
        (OgrenciNo, TCKimlikNo, Ad, Soyad, Cinsiyet, DogumTarihi, Telefon, Eposta, BolumID, Sinif, VeliAdSoyad, VeliTelefon)
    VALUES
        (@OgrenciNo, @TCKimlikNo, @Ad, @Soyad, @Cinsiyet, @DogumTarihi, @Telefon, @Eposta, @BolumID, @Sinif, @VeliAdSoyad, @VeliTelefon);

    -- Aynı kapsamda oluşan son kimliği alıyorum. Tetikleyicinin yazdığı günlük numarasıyla karışmaz.
    SET @YeniOgrenciID = SCOPE_IDENTITY();   -- az önce üretilen OgrenciID
END;
GO

/* =====================================================================
   2) usp_OgrenciGuncelle  [GÜNCELLEME]
   Not: Güncellemeyi ayrı prosedür yaptım; böylece her
   değişiklik işlem geçmişine trigger ile düşüyor ve kimin neyi
   değiştirdiği izlenebiliyor.
   Öğrencinin değişebilen bilgilerini günceller (TC, öğrenci no, cinsiyet değişmez).
   Çağrı: EXEC dbo.usp_OgrenciGuncelle @OgrenciID=1, @Telefon='05059998877', ...
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_OgrenciGuncelle
    @OgrenciID    INT,
    @Ad           NVARCHAR(50),
    @Soyad        NVARCHAR(50),
    @Telefon      VARCHAR(15),
    @Eposta       VARCHAR(100),
    @BolumID      INT,
    @Sinif        TINYINT,
    @VeliAdSoyad  NVARCHAR(100),
    @VeliTelefon  VARCHAR(15)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.Ogrenciler WHERE OgrenciID = @OgrenciID)
        THROW 51007, N'Öğrenci bulunamadı.', 1;
    IF ISNULL(LTRIM(RTRIM(@Ad)), N'') = N'' OR ISNULL(LTRIM(RTRIM(@Soyad)), N'') = N'' OR ISNULL(LTRIM(RTRIM(@VeliAdSoyad)), N'') = N''
        THROW 51001, N'Ad, soyad ve veli adı boş bırakılamaz.', 1;
    IF @Telefon IS NULL OR LEN(@Telefon) NOT BETWEEN 10 AND 15 OR @Telefon LIKE '%[^0-9]%'
       OR @VeliTelefon IS NULL OR LEN(@VeliTelefon) NOT BETWEEN 10 AND 15 OR @VeliTelefon LIKE '%[^0-9]%'
        THROW 51001, N'Telefon numaraları yalnızca rakamdan oluşmalı ve 10-15 hane olmalıdır.', 1;
    IF @Eposta IS NULL OR @Eposta NOT LIKE '%_@_%._%'
        THROW 51001, N'E-posta adresi geçerli biçimde olmalıdır.', 1;
    IF @Sinif IS NULL OR @Sinif > 6
        THROW 51001, N'Sınıf 0 (hazırlık) ile 6 arasında olmalıdır.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Bolumler WHERE BolumID = @BolumID)
        THROW 51005, N'Seçilen bölüm bulunamadı.', 1;
    -- E-posta başka bir kişide kullanılmışsa reddediyorum. Öğrencinin kendi kaydını hariç tutuyorum.
    IF EXISTS (SELECT 1 FROM dbo.Ogrenciler WHERE Eposta = @Eposta AND OgrenciID <> @OgrenciID)
        THROW 51004, N'Bu e-posta adresi başka bir öğrenciye ait.', 1;

    UPDATE dbo.Ogrenciler
    SET    Ad = @Ad, Soyad = @Soyad, Telefon = @Telefon, Eposta = @Eposta,
           BolumID = @BolumID, Sinif = @Sinif, VeliAdSoyad = @VeliAdSoyad, VeliTelefon = @VeliTelefon
    WHERE  OgrenciID = @OgrenciID;
END;
GO

/* =====================================================================
   3) usp_OgrenciPasifle  [SİLME = SOFT DELETE]
   Not: Öğrenciyi silmek yerine pasif yapıyorum (soft delete);
   çünkü silersem borç ve konaklama geçmişi yetim kalır.
   Öğrenciyi fiziksel silmez, AktifMi = 0 yapar (geçmiş kayıtlar korunur).
   Yurtta kalan (aktif konaklaması olan) öğrenci pasifleştirilemez.
   Çağrı: EXEC dbo.usp_OgrenciPasifle @OgrenciID = 19;
   ===================================================================== */
-- Fiziksel silme yapmıyorum. Eski borç ve konaklamalar aynı öğrenciye bağlı kalıyor.
CREATE OR ALTER PROCEDURE dbo.usp_OgrenciPasifle
    @OgrenciID INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Aktif BIT;
    SELECT @Aktif = AktifMi FROM dbo.Ogrenciler WHERE OgrenciID = @OgrenciID;

    IF @Aktif IS NULL
        THROW 51007, N'Öğrenci bulunamadı.', 1;
    IF @Aktif = 0
        THROW 51009, N'Öğrenci zaten pasif durumda.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Konaklamalar WHERE OgrenciID = @OgrenciID AND CikisTarihi IS NULL)
        THROW 51008, N'Yurtta kalan öğrenci pasifleştirilemez. Önce yurttan ayrılış işlemi yapılmalıdır.', 1;

    UPDATE dbo.Ogrenciler SET AktifMi = 0 WHERE OgrenciID = @OgrenciID;
END;
GO

/* =====================================================================
   4) usp_OgrenciAktifle  [GÜNCELLEME] - Pasif öğrenciyi yeniden aktif yapar
   Not: Pasifleştirmenin tersi; mezun veya ayrılmış öğrenci geri
   dönerse kaydını yeniden açabilmek için yazdım.
   Çağrı: EXEC dbo.usp_OgrenciAktifle @OgrenciID = 5;
   ===================================================================== */
-- Aktifleştirmek sadece kaydı açar. Yerleştirme için ayrıca boş bir yatak seçilmelidir.
CREATE OR ALTER PROCEDURE dbo.usp_OgrenciAktifle
    @OgrenciID INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Aktif BIT;
    SELECT @Aktif = AktifMi FROM dbo.Ogrenciler WHERE OgrenciID = @OgrenciID;

    IF @Aktif IS NULL
        THROW 51007, N'Öğrenci bulunamadı.', 1;
    IF @Aktif = 1
        THROW 51006, N'Öğrenci zaten aktif durumda.', 1;

    UPDATE dbo.Ogrenciler SET AktifMi = 1 WHERE OgrenciID = @OgrenciID;
END;
GO

/* =====================================================================
   5) usp_OgrenciYerlestir  [EKLEME - ÇOK TABLOLU]  Kayıt ve yerleştirme
   Not: Projenin en kritik prosedürü: 6 kontrolü (cinsiyet-bina,
   kapasite, bakım, çift yatak ...) sırayla yapıyorum, sonra konaklama +
   ilk borcu tek transaction'da yazıyorum ki yarım kayıt kalmasın.
   Yazdığı tablolar: Konaklamalar + Borclar (ilk ay ücreti)
   Dolaylı (trigger ile): Yataklar.Durum = 'Dolu', IslemGecmisi
   Kontroller (sırasıyla):
     51010 öğrenci yok | 51011 pasif öğrenci | 51012 zaten yurtta
     51013 yatak yok | 51016 oda/bina kapalı | 51017 cinsiyet-bina uyumsuz
     51018 oda kapasitesi dolu | 51015 yatak bakımda | 51014 yatak dolu
   Çağrı:
     DECLARE @kon INT, @borc INT;
     EXEC dbo.usp_OgrenciYerlestir @OgrenciID=20, @YatakID=20,
          @KonaklamaID=@kon OUTPUT, @BorcID=@borc OUTPUT;
   ===================================================================== */
-- Bu işlem konaklama ve ilk ay borcunu birlikte açar. Yatağın durumunu 06 dosyasındaki tetikleyici değiştirir.
CREATE OR ALTER PROCEDURE dbo.usp_OgrenciYerlestir
    @OgrenciID    INT,
    @YatakID      INT,
    @GirisTarihi  DATE = NULL,
    @KonaklamaID  INT  = NULL OUTPUT,
    @BorcID       INT  = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @DisTran BIT = CASE WHEN @@TRANCOUNT > 0 THEN 1 ELSE 0 END;
    SET @GirisTarihi = ISNULL(@GirisTarihi, CAST(GETDATE() AS DATE));

    DECLARE @Cinsiyet CHAR(1), @OgrAktif BIT;
    DECLARE @OdaID INT, @Kapasite TINYINT, @OdaAktif BIT, @BinaAktif BIT, @BinaTuru CHAR(1);
    DECLARE @YatakDurum VARCHAR(10), @Ucret DECIMAL(10,2), @DoluSayisi INT;

    -- Öğrenci kontrolleri
    SELECT @Cinsiyet = Cinsiyet, @OgrAktif = AktifMi FROM dbo.Ogrenciler WHERE OgrenciID = @OgrenciID;
    IF @Cinsiyet IS NULL
        THROW 51010, N'Öğrenci bulunamadı.', 1;
    IF @OgrAktif = 0
        THROW 51011, N'Pasif durumdaki öğrenci yurda yerleştirilemez.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Konaklamalar WHERE OgrenciID = @OgrenciID AND CikisTarihi IS NULL)
        THROW 51012, N'Öğrencinin zaten aktif bir konaklaması var. Oda değiştirmek için usp_OdaDegistir kullanılmalıdır.', 1;

    -- Yatak, oda, bina ve tarife bilgisi tek sorguda
    SELECT @OdaID = o.OdaID, @Kapasite = o.Kapasite, @OdaAktif = o.AktifMi, @BinaAktif = b.AktifMi,
           @BinaTuru = b.BinaTuru, @YatakDurum = y.Durum, @Ucret = t.AylikUcret
    FROM   dbo.Yataklar AS y
           INNER JOIN dbo.Odalar          AS o ON o.OdaID   = y.OdaID
           INNER JOIN dbo.Binalar         AS b ON b.BinaID  = o.BinaID
           INNER JOIN dbo.UcretTarifeleri AS t ON t.TarifeID = o.TarifeID
    WHERE  y.YatakID = @YatakID;

    IF @OdaID IS NULL
        THROW 51013, N'Seçilen yatak bulunamadı.', 1;
    IF @OdaAktif = 0 OR @BinaAktif = 0
        THROW 51016, N'Seçilen oda veya bina kullanıma kapalı.', 1;
    IF @BinaTuru <> @Cinsiyet
        THROW 51017, N'Öğrencinin cinsiyeti ile bina türü uyuşmuyor (kız öğrenci erkek yurduna / erkek öğrenci kız yurduna yerleştirilemez).', 1;

    -- Odadaki aktif öğrenci sayısını buluyorum. Boş görünen yataktan önce odanın sınırını kontrol ediyorum.
    SELECT @DoluSayisi = COUNT(*)
    FROM   dbo.Konaklamalar AS k
           INNER JOIN dbo.Yataklar AS y ON y.YatakID = k.YatakID
    WHERE  y.OdaID = @OdaID AND k.CikisTarihi IS NULL;

    IF @DoluSayisi >= @Kapasite
        THROW 51018, N'Odanın kapasitesi dolu; yeni öğrenci yerleştirilemez.', 1;
    IF @YatakDurum = 'Bakimda'
        THROW 51015, N'Seçilen yatak bakımda; kullanıma uygun değil.', 1;
    IF @YatakDurum = 'Dolu'
        THROW 51014, N'Seçilen yatak dolu.', 1;

    -- Yazma işlemleri: iki tablo birlikte, ya hep ya hiç
    BEGIN TRY
        -- İşlemi dışarıdan başlatan varsa onun adına COMMIT yapmıyorum. Kendi adımıma bir dönüş noktası koyuyorum.
        IF @DisTran = 0
        BEGIN
            BEGIN TRANSACTION;
        END
        ELSE
        BEGIN
            SAVE TRANSACTION usp_OgrenciYerlestir;
        END

        INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi)
        VALUES (@OgrenciID, @YatakID, @GirisTarihi);
        -- Yeni konaklamanın numarasını hemen alıyorum. Birazdan açacağım borç bu numaraya bağlanacak.
        SET @KonaklamaID = SCOPE_IDENTITY();

        -- İlk ayın ücreti hemen tahakkuk eder
        -- Ayı tek bir tarihle ifade etmek için günü 1 seçiyorum. Geç girişte vade girişten yedi gün sonraya kayıyor.
        DECLARE @Donem DATE = DATEFROMPARTS(YEAR(@GirisTarihi), MONTH(@GirisTarihi), 1);
        DECLARE @SonOdeme DATE = CASE WHEN @GirisTarihi > DATEADD(DAY, 14, @Donem)
                                      THEN DATEADD(DAY, 7, @GirisTarihi)
                                      ELSE DATEADD(DAY, 14, @Donem) END;
        INSERT INTO dbo.Borclar (KonaklamaID, Donem, Tutar, SonOdemeTarihi)
        VALUES (@KonaklamaID, @Donem, @Ucret, @SonOdeme);
        SET @BorcID = SCOPE_IDENTITY();

        IF @DisTran = 0 COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        -- XACT_STATE() değeri 1 olan bir dış işlem varsa kendi noktama dönerim. THROW asıl hatayı çağırana iletir.
        IF @DisTran = 0 AND XACT_STATE() <> 0
        BEGIN
            ROLLBACK TRANSACTION;
        END
        ELSE IF @DisTran = 1 AND XACT_STATE() = 1
        BEGIN
            ROLLBACK TRANSACTION usp_OgrenciYerlestir;
        END;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   6) usp_OdaDegistir  [GÜNCELLEME + EKLEME - ÇOK TABLOLU]  Oda değişikliği
   Not: Eski konaklamayı kapatıp yenisini açmak iki ayrı adım;
   biri başarısız olursa öğrenci yatağını kaybetmesin diye üç tabloyu
   tek transaction'a koydum.
   Yazdığı tablolar: Konaklamalar (eskiyi kapat, yeniyi aç) + OdaDegisiklikleri
   Dolaylı (trigger ile): Yataklar.Durum (eski Bos, yeni Dolu), IslemGecmisi
   Kontroller: 51020 aktif konaklama yok | 51021 personel yok/pasif | 51022 yeni yatak yok
     51023 hedef yatak dolu | 51024 aynı yatak | 51025 cinsiyet-bina uyumsuz
     51026 hedef yatak bakımda/oda-bina kapalı | 51027 tarih hatalı | 51028 neden boş
     51029 hedef oda kapasitesi dolu
   Çağrı:
     DECLARE @yeni INT;
     EXEC dbo.usp_OdaDegistir @OgrenciID=10, @YeniYatakID=16, @Neden=N'Ders çalışma ortamı',
          @PersonelID=2, @YeniKonaklamaID=@yeni OUTPUT;
   ===================================================================== */
-- Yatak numarasını eski satırda değiştirsem geçmiş kaybolurdu. Eski kaydı kapatıp yenisini açıyorum.
CREATE OR ALTER PROCEDURE dbo.usp_OdaDegistir
    @OgrenciID         INT,
    @YeniYatakID       INT,
    @Neden             NVARCHAR(200),
    @PersonelID        INT,
    @DegisiklikTarihi  DATE = NULL,
    @YeniKonaklamaID   INT  = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @DisTran BIT = CASE WHEN @@TRANCOUNT > 0 THEN 1 ELSE 0 END;
    SET @DegisiklikTarihi = ISNULL(@DegisiklikTarihi, CAST(GETDATE() AS DATE));

    DECLARE @EskiKonID INT, @EskiYatakID INT, @EskiGiris DATE, @EskiOdaID INT, @Cinsiyet CHAR(1);
    DECLARE @YeniOdaID INT, @Kapasite TINYINT, @OdaAktif BIT, @BinaAktif BIT, @BinaTuru CHAR(1), @YatakDurum VARCHAR(10);
    DECLARE @DoluSayisi INT;

    -- Öğrencinin mevcut aktif konaklaması
    SELECT @EskiKonID = k.KonaklamaID, @EskiYatakID = k.YatakID, @EskiGiris = k.GirisTarihi, @EskiOdaID = y.OdaID
    FROM   dbo.Konaklamalar AS k
           INNER JOIN dbo.Yataklar AS y ON y.YatakID = k.YatakID
    WHERE  k.OgrenciID = @OgrenciID AND k.CikisTarihi IS NULL;
    IF @EskiKonID IS NULL
        THROW 51020, N'Öğrencinin aktif bir konaklaması yok; oda değişikliği yapılamaz.', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.Personeller WHERE PersonelID = @PersonelID AND AktifMi = 1)
        THROW 51021, N'İşlemi yapan personel bulunamadı veya aktif değil.', 1;
    IF ISNULL(LTRIM(RTRIM(@Neden)), N'') = N''
        THROW 51028, N'Oda değişikliği nedeni boş bırakılamaz.', 1;
    IF @DegisiklikTarihi < @EskiGiris OR @DegisiklikTarihi > CAST(GETDATE() AS DATE)
        THROW 51027, N'Değişiklik tarihi, mevcut konaklamanın giriş tarihinden önce veya bugünden sonra olamaz.', 1;

    SELECT @Cinsiyet = Cinsiyet FROM dbo.Ogrenciler WHERE OgrenciID = @OgrenciID;

    -- Hedef yatak bilgisi
    SELECT @YeniOdaID = o.OdaID, @Kapasite = o.Kapasite, @OdaAktif = o.AktifMi, @BinaAktif = b.AktifMi,
           @BinaTuru = b.BinaTuru, @YatakDurum = y.Durum
    FROM   dbo.Yataklar AS y
           INNER JOIN dbo.Odalar  AS o ON o.OdaID  = y.OdaID
           INNER JOIN dbo.Binalar AS b ON b.BinaID = o.BinaID
    WHERE  y.YatakID = @YeniYatakID;

    IF @YeniOdaID IS NULL
        THROW 51022, N'Hedef yatak bulunamadı.', 1;
    IF @YeniYatakID = @EskiYatakID
        THROW 51024, N'Öğrenci zaten bu yatakta kalıyor; farklı bir yatak seçilmelidir.', 1;
    IF @BinaTuru <> @Cinsiyet
        THROW 51025, N'Hedef bina, öğrencinin cinsiyetine uygun değil.', 1;
    IF @OdaAktif = 0 OR @BinaAktif = 0 OR @YatakDurum = 'Bakimda'
        THROW 51026, N'Hedef yatak bakımda veya oda/bina kullanıma kapalı.', 1;

    -- Aynı odada yatak değişince kişi sayısı artmaz. Yeni bir odaya geçişte ise kapasiteyi kontrol ediyorum.
    IF @YeniOdaID <> @EskiOdaID      -- aynı oda içinde yatak değişiminde kapasite değişmez
    BEGIN
        SELECT @DoluSayisi = COUNT(*)
        FROM   dbo.Konaklamalar AS k
               INNER JOIN dbo.Yataklar AS y ON y.YatakID = k.YatakID
        WHERE  y.OdaID = @YeniOdaID AND k.CikisTarihi IS NULL;
        IF @DoluSayisi >= @Kapasite
            THROW 51029, N'Hedef odanın kapasitesi dolu.', 1;
    END

    IF @YatakDurum = 'Dolu'
        THROW 51023, N'Hedef yatak dolu; oda değişikliği yapılamaz.', 1;

    -- Yazma işlemleri: üç adım birlikte, ya hep ya hiç
    BEGIN TRY
        IF @DisTran = 0
        BEGIN
            BEGIN TRANSACTION;
        END
        ELSE
        BEGIN
            SAVE TRANSACTION usp_OdaDegistir;
        END

        -- Adım 1: eski konaklamayı kapat (trigger eski yatağı Bos yapar)
        UPDATE dbo.Konaklamalar
        SET    CikisTarihi = @DegisiklikTarihi, Aciklama = N'Oda değişikliği ile kapandı'
        WHERE  KonaklamaID = @EskiKonID;

        -- Adım 2: yeni konaklamayı aç (trigger yeni yatağı Dolu yapar)
        INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi, Aciklama)
        VALUES (@OgrenciID, @YeniYatakID, @DegisiklikTarihi, N'Oda değişikliği ile açıldı');
        -- Yeni kimlik değişiklik tablosuna gider. Bu sayede eski ve yeni konaklama birlikte sorgulanabilir.
        SET @YeniKonaklamaID = SCOPE_IDENTITY();

        -- Adım 3: değişiklik tarihçesi
        INSERT INTO dbo.OdaDegisiklikleri (EskiKonaklamaID, YeniKonaklamaID, Neden, IslemYapanPersonelID)
        VALUES (@EskiKonID, @YeniKonaklamaID, @Neden, @PersonelID);

        IF @DisTran = 0 COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @DisTran = 0 AND XACT_STATE() <> 0
        BEGIN
            ROLLBACK TRANSACTION;
        END
        ELSE IF @DisTran = 1 AND XACT_STATE() = 1
        BEGIN
            ROLLBACK TRANSACTION usp_OdaDegistir;
        END;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   7) usp_OdemeAl  [EKLEME + KONTROL]  Ödeme alma
   Not: Makbuz numarasını SEQUENCE ile ürettim ki iki kişi aynı
   anda ödeme alsa bile numara çakışmasın. Ödeme borcu aşamıyor.
   Yazdığı tablo: Odemeler. Trigger, ilgili Borclar.Durum alanını günceller.
   Kontroller: 51030 borç yok | 51031 tutar <= 0 | 51032 yöntem geçersiz
     51033 personel yok/pasif | 51034 borç zaten ödenmiş | 51035 tutar kalan borcu aşıyor
   Çağrı:
     DECLARE @odeme INT, @makbuz VARCHAR(20), @kalan DECIMAL(10,2);
     EXEC dbo.usp_OdemeAl @BorcID=51, @Tutar=1000, @OdemeYontemi='Nakit', @PersonelID=6,
          @OdemeID=@odeme OUTPUT, @MakbuzNo=@makbuz OUTPUT, @KalanBorc=@kalan OUTPUT;
   ===================================================================== */
-- Ödeme girişi için BorcID yeterlidir. Öğrenciyi bulmak için borcun konaklama bağlantısını izleyebilirim.
CREATE OR ALTER PROCEDURE dbo.usp_OdemeAl
    @BorcID        INT,
    @Tutar         DECIMAL(10,2),
    @OdemeYontemi  VARCHAR(12),
    @PersonelID    INT,
    @OdemeID       INT           = NULL OUTPUT,
    @MakbuzNo      VARCHAR(20)   = NULL OUTPUT,
    @KalanBorc     DECIMAL(10,2) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @DisTran BIT = CASE WHEN @@TRANCOUNT > 0 THEN 1 ELSE 0 END;
    DECLARE @BorcTutar DECIMAL(10,2), @Odenen DECIMAL(10,2), @Kalan DECIMAL(10,2), @Mesaj NVARCHAR(400);

    SELECT @BorcTutar = Tutar FROM dbo.Borclar WHERE BorcID = @BorcID;
    IF @BorcTutar IS NULL
        THROW 51030, N'Ödeme yapılmak istenen borç kaydı bulunamadı.', 1;
    IF @Tutar IS NULL OR @Tutar <= 0
        THROW 51031, N'Ödeme tutarı sıfırdan büyük olmalıdır (negatif veya sıfır ödeme kabul edilmez).', 1;
    IF @OdemeYontemi IS NULL OR @OdemeYontemi NOT IN ('Nakit', 'Havale', 'KrediKarti')
        THROW 51032, N'Ödeme yöntemi Nakit, Havale veya KrediKarti olmalıdır.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Personeller WHERE PersonelID = @PersonelID AND AktifMi = 1)
        THROW 51033, N'Ödemeyi alan personel bulunamadı veya aktif değil.', 1;

    -- Daha önce hiç ödeme yoksa SUM sonucu NULL olur. Hesapta bunu 0 kabul ediyorum.
    SELECT @Odenen = ISNULL(SUM(Tutar), 0) FROM dbo.Odemeler WHERE BorcID = @BorcID;
    SET @Kalan = @BorcTutar - @Odenen;

    IF @Kalan <= 0
        THROW 51034, N'Bu borç zaten tamamen ödenmiş.', 1;
    -- Fazla ödeme burada 51035 ile reddedilir. Doğrudan tabloya yazılırsa 06 dosyasında 52020 kontrolü var.
    IF @Tutar > @Kalan
    BEGIN
        SET @Mesaj = CONCAT(N'Ödeme tutarı kalan borcu aşıyor. Kalan borç: ', CONVERT(NVARCHAR(20), @Kalan), N' TL.');
        THROW 51035, @Mesaj, 1;
    END

    BEGIN TRY
        IF @DisTran = 0
        BEGIN
            BEGIN TRANSACTION;
        END
        ELSE
        BEGIN
            SAVE TRANSACTION usp_OdemeAl;
        END

        -- Makbuz no: sequence ile benzersiz, örn. MKB-2026-0046
        DECLARE @Sira INT = NEXT VALUE FOR dbo.seq_MakbuzNo;
        SET @MakbuzNo = CONCAT('MKB-', YEAR(GETDATE()), '-', RIGHT(CONCAT('0000', @Sira), 4));

        -- Ödeme eklenince tetikleyici tutarı yeniden toplar ve borcun durumunu değiştirir.
        INSERT INTO dbo.Odemeler (BorcID, Tutar, OdemeYontemi, MakbuzNo, AlanPersonelID)
        VALUES (@BorcID, @Tutar, @OdemeYontemi, @MakbuzNo, @PersonelID);
        SET @OdemeID = SCOPE_IDENTITY();

        SET @KalanBorc = @Kalan - @Tutar;

        IF @DisTran = 0 COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @DisTran = 0 AND XACT_STATE() <> 0
        BEGIN
            ROLLBACK TRANSACTION;
        END
        ELSE IF @DisTran = 1 AND XACT_STATE() = 1
        BEGIN
            ROLLBACK TRANSACTION usp_OdemeAl;
        END;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   8) usp_AylikBorcOlustur  [EKLEME - ÇOK TABLOLU]  Aylık ücret tahakkuku
   Not: Aynı ay için iki kez borç çıkarmamak için önce 'zaten
   var mı' kontrolü yapıyorum (tekrar çalıştırılabilir olması için).
   Okuduğu tablolar: Konaklamalar, Yataklar, Odalar, UcretTarifeleri
   Yazdığı tablo   : Borclar
   Kural: Dönemin 1'inde yurtta olan her öğrenci için, o ay borcu yoksa
   bulunduğu odanın tarifesinden borç açılır. Tekrar çalıştırmak güvenlidir
   (aynı dönem için ikinci borç açmaz).
   Kontrol: 51040 dönem ayın ilk günü olmalı
   Çağrı: DECLARE @n INT; EXEC dbo.usp_AylikBorcOlustur @Donem='20270101', @EklenenSayi=@n OUTPUT;
   ===================================================================== */
-- Her ay için tek çağrı yeterli. INSERT ile SELECT birlikte kullanıldığı için öğrenci öğrenci döngü kurmuyorum.
CREATE OR ALTER PROCEDURE dbo.usp_AylikBorcOlustur
    @Donem        DATE,
    @EklenenSayi  INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    IF @Donem IS NULL OR DAY(@Donem) <> 1
        THROW 51040, N'Borç dönemi ayın ilk günü olmalıdır (örn. 2027-01-01).', 1;

    -- Ayın başında konaklayanları seçiyorum. NOT EXISTS aynı konaklama ve ay için yeniden borç açılmasını önler.
    INSERT INTO dbo.Borclar (KonaklamaID, Donem, Tutar, SonOdemeTarihi)
    SELECT  k.KonaklamaID, @Donem, t.AylikUcret, DATEADD(DAY, 14, @Donem)
    FROM    dbo.Konaklamalar AS k
            INNER JOIN dbo.Yataklar        AS y  ON y.YatakID  = k.YatakID
            INNER JOIN dbo.Odalar          AS od ON od.OdaID   = y.OdaID
            INNER JOIN dbo.UcretTarifeleri AS t  ON t.TarifeID = od.TarifeID
    WHERE   k.GirisTarihi <= @Donem
      AND   (k.CikisTarihi IS NULL OR k.CikisTarihi > @Donem)
      AND   NOT EXISTS (SELECT 1 FROM dbo.Borclar AS b WHERE b.KonaklamaID = k.KonaklamaID AND b.Donem = @Donem);

    -- Etkilenen satır sayısını hemen saklıyorum. T52 aynı ay için önce 13 sonra 0 bekliyor.
    SET @EklenenSayi = @@ROWCOUNT;
END;
GO

/* =====================================================================
   9) usp_IzinOlustur  [EKLEME + KONTROL]  İzin talebi
   Not: Çakışan izinleri ve yurtta kalmayan öğrenciye izin
   verilmesini engelledim; kuralları burada topladım.
   Kontroller: 51050 öğrencinin aktif konaklaması yok | 51051 bitiş <= başlangıç
     51052 geçersiz izin türü | 51053 çakışan izin var | 51054 günlük izin aynı gün olmalı
     51055 izin en fazla 14 gün | 51056 neden boş
   Çağrı:
     DECLARE @izin INT;
     EXEC dbo.usp_IzinOlustur @OgrenciID=8, @IzinTuru='HaftaSonu',
          @BaslangicTarihi='2027-01-08T14:00:00', @BitisTarihi='2027-01-10T20:00:00',
          @Neden=N'Aile ziyareti', @IzinID=@izin OUTPUT;
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_IzinOlustur
    @OgrenciID        INT,
    @IzinTuru         VARCHAR(12),
    @BaslangicTarihi  DATETIME2(0),
    @BitisTarihi      DATETIME2(0),
    @Neden            NVARCHAR(200),
    @IzinID           INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.Konaklamalar WHERE OgrenciID = @OgrenciID AND CikisTarihi IS NULL)
        THROW 51050, N'Öğrencinin aktif konaklaması yok; izin talebi oluşturulamaz.', 1;
    IF @IzinTuru IS NULL OR @IzinTuru NOT IN ('Gunluk', 'HaftaSonu', 'Mazeret', 'Saglik')
        THROW 51052, N'İzin türü Gunluk, HaftaSonu, Mazeret veya Saglik olmalıdır.', 1;
    IF @BaslangicTarihi IS NULL OR @BitisTarihi IS NULL OR @BitisTarihi <= @BaslangicTarihi
        THROW 51051, N'İzin bitiş zamanı başlangıç zamanından sonra olmalıdır.', 1;
    IF ISNULL(LTRIM(RTRIM(@Neden)), N'') = N''
        THROW 51056, N'İzin nedeni boş bırakılamaz.', 1;
    IF @IzinTuru = 'Gunluk' AND CAST(@BaslangicTarihi AS DATE) <> CAST(@BitisTarihi AS DATE)
        THROW 51054, N'Günlük izin aynı gün içinde bitmelidir.', 1;
    IF DATEDIFF(HOUR, @BaslangicTarihi, @BitisTarihi) > 14 * 24
        THROW 51055, N'İzin süresi en fazla 14 gün olabilir.', 1;
    -- İki zaman aralığının kesişmesi için iki başlangıcın da diğer aralığın bitişinden önce olması gerekir.
    IF EXISTS (SELECT 1 FROM dbo.Izinler
               WHERE  OgrenciID = @OgrenciID AND Durum IN ('Beklemede', 'Onaylandi')
                 AND  BaslangicTarihi < @BitisTarihi AND @BaslangicTarihi < BitisTarihi)
        THROW 51053, N'Bu tarih aralığında öğrencinin zaten bekleyen veya onaylı bir izni var.', 1;

    INSERT INTO dbo.Izinler (OgrenciID, IzinTuru, BaslangicTarihi, BitisTarihi, Neden)
    VALUES (@OgrenciID, @IzinTuru, @BaslangicTarihi, @BitisTarihi, @Neden);

    SET @IzinID = SCOPE_IDENTITY();
END;
GO

/* =====================================================================
   10) usp_IzinKararVer  [GÜNCELLEME + KONTROL]  İzin onay / red / iptal
   Not: İzin kararı bir kez verilince geri alınamıyor; yönetici
   hatası olmasın diye bunu bilerek böyle tasarladım.
   Kurallar: Beklemede -> Onaylandi | Reddedildi | Iptal ;  Onaylandi -> Iptal.
             Reddedilmiş veya iptal edilmiş izin tekrar değiştirilemez.
   Kontroller: 51060 izin yok | 51061 durum geçişi geçersiz | 51062 personel yok/pasif | 51063 karar geçersiz
   Çağrı: EXEC dbo.usp_IzinKararVer @IzinID=5, @Karar='Onaylandi', @PersonelID=2;
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_IzinKararVer
    @IzinID      INT,
    @Karar       VARCHAR(12),
    @PersonelID  INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Durum VARCHAR(12);
    SELECT @Durum = Durum FROM dbo.Izinler WHERE IzinID = @IzinID;

    IF @Durum IS NULL
        THROW 51060, N'İzin kaydı bulunamadı.', 1;
    IF @Karar IS NULL OR @Karar NOT IN ('Onaylandi', 'Reddedildi', 'Iptal')
        THROW 51063, N'Karar Onaylandi, Reddedildi veya Iptal olmalıdır.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Personeller WHERE PersonelID = @PersonelID AND AktifMi = 1)
        THROW 51062, N'Kararı veren personel bulunamadı veya aktif değil.', 1;
    -- Onaylanmış izin yalnızca iptal edilebilir. Reddedilmiş veya iptal edilmiş kararı yeniden açmıyorum.
    IF NOT (   (@Durum = 'Beklemede' AND @Karar IN ('Onaylandi', 'Reddedildi', 'Iptal'))
            OR (@Durum = 'Onaylandi' AND @Karar = 'Iptal'))
        THROW 51061, N'Bu izin için istenen durum değişikliği yapılamaz (reddedilmiş/iptal edilmiş izinler değiştirilemez).', 1;

    UPDATE dbo.Izinler
    SET    Durum = @Karar,
           OnaylayanPersonelID = CASE WHEN @Karar = 'Iptal' THEN OnaylayanPersonelID ELSE @PersonelID END
    WHERE  IzinID = @IzinID;
END;
GO

/* =====================================================================
   11) usp_GirisCikisKaydet  [EKLEME + KONTROL]  Kapı hareketi
   Not: Gece çıkışında onaylı izin arıyor; gerçek bir yurt
   kapısındaki görevlinin yaptığı kontrolü kodlamaya çalıştım.
   Kontroller: 51070 aktif konaklama yok | 51071 personel yok/pasif | 51072 hareket türü geçersiz
   Trigger kuralları (52050-52053): art arda aynı hareket olamaz, 23:00-06:00 arası
   çıkış için onaylı izin gerekir.
   Çağrı:
     DECLARE @h INT;
     EXEC dbo.usp_GirisCikisKaydet @OgrenciID=1, @HareketTuru='Cikis', @PersonelID=3, @HareketID=@h OUTPUT;
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_GirisCikisKaydet
    @OgrenciID      INT,
    @HareketTuru    VARCHAR(5),
    @PersonelID     INT,
    @IzinID         INT           = NULL,
    @HareketZamani  DATETIME2(0)  = NULL,
    @Aciklama       NVARCHAR(200) = NULL,
    @HareketID      INT           = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    IF @HareketTuru IS NULL OR @HareketTuru NOT IN ('Giris', 'Cikis')
        THROW 51072, N'Hareket türü Giris veya Cikis olmalıdır.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Konaklamalar WHERE OgrenciID = @OgrenciID AND CikisTarihi IS NULL)
        THROW 51070, N'Öğrencinin aktif konaklaması yok; giriş-çıkış kaydı yapılamaz.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Personeller WHERE PersonelID = @PersonelID AND AktifMi = 1)
        THROW 51071, N'Kaydı yapan personel bulunamadı veya aktif değil.', 1;

    -- Kapı hareketini kaydediyorum. Önceki hareket ve gece izni denetimi tetikleyicide yapılıyor.
    INSERT INTO dbo.GirisCikis (OgrenciID, HareketTuru, HareketZamani, IzinID, KaydedenPersonelID, Aciklama)
    VALUES (@OgrenciID, @HareketTuru, ISNULL(@HareketZamani, SYSDATETIME()), @IzinID, @PersonelID, @Aciklama);

    SET @HareketID = SCOPE_IDENTITY();
END;
GO

/* =====================================================================
   12) usp_YurttanAyril  [EKLEME + GÜNCELLEME - ÇOK TABLOLU]  Yurttan ayrılma
   Not: Oda teslim edilmelidir. Borç kontrolü varsayılan olarak açık,
   @BorcluAyrilabilir=1 ile istisna tanınabilir. Ayrılışta konaklama kapanıyor, ayrılma kaydı yazılıyor
   ve yatak boşalıyor (çok tablolu).
   Yazdığı tablolar: AyrilmaKayitlari; Ogrenciler (mezuniyette pasifleştirir)
   Dolaylı (trigger ile): Konaklamalar.CikisTarihi, Yataklar.Durum = 'Bos', IslemGecmisi
   Kontroller: 51080 aktif konaklama yok | 51081 personel yok/pasif | 51082 neden geçersiz
     51083 tarih hatalı | 51085 oda teslim edilmemiş | 51084 ödenmemiş borç var
   Çağrı:
     DECLARE @a INT;
     EXEC dbo.usp_YurttanAyril @OgrenciID=1, @AyrilmaNedeni='KendiIstegi', @PersonelID=2,
          @OdaTeslimEdildiMi=1, @AyrilmaID=@a OUTPUT;
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_YurttanAyril
    @OgrenciID           INT,
    @AyrilmaNedeni       VARCHAR(15),
    @PersonelID          INT,
    @OdaTeslimEdildiMi   BIT           = 0,
    @AyrilmaTarihi       DATE          = NULL,
    @Aciklama            NVARCHAR(250) = NULL,
    @BorcluAyrilabilir   BIT           = 0,
    @AyrilmaID           INT           = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @DisTran BIT = CASE WHEN @@TRANCOUNT > 0 THEN 1 ELSE 0 END;
    DECLARE @KonID INT, @Giris DATE, @ToplamBorc DECIMAL(12,2), @ToplamOdenen DECIMAL(12,2), @Mesaj NVARCHAR(400);
    SET @AyrilmaTarihi = ISNULL(@AyrilmaTarihi, CAST(GETDATE() AS DATE));

    SELECT @KonID = KonaklamaID, @Giris = GirisTarihi
    FROM   dbo.Konaklamalar
    WHERE  OgrenciID = @OgrenciID AND CikisTarihi IS NULL;
    IF @KonID IS NULL
        THROW 51080, N'Öğrencinin aktif konaklaması yok; ayrılış işlemi yapılamaz.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Personeller WHERE PersonelID = @PersonelID AND AktifMi = 1)
        THROW 51081, N'İşlemi yapan personel bulunamadı veya aktif değil.', 1;
    IF @AyrilmaNedeni IS NULL OR @AyrilmaNedeni NOT IN ('Mezuniyet', 'KendiIstegi', 'Disiplin', 'DonemSonu', 'Diger')
        THROW 51082, N'Ayrılma nedeni Mezuniyet, KendiIstegi, Disiplin, DonemSonu veya Diger olmalıdır.', 1;
    IF @AyrilmaTarihi < @Giris OR @AyrilmaTarihi > CAST(GETDATE() AS DATE)
        THROW 51083, N'Ayrılma tarihi giriş tarihinden önce veya bugünden sonra olamaz.', 1;
    -- Oda teslimi zorunlu. Aşağıdaki borç istisnası oda teslimini devre dışı bırakmaz.
    IF @OdaTeslimEdildiMi IS NULL OR @OdaTeslimEdildiMi = 0
        THROW 51085, N'Oda ve eşyalar teslim alınmadan ayrılış işlemi tamamlanamaz.', 1;

    -- Öğrencinin TÜM dönemlerindeki toplam borç ve toplam ödeme
    -- Borçları ve ödemeleri ayrı topluyorum. Birden fazla taksit borcun tekrar toplanmasına neden olmasın.
    SELECT @ToplamBorc = ISNULL(SUM(b.Tutar), 0)
    FROM   dbo.Borclar AS b INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID
    WHERE  k.OgrenciID = @OgrenciID;
    SELECT @ToplamOdenen = ISNULL(SUM(o.Tutar), 0)
    FROM   dbo.Odemeler AS o
           INNER JOIN dbo.Borclar      AS b ON b.BorcID      = o.BorcID
           INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID
    WHERE  k.OgrenciID = @OgrenciID;

    -- Varsayılan değer 0. İstisna seçilirse ayrılışa izin verilir fakat kalan borç silinmez.
    IF @ToplamBorc - @ToplamOdenen > 0 AND ISNULL(@BorcluAyrilabilir, 0) = 0
    BEGIN
        SET @Mesaj = CONCAT(N'Öğrencinin ödenmemiş ', CONVERT(NVARCHAR(20), @ToplamBorc - @ToplamOdenen),
                            N' TL borcu var. Borç kapatılmadan ayrılış yapılamaz.');
        THROW 51084, @Mesaj, 1;
    END

    BEGIN TRY
        IF @DisTran = 0
        BEGIN
            BEGIN TRANSACTION;
        END
        ELSE
        BEGIN
            SAVE TRANSACTION usp_YurttanAyril;
        END

        -- Bu INSERT'ün trigger'ı konaklamayı kapatır ve yatağı boşaltır
        -- Ayrılma kaydı konaklamayı kapatır. Konaklama güncellemesi de yatağın boşalmasını sağlar.
        INSERT INTO dbo.AyrilmaKayitlari (KonaklamaID, AyrilmaTarihi, AyrilmaNedeni, Aciklama, OdaTeslimEdildiMi, IslemYapanPersonelID)
        VALUES (@KonID, @AyrilmaTarihi, @AyrilmaNedeni, @Aciklama, @OdaTeslimEdildiMi, @PersonelID);
        SET @AyrilmaID = SCOPE_IDENTITY();

        -- Mezun olan öğrenci pasifleştirilir (soft delete); diğerleri tekrar başvurabilir
        IF @AyrilmaNedeni = 'Mezuniyet'
            UPDATE dbo.Ogrenciler SET AktifMi = 0 WHERE OgrenciID = @OgrenciID;

        IF @DisTran = 0 COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @DisTran = 0 AND XACT_STATE() <> 0
        BEGIN
            ROLLBACK TRANSACTION;
        END
        ELSE IF @DisTran = 1 AND XACT_STATE() = 1
        BEGIN
            ROLLBACK TRANSACTION usp_YurttanAyril;
        END;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   13) usp_PersonelEkle  [EKLEME]  Yeni personel
   Not: Personeli eklerken görev atamasını ayrı prosedüre
   bıraktım; bir personelin birden çok görevi olabildiği için (çoktan
   çoğa ilişki).
   Kontroller: 51100 zorunlu alan/biçim | 51101 TC tekrar | 51102 e-posta tekrar
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_PersonelEkle
    @TCKimlikNo  CHAR(11),
    @Ad          NVARCHAR(50),
    @Soyad       NVARCHAR(50),
    @Telefon     VARCHAR(15),
    @Eposta      VARCHAR(100),
    @PersonelID  INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(LTRIM(RTRIM(@Ad)), N'') = N'' OR ISNULL(LTRIM(RTRIM(@Soyad)), N'') = N''
        THROW 51100, N'Ad ve soyad boş bırakılamaz.', 1;
    IF @TCKimlikNo IS NULL OR @TCKimlikNo NOT LIKE '[1-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
        THROW 51100, N'T.C. kimlik numarası 11 haneli olmalı, yalnızca rakam içermeli ve 0 ile başlamamalıdır.', 1;
    IF @Telefon IS NULL OR LEN(@Telefon) NOT BETWEEN 10 AND 15 OR @Telefon LIKE '%[^0-9]%'
        THROW 51100, N'Telefon yalnızca rakamdan oluşmalı ve 10-15 hane olmalıdır.', 1;
    IF @Eposta IS NULL OR @Eposta NOT LIKE '%_@_%._%'
        THROW 51100, N'E-posta adresi geçerli biçimde olmalıdır.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Personeller WHERE TCKimlikNo = @TCKimlikNo)
        THROW 51101, N'Bu T.C. kimlik numarasıyla kayıtlı bir personel zaten var.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Personeller WHERE Eposta = @Eposta)
        THROW 51102, N'Bu e-posta adresiyle kayıtlı bir personel zaten var.', 1;

    -- Yeni personelin kimliği sonradan yapılacak görev atamasında kullanılabilir.
    INSERT INTO dbo.Personeller (TCKimlikNo, Ad, Soyad, Telefon, Eposta)
    VALUES (@TCKimlikNo, @Ad, @Soyad, @Telefon, @Eposta);

    SET @PersonelID = SCOPE_IDENTITY();
END;
GO

/* =====================================================================
   14) usp_PersonelGorevAta  [EKLEME + KONTROL]  Personele görev atama
   Not: Personel-görev çoktan çoğa tablosuna kayıt ekliyor; aynı
   görevi iki kez atamayı engelliyor.
   Kontroller: 51091 personel yok/pasif | 51092 görev yok | 51093 bina yok
     51094 vardiya geçersiz | 51090 aynı atama zaten devam ediyor
   Çağrı: EXEC dbo.usp_PersonelGorevAta @PersonelID=3, @GorevID=4, @BinaID=2, @Vardiya='Gunduz';
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_PersonelGorevAta
    @PersonelID       INT,
    @GorevID          INT,
    @BinaID           INT,
    @Vardiya          VARCHAR(10),
    @BaslangicTarihi  DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @BaslangicTarihi = ISNULL(@BaslangicTarihi, CAST(GETDATE() AS DATE));

    IF NOT EXISTS (SELECT 1 FROM dbo.Personeller WHERE PersonelID = @PersonelID AND AktifMi = 1)
        THROW 51091, N'Personel bulunamadı veya aktif değil.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Gorevler WHERE GorevID = @GorevID)
        THROW 51092, N'Görev bulunamadı.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Binalar WHERE BinaID = @BinaID)
        THROW 51093, N'Bina bulunamadı.', 1;
    IF @Vardiya IS NULL OR @Vardiya NOT IN ('Gunduz', 'Aksam', 'Gece')
        THROW 51094, N'Vardiya Gunduz, Aksam veya Gece olmalıdır.', 1;
    -- Aynı kişinin aynı bina ve vardiyadaki bu görevi sürüyorsa ikinci açık atamayı engelliyorum.
    IF EXISTS (SELECT 1 FROM dbo.PersonelGorevleri
               WHERE PersonelID = @PersonelID AND GorevID = @GorevID AND BinaID = @BinaID
                 AND Vardiya = @Vardiya AND BitisTarihi IS NULL)
        THROW 51090, N'Personelin bu görev, bina ve vardiyada devam eden bir ataması zaten var.', 1;

    INSERT INTO dbo.PersonelGorevleri (PersonelID, GorevID, BinaID, Vardiya, BaslangicTarihi)
    VALUES (@PersonelID, @GorevID, @BinaID, @Vardiya, @BaslangicTarihi);
END;
GO

/* =====================================================================
   15) usp_PersonelPasifle  [GÜNCELLEME - ÇOK TABLOLU]  Personelin işten ayrılması
   Not: Personel de silinmiyor, pasifleşiyor; geçmişte işlem
   yaptığı kayıtlar bozulmasın diye.
   Yazdığı tablolar: Personeller (AktifMi=0) + PersonelGorevleri (devam eden görevlerin BitisTarihi)
   Kontroller: 51110 personel yok | 51111 zaten pasif
   Çağrı: EXEC dbo.usp_PersonelPasifle @PersonelID = 5;
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_PersonelPasifle
    @PersonelID INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @DisTran BIT = CASE WHEN @@TRANCOUNT > 0 THEN 1 ELSE 0 END;
    DECLARE @Aktif BIT;
    SELECT @Aktif = AktifMi FROM dbo.Personeller WHERE PersonelID = @PersonelID;

    IF @Aktif IS NULL
        THROW 51110, N'Personel bulunamadı.', 1;
    IF @Aktif = 0
        THROW 51111, N'Personel zaten pasif durumda.', 1;

    BEGIN TRY
        -- Çalışanın kaydı ve açık görevleri aynı işlemde kapanmalı. Bir adım hata verirse diğerini de geri alıyorum.
        IF @DisTran = 0
        BEGIN
            BEGIN TRANSACTION;
        END
        ELSE
        BEGIN
            SAVE TRANSACTION usp_PersonelPasifle;
        END

        UPDATE dbo.PersonelGorevleri
        SET    BitisTarihi = CASE WHEN CAST(GETDATE() AS DATE) < BaslangicTarihi THEN BaslangicTarihi ELSE CAST(GETDATE() AS DATE) END
        WHERE  PersonelID = @PersonelID AND BitisTarihi IS NULL;

        UPDATE dbo.Personeller SET AktifMi = 0 WHERE PersonelID = @PersonelID;

        IF @DisTran = 0 COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @DisTran = 0 AND XACT_STATE() <> 0
        BEGIN
            ROLLBACK TRANSACTION;
        END
        ELSE IF @DisTran = 1 AND XACT_STATE() = 1
        BEGIN
            ROLLBACK TRANSACTION usp_PersonelPasifle;
        END;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   16) usp_BosYataklariListele  [RAPORLAMA]  Yerleştirmeye uygun boş yataklar
   Not: Rapor amaçlı yazdım; arayüzde yerleştirme yaparken boş
   yatakları cinsiyete uygun binadan seçebilmek için.
   @BinaTuru ('K' veya 'E') ve @BinaID isteğe bağlı filtredir.
   Kontrol: 51120 geçersiz bina türü
   Çağrı: EXEC dbo.usp_BosYataklariListele @BinaTuru = 'E';
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_BosYataklariListele
    @BinaTuru  CHAR(1) = NULL,
    @BinaID    INT     = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @BinaTuru IS NOT NULL AND @BinaTuru NOT IN ('K', 'E')
        THROW 51120, N'Bina türü K (kız) veya E (erkek) olmalıdır.', 1;

    -- İsteğe bağlı filtreler boşsa tüm uygun yataklar, doluysa seçilen bina veya tür listelenir.
    SELECT  y.YatakID, b.BinaID, b.BinaAdi, b.BinaTuru, od.OdaNo, y.YatakNo,
            t.TarifeAdi, t.AylikUcret
    FROM    dbo.Yataklar AS y
            INNER JOIN dbo.Odalar          AS od ON od.OdaID   = y.OdaID
            INNER JOIN dbo.Binalar         AS b  ON b.BinaID   = od.BinaID
            INNER JOIN dbo.UcretTarifeleri AS t  ON t.TarifeID = od.TarifeID
    WHERE   y.Durum = 'Bos'
      AND   od.AktifMi = 1 AND b.AktifMi = 1
      AND   (@BinaTuru IS NULL OR b.BinaTuru = @BinaTuru)
      AND   (@BinaID   IS NULL OR b.BinaID   = @BinaID)
    ORDER BY b.BinaAdi, od.OdaNo, y.YatakNo;
END;
GO

/* =====================================================================
   17) usp_OgrenciBorcRaporu  [RAPORLAMA]  Öğrenci borç bakiyesi
   Not: Muhasebe tarafı 'kimin ne kadar borcu var' diye soracağı
   için tek çağrıda cevap veren bir rapor prosedürü yazdım.
   @OgrenciID verilirse o öğrencinin dönem dönem borç dökümü, verilmezse
   tüm borçluların özeti döner.  @SadeceBorclular = 1: yalnızca kalan borcu olanlar.
   Kontrol: 51130 öğrenci yok
   Çağrı: EXEC dbo.usp_OgrenciBorcRaporu;                 -- tüm borçlular
          EXEC dbo.usp_OgrenciBorcRaporu @OgrenciID = 16; -- Oğuz'un dökümü
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_OgrenciBorcRaporu
    @OgrenciID        INT = NULL,
    @SadeceBorclular  BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    IF @OgrenciID IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Ogrenciler WHERE OgrenciID = @OgrenciID)
        THROW 51130, N'Öğrenci bulunamadı.', 1;

    -- Öğrenci seçiliyse dönem ayrıntısı, seçili değilse kişi başına toplam borç raporu döner.
    IF @OgrenciID IS NOT NULL
    BEGIN
        -- Dönem dönem döküm
        SELECT  b.BorcID, b.Donem, b.Tutar,
                ISNULL(od.Odenen, 0)            AS Odenen,
                b.Tutar - ISNULL(od.Odenen, 0)  AS Kalan,
                b.SonOdemeTarihi, b.Durum
        FROM    dbo.Borclar AS b
                INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID
                LEFT  JOIN (SELECT BorcID, SUM(Tutar) AS Odenen FROM dbo.Odemeler GROUP BY BorcID) AS od ON od.BorcID = b.BorcID
        WHERE   k.OgrenciID = @OgrenciID
        ORDER BY b.Donem;
    END
    ELSE
    BEGIN
        -- Öğrenci bazında özet
        SELECT  o.OgrenciID, CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad,
                SUM(b.Tutar)                              AS ToplamBorc,
                SUM(ISNULL(od.Odenen, 0))                 AS ToplamOdenen,
                SUM(b.Tutar) - SUM(ISNULL(od.Odenen, 0))  AS KalanBorc
        FROM    dbo.Ogrenciler AS o
                INNER JOIN dbo.Konaklamalar AS k ON k.OgrenciID   = o.OgrenciID
                INNER JOIN dbo.Borclar      AS b ON b.KonaklamaID = k.KonaklamaID
                LEFT  JOIN (SELECT BorcID, SUM(Tutar) AS Odenen FROM dbo.Odemeler GROUP BY BorcID) AS od ON od.BorcID = b.BorcID
        GROUP BY o.OgrenciID, o.Ad, o.Soyad
        HAVING  @SadeceBorclular = 0 OR SUM(b.Tutar) - SUM(ISNULL(od.Odenen, 0)) > 0
        ORDER BY KalanBorc DESC, AdSoyad;
    END
END;
GO

/* =====================================================================
   18) usp_OgrenciKonaklamaGecmisi  [RAPORLAMA]  Öğrencinin yurt geçmişi
   Not: Bir öğrencinin tüm yatak geçmişini görmek için; oda
   değişikliklerini kronolojik izlemek amacıyla.
   Her konaklama dönemi: bina, oda, yatak, giriş/çıkış, kalış günü, ayrılma nedeni.
   Kontrol: 51131 öğrenci yok
   Çağrı: EXEC dbo.usp_OgrenciKonaklamaGecmisi @OgrenciID = 13;
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_OgrenciKonaklamaGecmisi
    @OgrenciID INT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.Ogrenciler WHERE OgrenciID = @OgrenciID)
        THROW 51131, N'Öğrenci bulunamadı.', 1;

    -- Çıkış yoksa bugüne kadarki kalış süresini hesaplıyorum. Kapanan kayıtta gerçek çıkışı kullanıyorum.
    SELECT  k.KonaklamaID, b.BinaAdi, od.OdaNo, y.YatakNo, k.GirisTarihi, k.CikisTarihi,
            DATEDIFF(DAY, k.GirisTarihi, ISNULL(k.CikisTarihi, CAST(GETDATE() AS DATE))) AS KalisGunu,
            CASE WHEN k.CikisTarihi IS NULL THEN N'Aktif' ELSE N'Tamamlandı' END AS Durum,
            a.AyrilmaNedeni,
            CASE WHEN d.DegisiklikID IS NOT NULL THEN N'Oda değişikliği ile kapandı' ELSE k.Aciklama END AS Not1
    FROM    dbo.Konaklamalar AS k
            INNER JOIN dbo.Yataklar AS y  ON y.YatakID = k.YatakID
            INNER JOIN dbo.Odalar   AS od ON od.OdaID  = y.OdaID
            INNER JOIN dbo.Binalar  AS b  ON b.BinaID  = od.BinaID
            LEFT  JOIN dbo.AyrilmaKayitlari  AS a ON a.KonaklamaID      = k.KonaklamaID
            LEFT  JOIN dbo.OdaDegisiklikleri AS d ON d.EskiKonaklamaID  = k.KonaklamaID
    WHERE   k.OgrenciID = @OgrenciID
    ORDER BY k.GirisTarihi, k.KonaklamaID;
END;
GO

/* =====================================================================
   19) usp_OdemeSil  [SİLME + KONTROL]  Hatalı girilen ödemeyi iptal etme
   Not: Yanlış girilen ödemeyi geri almak için yazdım. Borç
   durumunu ben elle düzeltmiyorum; trigger yeniden hesaplıyor.
   Ödeme kaydı silinir; trigger borç durumunu yeniden hesaplar ve silmeyi
   IslemGecmisi'ne yazar. (Muhasebe düzeltmesi için.)
   Kontroller: 51036 ödeme yok | 51037 sebep boş
   Çağrı: EXEC dbo.usp_OdemeSil @OdemeID = 45, @Sebep = N'Yanlış borca girildi';
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_OdemeSil
    @OdemeID  INT,
    @Sebep    NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.Odemeler WHERE OdemeID = @OdemeID)
        THROW 51036, N'Ödeme kaydı bulunamadı.', 1;
    IF ISNULL(LTRIM(RTRIM(@Sebep)), N'') = N''
        THROW 51037, N'Ödeme silme sebebi boş bırakılamaz.', 1;

    -- Silme gerekçesi boş olamaz. Tutar silindikten sonra borç durumu tetikleyicide yeniden hesaplanır.
    DELETE FROM dbo.Odemeler WHERE OdemeID = @OdemeID;
END;
GO

/* =====================================================================
   20) usp_YatakBakimDurumu  [GÜNCELLEME + KONTROL]  Yatağı bakıma alma / bakımdan çıkarma
   Not: Bakım işleminden önce yatağın dolu olup olmadığını kontrol ediyorum.
   @Bakimda = 1: yatak Bakimda olur (dolu yatak bakıma alınamaz)
   @Bakimda = 0: yatak Bos olur (yalnızca Bakimda olan yatak için)
   Kontroller: 51140 yatak yok | 51141 dolu yatak bakıma alınamaz | 51142 yatak bakımda değil
   Çağrı: EXEC dbo.usp_YatakBakimDurumu @YatakID = 24, @Bakimda = 1;
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_YatakBakimDurumu
    @YatakID  INT,
    @Bakimda  BIT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Durum VARCHAR(10);
    SELECT @Durum = Durum FROM dbo.Yataklar WHERE YatakID = @YatakID;

    IF @Durum IS NULL
        THROW 51140, N'Yatak bulunamadı.', 1;
    IF @Bakimda = 1 AND @Durum = 'Dolu'
        THROW 51141, N'Dolu yatak bakıma alınamaz; önce öğrenci başka yatağa taşınmalıdır.', 1;
    IF @Bakimda = 0 AND @Durum <> 'Bakimda'
        THROW 51142, N'Yatak zaten bakımda değil.', 1;

    -- Dolu yatağı bakım için boş gösteremem. Kontrollerden sonra yalnızca bakım durumunu değiştiriyorum.
    UPDATE dbo.Yataklar SET Durum = CASE WHEN @Bakimda = 1 THEN 'Bakimda' ELSE 'Bos' END WHERE YatakID = @YatakID;
END;
GO

PRINT N'05_StoredProcedures.sql: 20 stored procedure oluşturuldu.';
GO
