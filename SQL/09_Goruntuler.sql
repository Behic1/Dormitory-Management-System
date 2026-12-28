/* =====================================================================
   DOSYA      : 09_Goruntuler.sql
   PROJE      : Yurt Yönetim Sistemi
   AMAÇ       : Arayüzün ve raporların kullandığı hazır "görünüm" (VIEW) nesneleri.
   ÇALIŞTIRMA : 06_Triggers.sql sonrasında, 08_Testler.sql öncesinde. Tekrar çalıştırılabilir (CREATE OR ALTER).

   VIEW NEDİR? (Günlük örnek)
     Karmaşık bir sorguyu "kayıtlı kısayol" yapmaktır. Her seferinde 6 tabloyu
     JOIN etmek yerine "SELECT * FROM vw_AktifKonaklamalar" yazarız. View veri
     SAKLAMAZ; her çağrıldığında güncel tablolardan hesaplanır.
   ===================================================================== */

USE YurtYonetimDB;
GO
-- Bağlantı ayarlarını filtreli indekslerle uyumlu tutuyorum.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ARITHABORT ON;
GO

-- Yurtta kalan (aktif konaklaması olan) öğrenciler
-- Görünümün sorgusunu kaydediyorum. Her ekran için öğrenci, oda ve yatak bağlantısını yeniden kurmam gerekmiyor.
CREATE OR ALTER VIEW dbo.vw_AktifKonaklamalar
AS
SELECT  k.KonaklamaID, o.OgrenciID, o.OgrenciNo, CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad, o.Cinsiyet,
        b.BinaID, b.BinaAdi, od.OdaID, od.OdaNo, y.YatakID, y.YatakNo, k.GirisTarihi
FROM    dbo.Konaklamalar AS k
        INNER JOIN dbo.Ogrenciler AS o  ON o.OgrenciID = k.OgrenciID
        INNER JOIN dbo.Yataklar   AS y  ON y.YatakID   = k.YatakID
        INNER JOIN dbo.Odalar     AS od ON od.OdaID    = y.OdaID
        INNER JOIN dbo.Binalar    AS b  ON b.BinaID    = od.BinaID
WHERE   k.CikisTarihi IS NULL;
GO

-- Öğrenci listesi: bölüm, üniversite ve yurt durumu ile
-- LEFT JOIN sayesinde öğrenci yerleşmemiş olsa bile listede kalır.
CREATE OR ALTER VIEW dbo.vw_OgrenciListesi
AS
SELECT  o.OgrenciID, o.OgrenciNo, o.TCKimlikNo, o.Ad, o.Soyad, o.Cinsiyet, o.DogumTarihi, o.Telefon, o.Eposta,
        o.BolumID, bo.BolumAdi, u.UniversiteAdi, o.Sinif, o.VeliAdSoyad, o.VeliTelefon, o.KayitTarihi, o.AktifMi,
        CASE WHEN o.AktifMi = 0 THEN N'Pasif'
             WHEN a.KonaklamaID IS NOT NULL THEN N'Yurtta'
             ELSE N'Yerleşmeyi bekliyor' END AS YurtDurumu,
        a.BinaAdi, a.OdaNo, a.YatakNo
FROM    dbo.Ogrenciler AS o
        INNER JOIN dbo.Bolumler      AS bo ON bo.BolumID     = o.BolumID
        INNER JOIN dbo.Universiteler AS u  ON u.UniversiteID = bo.UniversiteID
        LEFT  JOIN dbo.vw_AktifKonaklamalar AS a ON a.OgrenciID = o.OgrenciID;
GO

-- Tüm yataklar ve (varsa) içindeki öğrenci
-- Sorgu yataklardan başladığı için boş veya bakımdaki yataklar da görünür.
CREATE OR ALTER VIEW dbo.vw_YatakDurumu
AS
SELECT  y.YatakID, b.BinaID, b.BinaAdi, b.BinaTuru, od.OdaID, od.OdaNo, od.Kapasite, y.YatakNo, y.Durum,
        t.TarifeAdi, t.AylikUcret, a.OgrenciID, a.AdSoyad AS Ogrenci
FROM    dbo.Yataklar AS y
        INNER JOIN dbo.Odalar          AS od ON od.OdaID   = y.OdaID
        INNER JOIN dbo.Binalar         AS b  ON b.BinaID   = od.BinaID
        INNER JOIN dbo.UcretTarifeleri AS t  ON t.TarifeID = od.TarifeID
        LEFT  JOIN dbo.vw_AktifKonaklamalar AS a ON a.YatakID = y.YatakID;
GO

-- Oda doluluk özeti
-- Boş kapasiteye bakımda olan yerler de dahildir. Gerçekten uygun yataklar için 04 dosyasındaki 3. sorguya bakıyorum.
CREATE OR ALTER VIEW dbo.vw_OdaDoluluk
AS
SELECT  od.OdaID, b.BinaID, b.BinaAdi, b.BinaTuru, od.OdaNo, od.Kat, od.Kapasite,
        COUNT(k.KonaklamaID)                       AS DoluYatak,
        od.Kapasite - COUNT(k.KonaklamaID)         AS BosKapasite,
        CAST(100.0 * COUNT(k.KonaklamaID) / od.Kapasite AS DECIMAL(5,1)) AS DolulukYuzde,
        od.AktifMi
FROM    dbo.Odalar AS od
        INNER JOIN dbo.Binalar      AS b ON b.BinaID  = od.BinaID
        LEFT  JOIN dbo.Yataklar     AS y ON y.OdaID   = od.OdaID
        LEFT  JOIN dbo.Konaklamalar AS k ON k.YatakID = y.YatakID AND k.CikisTarihi IS NULL
GROUP BY od.OdaID, b.BinaID, b.BinaAdi, b.BinaTuru, od.OdaNo, od.Kat, od.Kapasite, od.AktifMi;
GO

-- Borç durumu: her borç için ödenen ve kalan tutar
-- Her borç için taksitleri önce tek satırda topluyorum. Ödeme yoksa ödenen tutar sıfırdır.
CREATE OR ALTER VIEW dbo.vw_BorcDurumu
AS
SELECT  b.BorcID, k.KonaklamaID, o.OgrenciID, CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad,
        b.Donem, b.Tutar, ISNULL(od.Odenen, 0) AS Odenen, b.Tutar - ISNULL(od.Odenen, 0) AS Kalan,
        b.SonOdemeTarihi, b.Durum
FROM    dbo.Borclar AS b
        INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID
        INNER JOIN dbo.Ogrenciler   AS o ON o.OgrenciID   = k.OgrenciID
        LEFT  JOIN (SELECT BorcID, SUM(Tutar) AS Odenen FROM dbo.Odemeler GROUP BY BorcID) AS od ON od.BorcID = b.BorcID;
GO

-- İzin listesi (öğrenci adıyla)
-- Karar bekleyen izinde onaylayan kişi olmayabilir. LEFT JOIN talebi sonuçta tutar.
CREATE OR ALTER VIEW dbo.vw_IzinListesi
AS
SELECT  iz.IzinID, iz.OgrenciID, CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad, iz.IzinTuru, iz.BaslangicTarihi, iz.BitisTarihi,
        iz.Neden, iz.Durum, iz.TalepTarihi, iz.OnaylayanPersonelID,
        CONCAT(p.Ad, N' ', p.Soyad) AS Onaylayan
FROM    dbo.Izinler AS iz
        INNER JOIN dbo.Ogrenciler AS o ON o.OgrenciID = iz.OgrenciID
        LEFT  JOIN dbo.Personeller AS p ON p.PersonelID = iz.OnaylayanPersonelID;
GO

-- Personel ve devam eden görevleri
-- Bu görünümde kapanmış atamalar da bulunur. BitisTarihi boş olanların görevi sürüyor.
CREATE OR ALTER VIEW dbo.vw_PersonelGorevleri
AS
SELECT  p.PersonelID, CONCAT(p.Ad, N' ', p.Soyad) AS Personel, p.AktifMi, p.Telefon, p.Eposta,
        g.GorevAdi, b.BinaAdi, pg.Vardiya, pg.BaslangicTarihi, pg.BitisTarihi
FROM    dbo.Personeller AS p
        LEFT  JOIN dbo.PersonelGorevleri AS pg ON pg.PersonelID = p.PersonelID
        LEFT  JOIN dbo.Gorevler          AS g  ON g.GorevID     = pg.GorevID
        LEFT  JOIN dbo.Binalar           AS b  ON b.BinaID      = pg.BinaID;
GO

PRINT N'09_Goruntuler.sql: 7 view oluşturuldu.';
GO
