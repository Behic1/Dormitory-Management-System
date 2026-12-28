/* =====================================================================
   DOSYA      : 06_Triggers.sql
   PROJE      : Yurt Yönetim Sistemi
   AMAÇ       : Veri bütünlüğünü, iş kurallarını, otomatik güncellemeleri ve
                işlem geçmişini veritabanı düzeyinde garanti eden 12 trigger.
   ÇALIŞTIRMA : 02_Tablolar.sql ve 03_OrnekVeriler.sql'den SONRA, 05'ten sonra.
                (Örnek veri trigger'lardan önce yüklenir; böylece başlangıç
                verisi trigger kurallarına takılmadan eklenmiş olur.)
                Dosya tekrar çalıştırılabilir (CREATE OR ALTER).

   ÇOK SATIRLI İŞLEM (en kritik nokta):
     Tek bir UPDATE 50 satırı birden değiştirebilir. Trigger'a yalnızca bir
     kez girilir ve "inserted" (yeni değerler) ile "deleted" (eski değerler)
     sanal tabloları TÜM etkilenen satırları taşır. Bu yüzden tüm kontroller
     "tek satır" varsayımıyla değil, EXISTS / JOIN ile kümeye göre yazıldı.

   HATA VE TRANSACTION DAVRANIŞI:
     Kural ihlalinde  "IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION; THROW 52xxx, ..."
     uygulanır: ihlalli işlem ve içinde bulunduğu tüm transaction geri alınır,
     çağırana anlaşılır hata iletilir. (Trigger içinde başlayan ROLLBACK, dış
     transaction'ı da sonlandırır; bunun sonucu 07_Transactions.sql'de gösterilmiştir.)

   Ödeme değişikliklerinde borç durumunu, konaklama değişikliklerinde
   yatak durumunu ilgili trigger günceller.

   HATA KODLARI (THROW numaraları):
     52001-52006 Konaklamalar INSERT       52010-52013 Konaklamalar UPDATE
     52020       Odemeler (fazla ödeme)    52030-52032 Ogrenciler
     52040-52042 Izinler                   52050-52053 GirisCikis
     52060-52062 AyrilmaKayitlari          52070-52071 OdaDegisiklikleri
     52080-52083 Yataklar                  52090-52091 Odalar
     52100       Konaklamalar DELETE

   TRIGGER LİSTESİ
     1  trg_Konaklamalar_Ekle           Konaklamalar   AFTER INSERT
     2  trg_Konaklamalar_Guncelle       Konaklamalar   AFTER UPDATE
     3  trg_Konaklamalar_SilmeEngelle   Konaklamalar   AFTER DELETE
     4  trg_Odemeler_BorcDurumu         Odemeler       AFTER INSERT, UPDATE, DELETE
     5  trg_Ogrenciler_SilmeEngelle     Ogrenciler     INSTEAD OF DELETE
     6  trg_Ogrenciler_Guncelle         Ogrenciler     AFTER UPDATE
     7  trg_Izinler_Kontrol             Izinler        AFTER INSERT, UPDATE
     8  trg_GirisCikis_Kontrol          GirisCikis     AFTER INSERT
     9  trg_AyrilmaKayitlari_Ekle       AyrilmaKayitlari AFTER INSERT
    10  trg_OdaDegisiklikleri_Kontrol   OdaDegisiklikleri AFTER INSERT
    11  trg_Yataklar_Kontrol            Yataklar       AFTER INSERT, UPDATE
    12  trg_Odalar_Guncelle             Odalar         AFTER UPDATE
   ===================================================================== */

USE YurtYonetimDB;
GO
-- Bağlantı ayarlarını filtreli indekslerle uyumlu tutuyorum.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ARITHABORT ON;
GO

/* =====================================================================
   1) trg_Konaklamalar_Ekle  - Konaklamalar AFTER INSERT
   Not: Yeni konaklamada yatağı otomatik 'Dolu' yapıyor ve
   kuralları (cinsiyet-bina, bakım) son kez kontrol ediyor; prosedür
   atlansa bile veri bozulmasın diye.
   KURAL    : Yerleştirme kurallarını uygular ve yatağı "Dolu" yapar.
   REDDEDER : 52001 pasif öğrenci | 52002 bakımdaki yatak / kapalı oda-bina
              52003 cinsiyet-bina uyumsuz | 52004 oda kapasitesi aşımı
              52005 aynı yatakta tarih çakışması | 52006 öğrencide tarih çakışması
   OTOMATİK : Aktif (CikisTarihi boş) kayıtlar için Yataklar.Durum = 'Dolu';
              IslemGecmisi'ne INSERT kaydı.
   TEST     : 08_Testler.sql T14, T24, T25, T26, T27
   ===================================================================== */
-- AFTER INSERT ekleme yapıldıktan sonra aynı işlem içinde çalışır. Kural bozulursa ekleme geri alınabilir.
CREATE OR ALTER TRIGGER dbo.trg_Konaklamalar_Ekle
ON dbo.Konaklamalar
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- 52001: Pasif öğrenciye aktif konaklama açılamaz
    -- inserted tek bir kayıt olmak zorunda değil. EXISTS toplu eklemede de ihlali bulur.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Ogrenciler AS o ON o.OgrenciID = i.OgrenciID
               WHERE i.CikisTarihi IS NULL AND o.AktifMi = 0)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52001, N'Pasif durumdaki öğrenci için aktif konaklama açılamaz.', 1;
    END

    -- 52002: Bakımdaki yatak veya kapalı oda/bina
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Yataklar AS y ON y.YatakID = i.YatakID
               INNER JOIN dbo.Odalar   AS od ON od.OdaID = y.OdaID
               INNER JOIN dbo.Binalar  AS b ON b.BinaID  = od.BinaID
               WHERE i.CikisTarihi IS NULL
                 AND (y.Durum = 'Bakimda' OR od.AktifMi = 0 OR b.AktifMi = 0))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52002, N'Yatak bakımda veya oda/bina kullanıma kapalı olduğu için yerleştirme yapılamaz.', 1;
    END

    -- 52003: Cinsiyet ile bina türü uyuşmalı
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Ogrenciler AS o  ON o.OgrenciID = i.OgrenciID
               INNER JOIN dbo.Yataklar   AS y  ON y.YatakID   = i.YatakID
               INNER JOIN dbo.Odalar     AS od ON od.OdaID    = y.OdaID
               INNER JOIN dbo.Binalar    AS b  ON b.BinaID    = od.BinaID
               WHERE o.Cinsiyet <> b.BinaTuru)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52003, N'Öğrencinin cinsiyeti ile bina türü uyuşmuyor.', 1;
    END

    -- 52004: Oda kapasitesi aşılamaz (insert sonrası aktif sayısı kapasiteyi geçiyorsa)
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Yataklar AS y  ON y.YatakID = i.YatakID
               INNER JOIN dbo.Odalar   AS od ON od.OdaID  = y.OdaID
               WHERE i.CikisTarihi IS NULL
                 AND (SELECT COUNT(*)
                      FROM dbo.Konaklamalar AS k2
                      INNER JOIN dbo.Yataklar AS y2 ON y2.YatakID = k2.YatakID
                      WHERE y2.OdaID = y.OdaID AND k2.CikisTarihi IS NULL) > od.Kapasite)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52004, N'Oda kapasitesi aşılamaz.', 1;
    END

    -- 52005: Aynı yatak aynı tarih aralığında iki öğrenciye verilemez
    -- İki tarih aralığı kesişiyorsa yatak dolu sayılır. Biri bittiği gün diğeri başlayabilir.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Konaklamalar AS k ON k.YatakID = i.YatakID AND k.KonaklamaID <> i.KonaklamaID
               WHERE k.GirisTarihi < ISNULL(i.CikisTarihi, '99991231')
                 AND i.GirisTarihi < ISNULL(k.CikisTarihi, '99991231'))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52005, N'Bu yatak, belirtilen tarih aralığında başka bir öğrenciye ait.', 1;
    END

    -- 52006: Aynı öğrenci aynı anda iki yerde kalamaz
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Konaklamalar AS k ON k.OgrenciID = i.OgrenciID AND k.KonaklamaID <> i.KonaklamaID
               WHERE k.GirisTarihi < ISNULL(i.CikisTarihi, '99991231')
                 AND i.GirisTarihi < ISNULL(k.CikisTarihi, '99991231'))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52006, N'Öğrencinin bu tarih aralığında başka bir konaklaması var.', 1;
    END

    -- Otomatik güncelleme: aktif konaklamanın yatağı "Dolu" olur
    -- Yeni konaklamanın YatakID değerinden hangi yatağın dolduğunu buluyorum.
    UPDATE y
    SET    y.Durum = 'Dolu'
    FROM   dbo.Yataklar AS y
           INNER JOIN inserted AS i ON i.YatakID = y.YatakID
    WHERE  i.CikisTarihi IS NULL;

    -- İşlem geçmişi
    INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, YeniDeger)
    SELECT N'Konaklamalar', i.KonaklamaID, 'INSERT', N'Yeni konaklama kaydı',
           CONCAT(N'OgrenciID=', i.OgrenciID, N'; YatakID=', i.YatakID,
                  N'; Giris=', CONVERT(NVARCHAR(10), i.GirisTarihi, 23),
                  N'; Cikis=', ISNULL(CONVERT(NVARCHAR(10), i.CikisTarihi, 23), N'-'))
    FROM   inserted AS i;
END;
GO

/* =====================================================================
   2) trg_Konaklamalar_Guncelle  - Konaklamalar AFTER UPDATE
   Not: Konaklamanın yatak/öğrenci/giriş tarihi sonradan
   değiştirilemesin diye (oda değişikliği için doğru yol prosedür).
   Çıkış tarihi girilince yatağı boşaltıyor.
   KURAL    : Konaklama tarihçesi korunur: öğrenci/yatak/giriş tarihi değiştirilemez
              (yatak değişimi için oda değişikliği prosedürü kullanılır); kapanmış
              konaklama yeniden açılamaz ve çıkış tarihi değiştirilemez.
   REDDEDER : 52010 kimlik alanı değişikliği | 52012 kapanmış kaydı yeniden açma
              52013 kapanmış kaydın çıkış tarihini değiştirme
   OTOMATİK : Konaklama kapanınca (CikisTarihi dolunca) yatak 'Bos' olur
              (bakımdaki yatağın durumu korunur); IslemGecmisi'ne UPDATE kaydı.
   TEST     : 08_Testler.sql T28, T29, T31, T74
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Konaklamalar_Guncelle
ON dbo.Konaklamalar
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- UPDATE sırasında deleted eski satırı, inserted yeni satırı verir. Aynı KonaklamaID üzerinden karşılaştırıyorum.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN deleted AS d ON d.KonaklamaID = i.KonaklamaID
               WHERE i.OgrenciID <> d.OgrenciID OR i.YatakID <> d.YatakID OR i.GirisTarihi <> d.GirisTarihi)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52010, N'Konaklamanın öğrenci, yatak veya giriş tarihi değiştirilemez. Yatak değişikliği için oda değişikliği işlemi kullanılmalıdır.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN deleted AS d ON d.KonaklamaID = i.KonaklamaID
               WHERE d.CikisTarihi IS NOT NULL AND i.CikisTarihi IS NULL)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52012, N'Kapanmış bir konaklama yeniden açılamaz; yeni konaklama kaydı oluşturulmalıdır.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN deleted AS d ON d.KonaklamaID = i.KonaklamaID
               WHERE d.CikisTarihi IS NOT NULL AND i.CikisTarihi <> d.CikisTarihi)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52013, N'Kapanmış konaklamanın çıkış tarihi değiştirilemez.', 1;
    END

    -- Otomatik güncelleme: kapanan konaklamanın yatağını boşalt
    -- Sadece açıkken kapanan konaklamayı dikkate alıyorum. Açıklama değişmesi yatağı boşaltmamalı.
    UPDATE y
    SET    y.Durum = 'Bos'
    FROM   dbo.Yataklar AS y
           INNER JOIN inserted AS i ON i.YatakID = y.YatakID
           INNER JOIN deleted  AS d ON d.KonaklamaID = i.KonaklamaID
    WHERE  d.CikisTarihi IS NULL AND i.CikisTarihi IS NOT NULL AND y.Durum = 'Dolu';

    -- İşlem geçmişi (yalnızca çıkış tarihi veya açıklama değiştiyse)
    INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger, YeniDeger)
    SELECT N'Konaklamalar', i.KonaklamaID, 'UPDATE',
           CASE WHEN d.CikisTarihi IS NULL AND i.CikisTarihi IS NOT NULL
                THEN N'Konaklama kapatıldı' ELSE N'Konaklama güncellendi' END,
           CONCAT(N'Cikis=', ISNULL(CONVERT(NVARCHAR(10), d.CikisTarihi, 23), N'-'), N'; Aciklama=', ISNULL(d.Aciklama, N'-')),
           CONCAT(N'Cikis=', ISNULL(CONVERT(NVARCHAR(10), i.CikisTarihi, 23), N'-'), N'; Aciklama=', ISNULL(i.Aciklama, N'-'))
    FROM   inserted AS i
           INNER JOIN deleted AS d ON d.KonaklamaID = i.KonaklamaID
    WHERE  ISNULL(i.CikisTarihi, '19000101') <> ISNULL(d.CikisTarihi, '19000101')
       OR  ISNULL(i.Aciklama, N'') <> ISNULL(d.Aciklama, N'');
END;
GO

/* =====================================================================
   3) trg_Konaklamalar_SilmeEngelle  - Konaklamalar AFTER DELETE
   Not: Konaklama geçmişi silinemesin; DELETE olursa hata verip
   transaction'ı geri alıyor.
   KURAL    : Konaklama geçmişi (tarihçe) fiziksel olarak SİLİNEMEZ.
   REDDEDER : 52100 her silme girişimini
   TEST     : 08_Testler.sql T30
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Konaklamalar_SilmeEngelle
ON dbo.Konaklamalar
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Silmek yerine çıkış tarihini doldurmak gerekiyor. Aksi durumda konaklama geçmişi kaybolur.
    IF EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52100, N'Konaklama kayıtları silinemez; geçmiş korunmalıdır. Ayrılış için usp_YurttanAyril kullanılmalıdır.', 1;
    END
END;
GO

/* =====================================================================
   4) trg_Odemeler_BorcDurumu  - Odemeler AFTER INSERT, UPDATE, DELETE
   Not: Ödeme eklenince/silinince/değişince borcun durumunu
   (Ödenmedi/Kısmi/Ödendi) otomatik hesaplıyor. INSERT, UPDATE ve
   DELETE'in üçünü de dinleyen tek trigger bu.
   KURAL    : Bir borca yapılan toplam ödeme borç tutarını aşamaz.
   REDDEDER : 52020 fazla ödeme
   OTOMATİK : Etkilenen borçların Durum alanını yeniden hesaplar:
              toplam ödeme = 0 -> Odenmedi | < tutar -> Kismi | = tutar -> Odendi
              Ödeme eklenirken, değiştirilirken VE silinirken çalışır.
              IslemGecmisi'ne INSERT / UPDATE / DELETE kaydı.
   TEST     : 08_Testler.sql T40, T47, T48, T49
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Odemeler_BorcDurumu
ON dbo.Odemeler
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Etkilenen borçlar: eklenen/yeni değerler + silinen/eski değerler
    -- Ödeme başka borca taşınırsa hem eski hem yeni borcun bakiyesi değişir. UNION aynı numarayı iki kez almaz.
    DECLARE @Etkilenen TABLE (BorcID INT PRIMARY KEY);
    INSERT INTO @Etkilenen (BorcID)
    SELECT BorcID FROM inserted
    UNION
    SELECT BorcID FROM deleted;

    -- 52020: Fazla ödeme kontrolü
    -- Son ödemeyi tek başına kontrol etmek yetmez. Önceki taksitlerle toplamı borcu geçmemeli.
    IF EXISTS (SELECT 1
               FROM   dbo.Borclar AS b
                      INNER JOIN @Etkilenen AS e ON e.BorcID = b.BorcID
               WHERE  (SELECT ISNULL(SUM(o.Tutar), 0) FROM dbo.Odemeler AS o WHERE o.BorcID = b.BorcID) > b.Tutar)
    BEGIN
        -- Bu tam geri alma aynı işlemde daha önce yapılan değişiklikleri de iptal eder. Örnek 07 dosyasının 4. senaryosunda.
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52020, N'Toplam ödeme, borç tutarını aşamaz.', 1;
    END

    -- Otomatik güncelleme: borç durumunu yeniden hesapla
    -- Son ödeme silinince toplam NULL olabilir. ISNULL bunu sıfıra çevirir ve borç tekrar ödenmemiş olur.
    UPDATE b
    SET    b.Durum = CASE WHEN ISNULL(t.Toplam, 0) = 0       THEN 'Odenmedi'
                          WHEN ISNULL(t.Toplam, 0) < b.Tutar THEN 'Kismi'
                          ELSE 'Odendi' END
    FROM   dbo.Borclar AS b
           INNER JOIN @Etkilenen AS e ON e.BorcID = b.BorcID
           OUTER APPLY (SELECT SUM(o.Tutar) AS Toplam FROM dbo.Odemeler AS o WHERE o.BorcID = b.BorcID) AS t;

    -- İşlem geçmişi: olay türünü inserted/deleted doluluğundan anla
    -- Eklemede yeni, silmede eski satırlar vardır. Güncellemede iki tabloyu birlikte kullanıyorum.
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, YeniDeger)
        SELECT N'Odemeler', i.OdemeID, 'INSERT', N'Ödeme alındı',
               CONCAT(N'BorcID=', i.BorcID, N'; Tutar=', CONVERT(NVARCHAR(20), i.Tutar), N'; Makbuz=', i.MakbuzNo)
        FROM   inserted AS i;
    END
    ELSE IF EXISTS (SELECT 1 FROM deleted) AND NOT EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger)
        SELECT N'Odemeler', d.OdemeID, 'DELETE', N'Ödeme kaydı silindi',
               CONCAT(N'BorcID=', d.BorcID, N'; Tutar=', CONVERT(NVARCHAR(20), d.Tutar), N'; Makbuz=', d.MakbuzNo)
        FROM   deleted AS d;
    END
    ELSE
    BEGIN
        INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger, YeniDeger)
        SELECT N'Odemeler', i.OdemeID, 'UPDATE', N'Ödeme kaydı değiştirildi',
               CONCAT(N'BorcID=', d.BorcID, N'; Tutar=', CONVERT(NVARCHAR(20), d.Tutar)),
               CONCAT(N'BorcID=', i.BorcID, N'; Tutar=', CONVERT(NVARCHAR(20), i.Tutar))
        FROM   inserted AS i
               INNER JOIN deleted AS d ON d.OdemeID = i.OdemeID;
    END
END;
GO

/* =====================================================================
   5) trg_Ogrenciler_SilmeEngelle  - Ogrenciler INSTEAD OF DELETE
   Not: INSTEAD OF DELETE ile öğrenci silmeyi pasifleştirmeye
   çevirdim; yurtta kalan öğrenci ise silme tamamen reddediliyor.
   KURAL    : Öğrenci kaydı fiziksel silinmez; "pasifleştirilir" (soft delete).
              Yurtta kalan öğrenci hiç silinemez/pasifleştirilemez.
   REDDEDER : 52030 aktif konaklaması olan öğrenciyi silme
   OTOMATİK : DELETE isteği yerine AktifMi = 0 yapılır; IslemGecmisi'ne DELETE kaydı.
              (INSTEAD OF: DELETE komutu hiç çalışmaz, yerine bu kod çalışır.)
   TEST     : 08_Testler.sql T10, T11
   ===================================================================== */
-- INSTEAD OF DELETE asıl silme komutunun yerine çalışır. Öğrencinin eski kayıtlarla bağı korunur.
CREATE OR ALTER TRIGGER dbo.trg_Ogrenciler_SilmeEngelle
ON dbo.Ogrenciler
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM deleted AS d
               INNER JOIN dbo.Konaklamalar AS k ON k.OgrenciID = d.OgrenciID AND k.CikisTarihi IS NULL)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52030, N'Yurtta kalan öğrenci silinemez. Önce yurttan ayrılış işlemi yapılmalıdır.', 1;
    END

    -- Silinmesi istenen öğrencileri deleted içinden bulup sadece aktiflik bilgisini değiştiriyorum.
    UPDATE o
    SET    o.AktifMi = 0
    FROM   dbo.Ogrenciler AS o
           INNER JOIN deleted AS d ON d.OgrenciID = o.OgrenciID
    WHERE  o.AktifMi = 1;

    INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger)
    SELECT N'Ogrenciler', d.OgrenciID, 'DELETE', N'DELETE isteği fiziksel silme yerine pasifleştirmeye çevrildi',
           CONCAT(d.Ad, N' ', d.Soyad, N' (', d.OgrenciNo, N')')
    FROM   deleted AS d;
END;
GO

/* =====================================================================
   6) trg_Ogrenciler_Guncelle  - Ogrenciler AFTER UPDATE
   Not: Öğrenci bilgisi değişince eski/yeni değeri işlem
   geçmişine yazıyor (denetim izi).
   KURAL    : Yurtta kalan öğrencinin cinsiyeti değiştirilemez ve öğrenci
              pasifleştirilemez.
   REDDEDER : 52031 cinsiyet değişikliği | 52032 aktif konaklamalı öğrenciyi pasifleştirme
   OTOMATİK : Önemli alanlar değişince IslemGecmisi'ne UPDATE kaydı (eski/yeni değerler).
   TEST     : 08_Testler.sql T07, T12, T13
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Ogrenciler_Guncelle
ON dbo.Ogrenciler
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Yurtta kalan öğrenci üzerinde bina kuralını bozan bir değişikliği önlüyorum.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN deleted AS d ON d.OgrenciID = i.OgrenciID
               WHERE i.Cinsiyet <> d.Cinsiyet
                 AND EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k WHERE k.OgrenciID = i.OgrenciID AND k.CikisTarihi IS NULL))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52031, N'Yurtta kalan öğrencinin cinsiyeti değiştirilemez.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN deleted AS d ON d.OgrenciID = i.OgrenciID
               WHERE i.AktifMi = 0 AND d.AktifMi = 1
                 AND EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k WHERE k.OgrenciID = i.OgrenciID AND k.CikisTarihi IS NULL))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52032, N'Yurtta kalan (aktif konaklaması olan) öğrenci pasifleştirilemez.', 1;
    END

    INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger, YeniDeger)
    SELECT N'Ogrenciler', i.OgrenciID, 'UPDATE', N'Öğrenci bilgisi güncellendi',
           CONCAT(N'Ad=', d.Ad, N'; Soyad=', d.Soyad, N'; Tel=', d.Telefon, N'; Eposta=', d.Eposta, N'; BolumID=', d.BolumID,
                  N'; Sinif=', d.Sinif, N'; Veli=', d.VeliAdSoyad, N'; VeliTel=', d.VeliTelefon, N'; AktifMi=', d.AktifMi),
           CONCAT(N'Ad=', i.Ad, N'; Soyad=', i.Soyad, N'; Tel=', i.Telefon, N'; Eposta=', i.Eposta, N'; BolumID=', i.BolumID,
                  N'; Sinif=', i.Sinif, N'; Veli=', i.VeliAdSoyad, N'; VeliTel=', i.VeliTelefon, N'; AktifMi=', i.AktifMi)
    FROM   inserted AS i
           INNER JOIN deleted AS d ON d.OgrenciID = i.OgrenciID
    WHERE  i.Ad <> d.Ad OR i.Soyad <> d.Soyad OR i.Telefon <> d.Telefon OR i.Eposta <> d.Eposta
        OR i.BolumID <> d.BolumID OR i.Sinif <> d.Sinif OR i.VeliAdSoyad <> d.VeliAdSoyad
        OR i.VeliTelefon <> d.VeliTelefon OR i.AktifMi <> d.AktifMi OR i.Cinsiyet <> d.Cinsiyet;
END;
GO

/* =====================================================================
   7) trg_Izinler_Kontrol  - Izinler AFTER INSERT, UPDATE
   Not: İzin tarihlerinin çakışmasını ve kararı verilmiş iznin
   değiştirilmesini engelliyor.
   KURAL    : Yalnızca yurtta kalan öğrenciye izin açılır; aynı öğrencinin
              bekleyen/onaylı izinleri çakışamaz; durum geçişleri geriye gidemez
              (Reddedildi/Iptal kesindir; Onaylandi yalnızca Iptal olabilir).
   REDDEDER : 52040 aktif konaklaması olmayan öğrenciye izin | 52041 çakışan izin
              52042 geçersiz durum geçişi
   OTOMATİK : IslemGecmisi'ne INSERT ve durum değişikliği (UPDATE) kaydı.
   TEST     : 08_Testler.sql T54, T59, T61, T63, T64
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Izinler_Kontrol
ON dbo.Izinler
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Yeni talep açılıyorsa yurtta kalma şartını arıyorum. Karar veriliyorsa önceki durumla karşılaştırıyorum.
    DECLARE @EkleMi BIT = CASE WHEN EXISTS (SELECT 1 FROM deleted) THEN 0 ELSE 1 END;

    IF @EkleMi = 1
       AND EXISTS (SELECT 1 FROM inserted AS i
                   WHERE NOT EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k WHERE k.OgrenciID = i.OgrenciID AND k.CikisTarihi IS NULL))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52040, N'Aktif konaklaması olmayan öğrenciye izin tanımlanamaz.', 1;
    END

    -- Aynı izni kendisiyle karşılaştırmıyorum. Yalnızca bekleyen ve onaylanmış izinlerle çakışma aranır.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Izinler AS z ON z.OgrenciID = i.OgrenciID AND z.IzinID <> i.IzinID
               WHERE i.Durum IN ('Beklemede', 'Onaylandi') AND z.Durum IN ('Beklemede', 'Onaylandi')
                 AND z.BaslangicTarihi < i.BitisTarihi AND i.BaslangicTarihi < z.BitisTarihi)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52041, N'Öğrencinin bu tarih aralığında zaten bekleyen veya onaylı başka bir izni var.', 1;
    END

    IF @EkleMi = 0
       AND EXISTS (SELECT 1 FROM inserted AS i
                   INNER JOIN deleted AS d ON d.IzinID = i.IzinID
                   WHERE i.Durum <> d.Durum
                     AND (d.Durum IN ('Reddedildi', 'Iptal') OR (d.Durum = 'Onaylandi' AND i.Durum <> 'Iptal')))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52042, N'İzin durumu bu şekilde değiştirilemez (reddedilmiş/iptal edilmiş izinler kesindir; onaylı izin yalnızca iptal edilebilir).', 1;
    END

    IF @EkleMi = 1
    BEGIN
        INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, YeniDeger)
        SELECT N'Izinler', i.IzinID, 'INSERT', N'İzin talebi oluşturuldu',
               CONCAT(N'OgrenciID=', i.OgrenciID, N'; Tur=', i.IzinTuru, N'; Durum=', i.Durum)
        FROM   inserted AS i;
    END
    ELSE
    BEGIN
        INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger, YeniDeger)
        SELECT N'Izinler', i.IzinID, 'UPDATE', N'İzin durumu değişti', CONCAT(N'Durum=', d.Durum), CONCAT(N'Durum=', i.Durum)
        FROM   inserted AS i
               INNER JOIN deleted AS d ON d.IzinID = i.IzinID
        WHERE  i.Durum <> d.Durum;
    END
END;
GO

/* =====================================================================
   8) trg_GirisCikis_Kontrol  - GirisCikis AFTER INSERT
   Not: Gece 23:00-06:00 arası çıkış için onaylı izin arıyor,
   yoksa reddediyor.
   KURAL    : Yalnızca yurtta kalan öğrenci hareket kaydeder; hareketler sırayla
              Cikis, Giris, Cikis... olmalıdır (öğrenci başlangıçta içeride kabul
              edilir); izin yalnızca ÇIKIŞ kaydına bağlanır; 23:00-06:00 arası
              çıkış için o saati kapsayan ONAYLI ve öğrenciye ait izin gerekir.
   REDDEDER : 52050 aktif konaklaması olmayan öğrenci | 52051 art arda aynı hareket
              52052 geçerli onaylı izin yok (gece çıkışı / izin bağlı çıkış)
              52053 giriş kaydına izin bağlanması
   TEST     : 08_Testler.sql T65, T66, T67, T68, T70
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_GirisCikis_Kontrol
ON dbo.GirisCikis
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted AS i
               WHERE NOT EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k WHERE k.OgrenciID = i.OgrenciID AND k.CikisTarihi IS NULL))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52050, N'Aktif konaklaması olmayan öğrenci için giriş-çıkış kaydı yapılamaz.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i WHERE i.HareketTuru = 'Giris' AND i.IzinID IS NOT NULL)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52053, N'İzin yalnızca çıkış kaydına bağlanabilir.', 1;
    END

    -- Her yeni hareket, aynı öğrencinin bir önceki hareketinden FARKLI türde olmalı
    -- Her yeni satır için ondan önceki son hareketi buluyorum. İlk hareketin çıkış olmasını bekliyorum.
    IF EXISTS (SELECT 1
               FROM   inserted AS i
                      OUTER APPLY (SELECT TOP (1) g.HareketTuru
                                   FROM   dbo.GirisCikis AS g
                                   WHERE  g.OgrenciID = i.OgrenciID
                                     AND  g.HareketID <> i.HareketID
                                     AND  (g.HareketZamani < i.HareketZamani
                                           OR (g.HareketZamani = i.HareketZamani AND g.HareketID < i.HareketID))
                                   ORDER BY g.HareketZamani DESC, g.HareketID DESC) AS p
               WHERE  p.HareketTuru = i.HareketTuru
                  OR (p.HareketTuru IS NULL AND i.HareketTuru = 'Giris'))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52051, N'Hareket sırası hatalı: art arda aynı türde (iki giriş / iki çıkış) kayıt yapılamaz.', 1;
    END

    -- Gece çıkışı (23:00-06:00) veya izne bağlı çıkış: geçerli onaylı izin şart
    -- Gece yarısını geçen aralıkta saat en az 23 veya 6'dan küçük olmalı. İzin aynı kişiye ve saate ait olmalı.
    IF EXISTS (SELECT 1 FROM inserted AS i
               WHERE i.HareketTuru = 'Cikis'
                 AND (DATEPART(HOUR, i.HareketZamani) >= 23 OR DATEPART(HOUR, i.HareketZamani) < 6 OR i.IzinID IS NOT NULL)
                 AND NOT EXISTS (SELECT 1 FROM dbo.Izinler AS z
                                 WHERE z.IzinID = i.IzinID AND z.OgrenciID = i.OgrenciID AND z.Durum = 'Onaylandi'
                                   AND i.HareketZamani BETWEEN z.BaslangicTarihi AND z.BitisTarihi))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52052, N'Bu çıkış için geçerli bir onaylı izin bulunamadı (23:00-06:00 arası çıkışlar için, o zamanı kapsayan onaylı izin gerekir).', 1;
    END
END;
GO

/* =====================================================================
   9) trg_AyrilmaKayitlari_Ekle  - AyrilmaKayitlari AFTER INSERT
   Not: Ayrılış kaydı eklenince konaklamayı kapatıp yatağı
   boşaltıyor; yani ayrılış tek kayıtla tamamlanıyor.
   KURAL    : Yalnızca AKTİF bir konaklama için ayrılma kaydı açılır; ayrılma tarihi
              giriş tarihinden önce veya bugünden sonra olamaz.
   REDDEDER : 52060 konaklama zaten kapalı | 52061 tarih giriş öncesi | 52062 gelecek tarih
   OTOMATİK : Konaklamalar.CikisTarihi = AyrilmaTarihi  (konaklama kapanır; bu da
              trg_Konaklamalar_Guncelle'yi tetikler ve yatağı 'Bos' yapar);
              IslemGecmisi'ne INSERT kaydı.
   TEST     : 08_Testler.sql T74, T75, T78, T79
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_AyrilmaKayitlari_Ekle
ON dbo.AyrilmaKayitlari
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = i.KonaklamaID
               WHERE k.CikisTarihi IS NOT NULL)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52060, N'Bu konaklama zaten kapatılmış; yeniden ayrılma kaydı açılamaz.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = i.KonaklamaID
               WHERE i.AyrilmaTarihi < k.GirisTarihi)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52061, N'Ayrılma tarihi, konaklamanın giriş tarihinden önce olamaz.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i WHERE i.AyrilmaTarihi > CAST(GETDATE() AS DATE))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52062, N'Ayrılma tarihi gelecekte olamaz.', 1;
    END

    -- Otomatik güncelleme: konaklamayı kapat
    -- Bu UPDATE ikinci bir tetikleyiciyi çalıştırır. Konaklama kapanınca yatak otomatik boşalır.
    UPDATE k
    SET    k.CikisTarihi = i.AyrilmaTarihi
    FROM   dbo.Konaklamalar AS k
           INNER JOIN inserted AS i ON i.KonaklamaID = k.KonaklamaID
    WHERE  k.CikisTarihi IS NULL;

    INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, YeniDeger)
    SELECT N'AyrilmaKayitlari', i.AyrilmaID, 'INSERT', N'Yurttan ayrılış kaydı',
           CONCAT(N'KonaklamaID=', i.KonaklamaID, N'; Neden=', i.AyrilmaNedeni,
                  N'; Tarih=', CONVERT(NVARCHAR(10), i.AyrilmaTarihi, 23))
    FROM   inserted AS i;
END;
GO

/* =====================================================================
   10) trg_OdaDegisiklikleri_Kontrol  - OdaDegisiklikleri AFTER INSERT
   Not: Oda değişikliği kaydında eski ve yeni yatağın aynı
   olmamasını ve tutarlı olmasını kontrol ediyor.
   KURAL    : Oda değişikliği kaydı tutarlı olmalı: eski ve yeni konaklama AYNI
              öğrencinin, eski kapalı, yeni aktif, yeni giriş = eski çıkış tarihi,
              ve yataklar farklı.
   REDDEDER : 52070 tutarsız konaklama çifti | 52071 aynı yatağa "değişiklik"
   OTOMATİK : IslemGecmisi'ne INSERT kaydı.
   TEST     : 08_Testler.sql T31, T39
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_OdaDegisiklikleri_Kontrol
ON dbo.OdaDegisiklikleri
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Yeni kaydın giriş tarihi eski kaydın çıkışına eşit olmalı. İki kayıt aynı öğrenciye ait olmalı.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Konaklamalar AS e ON e.KonaklamaID = i.EskiKonaklamaID
               INNER JOIN dbo.Konaklamalar AS n ON n.KonaklamaID = i.YeniKonaklamaID
               WHERE e.OgrenciID <> n.OgrenciID
                  OR e.CikisTarihi IS NULL
                  OR n.CikisTarihi IS NOT NULL
                  OR n.GirisTarihi <> e.CikisTarihi)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52070, N'Oda değişikliği kaydı tutarsız: konaklamalar aynı öğrenciye ait olmalı, eskisi kapalı, yenisi aktif olmalı ve tarihler birbirini izlemelidir.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Konaklamalar AS e ON e.KonaklamaID = i.EskiKonaklamaID
               INNER JOIN dbo.Konaklamalar AS n ON n.KonaklamaID = i.YeniKonaklamaID
               WHERE e.YatakID = n.YatakID)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52071, N'Eski ve yeni yatak aynı olamaz.', 1;
    END

    INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, YeniDeger)
    SELECT N'OdaDegisiklikleri', i.DegisiklikID, 'INSERT', N'Oda değişikliği yapıldı',
           CONCAT(N'EskiKonaklamaID=', i.EskiKonaklamaID, N'; YeniKonaklamaID=', i.YeniKonaklamaID, N'; Neden=', i.Neden)
    FROM   inserted AS i;
END;
GO

/* =====================================================================
   11) trg_Yataklar_Kontrol  - Yataklar AFTER INSERT, UPDATE
   Not: Yatak sayısı oda kapasitesini aşmasın ve Yataklar.Durum
   elle değiştirilmesin diye (türetilmiş sütun koruması).
   KURAL    : (a) Odadaki yatak sayısı ve yatak numarası oda kapasitesini aşamaz.
              (b) Yatak durumu, aktif konaklamayla tutarlı olmalı: 'Dolu' <=> aktif
                  konaklama var; dolu yatak bakıma alınamaz.
   REDDEDER : 52080 yatak sayısı kapasiteyi aşıyor | 52081 yatak no kapasiteyi aşıyor
              52082 dolu yatak bakıma alınamaz | 52083 durum-konaklama tutarsızlığı
   OTOMATİK : Bakım durumu değişikliklerini IslemGecmisi'ne yazar.
   TEST     : 08_Testler.sql T80, T82, T83, T84
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Yataklar_Kontrol
ON dbo.Yataklar
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Kapasite hem yatak adedini hem de izin verilen en büyük yatak numarasını sınırlar.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Odalar AS od ON od.OdaID = i.OdaID
               WHERE (SELECT COUNT(*) FROM dbo.Yataklar AS y WHERE y.OdaID = i.OdaID) > od.Kapasite)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52080, N'Odadaki yatak sayısı oda kapasitesini aşamaz.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN dbo.Odalar AS od ON od.OdaID = i.OdaID
               WHERE i.YatakNo > od.Kapasite)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52081, N'Yatak numarası oda kapasitesinden büyük olamaz.', 1;
    END

    IF EXISTS (SELECT 1 FROM inserted AS i
               WHERE i.Durum = 'Bakimda'
                 AND EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k WHERE k.YatakID = i.YatakID AND k.CikisTarihi IS NULL))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52082, N'Dolu yatak bakıma alınamaz.', 1;
    END

    -- Durum alanını elle değiştirerek dolu bir yatağı boş göstermek mümkün olmamalı.
    IF EXISTS (SELECT 1 FROM inserted AS i
               WHERE (i.Durum = 'Dolu' AND NOT EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k WHERE k.YatakID = i.YatakID AND k.CikisTarihi IS NULL))
                  OR (i.Durum = 'Bos'  AND     EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k WHERE k.YatakID = i.YatakID AND k.CikisTarihi IS NULL)))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52083, N'Yatak durumu aktif konaklama kayıtlarıyla çelişiyor (Dolu/Bos değeri yalnızca konaklama işlemleriyle değişir).', 1;
    END

    -- Bakım durumu değişikliklerini kaydet (Bos <-> Bakimda)
    INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger, YeniDeger)
    SELECT N'Yataklar', i.YatakID, 'UPDATE', N'Yatak bakım durumu değişti', CONCAT(N'Durum=', d.Durum), CONCAT(N'Durum=', i.Durum)
    FROM   inserted AS i
           INNER JOIN deleted AS d ON d.YatakID = i.YatakID
    WHERE  i.Durum <> d.Durum AND (i.Durum = 'Bakimda' OR d.Durum = 'Bakimda');
END;
GO

/* =====================================================================
   12) trg_Odalar_Guncelle  - Odalar AFTER UPDATE
   Not: Odada öğrenci varken kapasitenin altına inilmesini ve
   odanın kapatılmasını engelliyor.
   KURAL    : Oda kapasitesi, odadaki yatak sayısının veya yerleşik öğrenci
              sayısının altına düşürülemez; öğrencisi olan oda kapatılamaz.
   REDDEDER : 52090 kapasite çok düşük | 52091 aktif öğrencisi olan odayı kapatma
   OTOMATİK : Kapasite / tarife / durum değişikliklerini IslemGecmisi'ne yazar.
   TEST     : 08_Testler.sql T81, T86
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Odalar_Guncelle
ON dbo.Odalar
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Odaya yatak eklendiğinde de oda kapasitesi düşürüldüğünde de sınırı kontrol etmek gerekir.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN deleted AS d ON d.OdaID = i.OdaID
               WHERE i.Kapasite < d.Kapasite
                 AND (i.Kapasite < (SELECT COUNT(*) FROM dbo.Yataklar AS y WHERE y.OdaID = i.OdaID)
                   OR i.Kapasite < (SELECT COUNT(*) FROM dbo.Konaklamalar AS k
                                    INNER JOIN dbo.Yataklar AS y2 ON y2.YatakID = k.YatakID
                                    WHERE y2.OdaID = i.OdaID AND k.CikisTarihi IS NULL)))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52090, N'Oda kapasitesi, odadaki yatak sayısının veya yerleşik öğrenci sayısının altına düşürülemez.', 1;
    END

    -- Odayı kapatmak için önce odada kalan öğrencileri başka bir yere almak gerekir.
    IF EXISTS (SELECT 1 FROM inserted AS i
               INNER JOIN deleted AS d ON d.OdaID = i.OdaID
               WHERE i.AktifMi = 0 AND d.AktifMi = 1
                 AND EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k
                             INNER JOIN dbo.Yataklar AS y ON y.YatakID = k.YatakID
                             WHERE y.OdaID = i.OdaID AND k.CikisTarihi IS NULL))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 52091, N'İçinde öğrenci bulunan oda kullanıma kapatılamaz.', 1;
    END

    INSERT INTO dbo.IslemGecmisi (TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger, YeniDeger)
    SELECT N'Odalar', i.OdaID, 'UPDATE', N'Oda bilgisi değişti',
           CONCAT(N'Kapasite=', d.Kapasite, N'; TarifeID=', d.TarifeID, N'; AktifMi=', d.AktifMi),
           CONCAT(N'Kapasite=', i.Kapasite, N'; TarifeID=', i.TarifeID, N'; AktifMi=', i.AktifMi)
    FROM   inserted AS i
           INNER JOIN deleted AS d ON d.OdaID = i.OdaID
    WHERE  i.Kapasite <> d.Kapasite OR i.TarifeID <> d.TarifeID OR i.AktifMi <> d.AktifMi;
END;
GO

PRINT N'06_Triggers.sql: 12 trigger oluşturuldu.';
GO
