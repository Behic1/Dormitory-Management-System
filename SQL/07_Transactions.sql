/* =====================================================================
   DOSYA      : 07_Transactions.sql
   PROJE      : Yurt Yönetim Sistemi
   AMAÇ       : BEGIN TRANSACTION / COMMIT / ROLLBACK kullanan transaction
                senaryolarını başarılı ve hatalı çalışmalarıyla göstermek.
   ÇALIŞTIRMA : 01-06 çalıştırıldıktan sonra. Senaryolar sırayla, her
                "GO" bloğu ayrı ayrı (veya hepsi birden) çalıştırılabilir.

   SENARYOLAR
     1  BAŞARILI oda değişikliği (manuel transaction, COMMIT)
     2  HATALI oda değişikliği (adım ortasında hata -> ROLLBACK, hiçbir şey değişmez)
     3  Aynı işlemin prosedürle yapılması (usp_OdaDegistir) - öğrenciyi geri taşır
     4  HATALI çoklu ödeme (ikinci ödeme hatalı -> trigger transaction'ı geri alır;
        ilk ödeme de iptal olur)

   VERİYE ETKİSİ: Senaryo 1 ve 3 Mustafa Doğan'ı B101-3'ten B102-3'e taşıyıp geri
   getirir. Son yatak aynı kalsa da konaklama ve oda değişikliği geçmişine
   yeni kayıtlar eklenir. Örnek veri gerektiren testleri önce çalıştırın.

   TRY...CATCH + XACT_STATE() ÖZETİ:
     XACT_STATE() =  1 : açık ve işlenebilir transaction var -> ROLLBACK yapılabilir
     XACT_STATE() =  0 : açık transaction yok (ör. trigger zaten geri aldı)
     XACT_STATE() = -1 : transaction "çürük" (doomed): yalnızca ROLLBACK yapılabilir
   ===================================================================== */

USE YurtYonetimDB;
GO
-- Bağlantı ayarlarını filtreli indekslerle uyumlu tutuyorum.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ARITHABORT ON;
GO

/* =====================================================================
   SENARYO 1: BAŞARILI ODA DEĞİŞİKLİĞİ  (ilişkili 3 işlem -> COMMIT)
   Mustafa Doğan (OgrenciID 10), B101 yatak 3'ten B102 yatak 3'e geçiyor.
   Adımlar: (1) eski konaklamayı kapat  (2) yeni konaklamayı aç
            (3) oda değişikliği tarihçesini yaz
   Beklenen: "SENARYO 1 BAŞARILI" mesajı; Mustafa'nın aktif yatağı B102-3.
   ===================================================================== */
-- Bu deneme kalıcı kayıt oluşturur. Başlangıç verisiyle yapılan 08 testlerinden sonra çalıştırıyorum.
PRINT N'=== SENARYO 1: Başarılı oda değişikliği ===';

DECLARE @OgrenciID    INT  = 10;                  -- Mustafa Doğan
DECLARE @PersonelID   INT  = 2;                   -- Nermin Aksu (müdür yardımcısı)
DECLARE @Tarih        DATE = CAST(GETDATE() AS DATE);
DECLARE @HedefYatakID INT  = (SELECT y.YatakID
                              FROM   dbo.Yataklar AS y INNER JOIN dbo.Odalar AS o ON o.OdaID = y.OdaID
                              WHERE  o.OdaNo = 'B102' AND y.YatakNo = 3);
DECLARE @EskiKonID INT, @YeniKonID INT;

-- TRY içindeki adımlardan biri hata verirse kontrol CATCH bölümüne geçer.
BEGIN TRY
    BEGIN TRANSACTION;                            -- paket başlıyor

    -- Ön kontrol: öğrencinin aktif konaklaması ve hedef yatağın boş olması
    SELECT @EskiKonID = KonaklamaID
    FROM   dbo.Konaklamalar
    WHERE  OgrenciID = @OgrenciID AND CikisTarihi IS NULL;
    IF @EskiKonID IS NULL
        THROW 53001, N'Öğrencinin aktif konaklaması yok.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Yataklar WHERE YatakID = @HedefYatakID AND Durum = 'Bos')
        THROW 53002, N'Hedef yatak boş değil.', 1;

    -- Adım 1: eski konaklamayı kapat (trigger eski yatağı 'Bos' yapar)
    UPDATE dbo.Konaklamalar
    SET    CikisTarihi = @Tarih, Aciklama = N'Oda değişikliği ile kapandı'
    WHERE  KonaklamaID = @EskiKonID;

    -- Adım 2: yeni konaklamayı aç (trigger yeni yatağı 'Dolu' yapar)
    INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi, Aciklama)
    VALUES (@OgrenciID, @HedefYatakID, @Tarih, N'Oda değişikliği ile açıldı');
    SET @YeniKonID = SCOPE_IDENTITY();

    -- Adım 3: tarihçe kaydı
    INSERT INTO dbo.OdaDegisiklikleri (EskiKonaklamaID, YeniKonaklamaID, Neden, IslemYapanPersonelID)
    VALUES (@EskiKonID, @YeniKonID, N'Transaction senaryosu 1: daha sessiz odaya geçiş', @PersonelID);

    -- Üç adımın hepsi tamamlandı. Bu noktada değişiklikleri kalıcı hâle getiriyorum.
    COMMIT TRANSACTION;                           -- üç adım da başarılı: kalıcı yap
    PRINT N'SENARYO 1 BAŞARILI: COMMIT yapıldı. Yeni konaklama ID = ' + CAST(@YeniKonID AS NVARCHAR(10));
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;    -- hata varsa hepsini geri al
    PRINT N'SENARYO 1 HATALI: ROLLBACK yapıldı. Hata ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;

-- Sonuç: Mustafa'nın konaklamaları (son satır aktif olmalı: B102 yatak 3)
SELECT k.KonaklamaID, o.OdaNo, y.YatakNo, y.Durum AS YatakDurumu, k.GirisTarihi, k.CikisTarihi
FROM   dbo.Konaklamalar AS k
       INNER JOIN dbo.Yataklar AS y  ON y.YatakID = k.YatakID
       INNER JOIN dbo.Odalar   AS o  ON o.OdaID   = y.OdaID
WHERE  k.OgrenciID = 10
ORDER BY k.KonaklamaID;
GO

/* =====================================================================
   SENARYO 2: HATALI ODA DEĞİŞİKLİĞİ  (adım ortasında hata -> ROLLBACK)
   Mustafa şimdi B102-3'te. Bu kez DOLU bir yatağa (B101 yatak 1: Mehmet
   Öztürk) geçirmeye çalışıyoruz. Ön kontrolü BİLEREK atlıyoruz ki veritabanının
   kendi koruması (aktif yatak için UNIQUE indeks) devreye girsin.
   Adım 1 (eski konaklamayı kapatma) BAŞARILI olur, adım 2 (yeni konaklama) HATA verir.
   Beklenen: "SENARYO 2 ROLLBACK" mesajı. Adım 1 de geri alındığı için Mustafa'nın
   B102-3'teki konaklaması HÂLÂ AKTİF kalır (CikisTarihi NULL) ve hiç yeni satır oluşmaz.
   ===================================================================== */
-- Bu kez önce eski kaydı kapatıyorum. İkinci adımın reddedilmesi ilk adımı da geri almalı.
PRINT N'=== SENARYO 2: Hatalı oda değişikliği (ROLLBACK) ===';

DECLARE @OgrenciID    INT  = 10;
DECLARE @PersonelID   INT  = 2;
DECLARE @Tarih        DATE = CAST(GETDATE() AS DATE);
DECLARE @DoluYatakID  INT  = (SELECT y.YatakID
                              FROM   dbo.Yataklar AS y INNER JOIN dbo.Odalar AS o ON o.OdaID = y.OdaID
                              WHERE  o.OdaNo = 'B101' AND y.YatakNo = 1);   -- Mehmet'in yatağı
DECLARE @EskiKonID INT, @YeniKonID INT;
DECLARE @OncekiSatir INT = (SELECT COUNT(*) FROM dbo.Konaklamalar WHERE OgrenciID = @OgrenciID);

SELECT @EskiKonID = KonaklamaID FROM dbo.Konaklamalar WHERE OgrenciID = @OgrenciID AND CikisTarihi IS NULL;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Adım 1: BAŞARILI (henüz kalıcı değil, transaction içinde)
    UPDATE dbo.Konaklamalar SET CikisTarihi = @Tarih WHERE KonaklamaID = @EskiKonID;
    PRINT N'  Adım 1 tamam: eski konaklama kapatıldı (henüz COMMIT edilmedi).';

    -- Adım 2: HATA verecek (yatak dolu -> aktif yatak benzersizlik indeksi ihlali)
    INSERT INTO dbo.Konaklamalar (OgrenciID, YatakID, GirisTarihi)
    VALUES (@OgrenciID, @DoluYatakID, @Tarih);
    SET @YeniKonID = SCOPE_IDENTITY();

    -- Bu satırlara hiç ulaşılmaz
    INSERT INTO dbo.OdaDegisiklikleri (EskiKonaklamaID, YeniKonaklamaID, Neden, IslemYapanPersonelID)
    VALUES (@EskiKonID, @YeniKonID, N'Ulaşılmaz adım', @PersonelID);
    COMMIT TRANSACTION;
    PRINT N'SENARYO 2: BEKLENMEYEN BAŞARI (bu mesaj görünmemeli).';
END TRY
-- Burada yalnızca hatayı göstermek yetmez. Açık işlem varsa geri alıp sonuçtaki satırları karşılaştırıyorum.
BEGIN CATCH
    PRINT N'  Hata yakalandı -> ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;    -- adım 1 de geri alınır
    PRINT N'SENARYO 2 ROLLBACK: tüm adımlar geri alındı.';
END CATCH;

-- Kanıt: Konaklama satır sayısı değişmedi ve Mustafa'nın aktif konaklaması yerinde
SELECT @OncekiSatir                                                                   AS SatirSayisiOnce,
       (SELECT COUNT(*) FROM dbo.Konaklamalar WHERE OgrenciID = 10)                   AS SatirSayisiSonra,
       (SELECT COUNT(*) FROM dbo.Konaklamalar WHERE OgrenciID = 10 AND CikisTarihi IS NULL) AS AktifKonaklamaSayisi,
       (SELECT y.Durum FROM dbo.Yataklar AS y
        INNER JOIN dbo.Konaklamalar AS k ON k.YatakID = y.YatakID
        WHERE k.OgrenciID = 10 AND k.CikisTarihi IS NULL)                              AS MevcutYatakDurumu;
GO

/* =====================================================================
   SENARYO 3: AYNI İŞLEM STORED PROCEDURE İLE  (transaction prosedürün içinde)
   Mustafa'yı B101 yatak 3'e GERİ taşır. Prosedür kendi BEGIN TRANSACTION/
   COMMIT/ROLLBACK işini yaptığı için çağıran tarafta transaction yazmak gerekmez.
   Beklenen: Mustafa tekrar B101-3'te (aktif); önceki yatak (B102-3) 'Bos'.
   ===================================================================== */
-- Prosedür öğrenciyi eski yatağına geri taşır. İlk yatak aynı olsa da konaklama geçmişi artık farklıdır.
PRINT N'=== SENARYO 3: Prosedürle oda değişikliği (geri dönüş) ===';

DECLARE @YeniKon INT;
DECLARE @GeriYatakID INT = (SELECT y.YatakID
                            FROM   dbo.Yataklar AS y INNER JOIN dbo.Odalar AS o ON o.OdaID = y.OdaID
                            WHERE  o.OdaNo = 'B101' AND y.YatakNo = 3);

BEGIN TRY
    EXEC dbo.usp_OdaDegistir @OgrenciID = 10, @YeniYatakID = @GeriYatakID,
         @Neden = N'Transaction senaryosu 3: eski odasına dönüş', @PersonelID = 2,
         @YeniKonaklamaID = @YeniKon OUTPUT;
    PRINT N'SENARYO 3 BAŞARILI: prosedür COMMIT etti. Yeni konaklama ID = ' + CAST(@YeniKon AS NVARCHAR(10));
END TRY
BEGIN CATCH
    PRINT N'SENARYO 3 HATALI: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;

SELECT k.KonaklamaID, o.OdaNo, y.YatakNo, y.Durum AS YatakDurumu, k.GirisTarihi, k.CikisTarihi
FROM   dbo.Konaklamalar AS k
       INNER JOIN dbo.Yataklar AS y ON y.YatakID = k.YatakID
       INNER JOIN dbo.Odalar   AS o ON o.OdaID   = y.OdaID
WHERE  k.OgrenciID = 10
ORDER BY k.KonaklamaID;
GO

/* =====================================================================
   SENARYO 4: HATALI ÇOKLU ÖDEME  (trigger transaction'ı geri alır)
   Muhasebe, Oğuz Taş (OgrenciID 16) için TEK transaction'da iki ödeme giriyor:
     (a) Eylül borcuna 1.000 TL   -> geçerli
     (b) Ekim borcuna 99.999 TL   -> borç tutarını aşıyor, trigger reddeder (52020)
   Trigger içindeki ROLLBACK tüm transaction'ı sonlandırır; bu yüzden ilk (geçerli)
   ödeme de kaybolur: "ya hep ya hiç". CATCH bloğunda XACT_STATE() = 0 görülür.
   Beklenen: Oğuz'un ödeme sayısı senaryodan sonra da 0.
   ===================================================================== */
-- Bu denemede doğrudan INSERT kullanıyorum. Böylece fazla ödemeyi prosedür yerine tetikleyici yakalıyor.
PRINT N'=== SENARYO 4: Hatalı çoklu ödeme (trigger ROLLBACK) ===';

DECLARE @Eylul INT = (SELECT b.BorcID FROM dbo.Borclar AS b
                      INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID
                      WHERE k.OgrenciID = 16 AND b.Donem = '20260901');
DECLARE @Ekim  INT = (SELECT b.BorcID FROM dbo.Borclar AS b
                      INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID
                      WHERE k.OgrenciID = 16 AND b.Donem = '20261001');

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Odemeler (BorcID, Tutar, OdemeYontemi, MakbuzNo, AlanPersonelID)
    VALUES (@Eylul, 1000.00, 'Nakit', 'MKB-DEMO-0001', 6);
    PRINT N'  (a) 1.000 TL ödeme girildi (henüz COMMIT edilmedi).';

    INSERT INTO dbo.Odemeler (BorcID, Tutar, OdemeYontemi, MakbuzNo, AlanPersonelID)
    VALUES (@Ekim, 99999.00, 'Nakit', 'MKB-DEMO-0002', 6);   -- trigger burada hata verir

    COMMIT TRANSACTION;
    PRINT N'SENARYO 4: BEKLENMEYEN BAŞARI (bu mesaj görünmemeli).';
END TRY
BEGIN CATCH
    PRINT N'  Hata yakalandı -> ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
    PRINT N'  XACT_STATE() = ' + CAST(XACT_STATE() AS NVARCHAR(5)) + N'  (0 ise trigger transaction''ı zaten geri almıştır)';
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    PRINT N'SENARYO 4 ROLLBACK: iki ödeme de geri alındı.';
END CATCH;

-- İlk ödeme de geri alınmışsa deneme makbuzu kalmaz. Yalnızca hata mesajına güvenmiyorum.
SELECT COUNT(*) AS OguzOdemeSayisi,          -- beklenen: 0
       (SELECT COUNT(*) FROM dbo.Odemeler WHERE MakbuzNo LIKE 'MKB-DEMO-%') AS DemoMakbuzSayisi   -- beklenen: 0
FROM   dbo.Odemeler AS od
       INNER JOIN dbo.Borclar      AS b ON b.BorcID      = od.BorcID
       INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID
WHERE  k.OgrenciID = 16;
GO
