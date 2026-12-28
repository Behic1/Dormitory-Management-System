/* =====================================================================
   DOSYA      : 04_Sorgular.sql
   PROJE      : Yurt Yönetim Sistemi
   AMAÇ       : Yurt yönetiminin farklı ihtiyaçlarını karşılayan 14 SQL sorgusu.
   ÇALIŞTIRMA : 03_OrnekVeriler.sql'den SONRA. Her sorgu tek başına seçilip
                çalıştırılabilir (SSMS'te sorguyu seç + F5). Hepsi SADECE
                OKUR; veriyi değiştirmez.

   SORGU NUMARALARINA GÖRE SQL YAPILARI
     INNER JOIN ........ 1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14
     LEFT JOIN ......... 2, 3, 4, 12, 13
     GROUP BY .......... 3, 4, 5, 9, 11, 12
     HAVING ............ 4, 9
     Alt sorgu ......... 4, 6, 7, 13 (türetilmiş tablo), 14 (ilişkili alt sorgu)
     SUM ............... 3, 4, 5, 13      AVG ... 5, 7, 11
     COUNT ............. 3, 4, 5, 9, 11, 12
     MIN / MAX ......... 5, 11, 14
     CASE (koşullu) .... 3, 4, 13      WHERE (koşullu) ... ör. 1, 2, 8
     ORDER BY .......... hepsinde      Çok tablolu ....... 1, 4, 10 (9 JOIN)

   TARİH NOTU: Örnek veri 20.12.2026 "bugününe" göre kurgulandığı için
   tarihe bağlı sorgularda (8 ve 13) sabit tarih kullanılmıştır. Canlı
   kullanımda bu sabitler GETDATE()/SYSDATETIME() ile değiştirilir
   (arayüz bunu otomatik yapar).

   Her sorgu bloğu "-- ##SORGU n | Başlık" satırıyla başlar; arayüzdeki
   Raporlar ekranı bu satırlara göre otomatik üretilir
   (Araclar/rapor_uret.py).
   ===================================================================== */

USE YurtYonetimDB;
GO

-- ##SORGU 1 | Yurtta kalan öğrenciler (aktif konaklamalar)
/* İHTİYAÇ : Yönetici, şu an hangi öğrencinin hangi binada/odada/yatakta kaldığını görmek ister.
   YAPI    : 7 tabloluk INNER JOIN, WHERE (koşul), ORDER BY (sıralama)
   BEKLENEN: 13 satır (CikisTarihi boş olan konaklamalar). A Blok'ta 4, B Blok'ta 7, C Blok'ta 2 öğrenci.
   NOT: Konaklamadan başlıyorum. Çıkış tarihi boş olanları alınca aynı öğrencinin eski odası listede görünmüyor. */
SELECT  b.BinaAdi,
        od.OdaNo,
        y.YatakNo,
        o.OgrenciNo,
        CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad,
        bo.BolumAdi,
        u.UniversiteAdi,
        k.GirisTarihi
FROM    dbo.Konaklamalar AS k
        INNER JOIN dbo.Ogrenciler    AS o  ON o.OgrenciID    = k.OgrenciID
        INNER JOIN dbo.Bolumler      AS bo ON bo.BolumID     = o.BolumID
        INNER JOIN dbo.Universiteler AS u  ON u.UniversiteID = bo.UniversiteID
        INNER JOIN dbo.Yataklar      AS y  ON y.YatakID      = k.YatakID
        INNER JOIN dbo.Odalar        AS od ON od.OdaID       = y.OdaID
        INNER JOIN dbo.Binalar       AS b  ON b.BinaID       = od.BinaID
WHERE   k.CikisTarihi IS NULL
ORDER BY b.BinaAdi, od.OdaNo, y.YatakNo;
GO

-- ##SORGU 2 | Boş yataklar ve aylık ücretleri
/* İHTİYAÇ : Yeni öğrenci yerleştirirken uygun (boş ve bakımda olmayan) yatakları bulmak.
   YAPI    : LEFT JOIN ile "eşleşmeyen satırı bulma" (aktif konaklaması OLMAYAN yatak), WHERE, ORDER BY
   YORUM   : LEFT JOIN'de konaklama bulunamazsa k.KonaklamaID NULL olur; bu yatağın boş olduğunu gösterir.
   BEKLENEN: 13 satır (A Blok 5, B Blok 5, C Blok 3). C102 yatak 4 bakımda olduğu için listede yoktur.
   NOT: Önce açık konaklamayı eşleştiriyorum. Eşleşme yoksa yatak boş olabilir. Bakım ve bina durumunu da denetliyorum. */
SELECT  b.BinaAdi,
        od.OdaNo,
        y.YatakNo,
        b.BinaTuru,
        t.TarifeAdi,
        t.AylikUcret
FROM    dbo.Yataklar AS y
        INNER JOIN dbo.Odalar          AS od ON od.OdaID    = y.OdaID
        INNER JOIN dbo.Binalar         AS b  ON b.BinaID    = od.BinaID
        INNER JOIN dbo.UcretTarifeleri AS t  ON t.TarifeID  = od.TarifeID
        LEFT  JOIN dbo.Konaklamalar    AS k  ON k.YatakID   = y.YatakID AND k.CikisTarihi IS NULL
WHERE   k.KonaklamaID IS NULL
  AND   y.Durum = 'Bos' AND od.AktifMi = 1 AND b.AktifMi = 1
ORDER BY b.BinaAdi, od.OdaNo, y.YatakNo;
GO

-- ##SORGU 3 | Oda doluluk oranları
/* İHTİYAÇ : Kapasite yönetimi: hangi oda ne kadar dolu?
   YAPI    : LEFT JOIN x2, GROUP BY, COUNT, CASE (koşullu etiket), ORDER BY
   BEKLENEN: 10 satır. A101, B201, C101 %100 (DOLU); B101 %75; A102 ve B102 %50; diğer 4 oda %0 (BOŞ). C102'de 4 kişilik boş kapasite, 3 uygun yatak var.
   NOT: COUNT(k.KonaklamaID) yalnızca eşleşenleri sayar. COUNT(*) kullanırsam boş oda bile dolu görünebilir. */
SELECT  b.BinaAdi,
        od.OdaNo,
        od.Kapasite,
        COUNT(k.KonaklamaID)                                             AS DoluYatak,
        od.Kapasite - COUNT(k.KonaklamaID)                               AS BosKapasite,
        SUM(CASE WHEN y.Durum = 'Bos' AND k.KonaklamaID IS NULL
                      AND od.AktifMi = 1 AND b.AktifMi = 1 THEN 1 ELSE 0 END) AS UygunYatak,
        CAST(100.0 * COUNT(k.KonaklamaID) / od.Kapasite AS DECIMAL(5,1)) AS DolulukYuzde,
        CASE WHEN COUNT(k.KonaklamaID) = od.Kapasite THEN N'DOLU'
             WHEN COUNT(k.KonaklamaID) = 0           THEN N'BOŞ'
             ELSE N'KISMEN DOLU' END                                     AS DolulukDurumu
FROM    dbo.Odalar AS od
        INNER JOIN dbo.Binalar      AS b ON b.BinaID  = od.BinaID
        LEFT  JOIN dbo.Yataklar     AS y ON y.OdaID   = od.OdaID
        LEFT  JOIN dbo.Konaklamalar AS k ON k.YatakID = y.YatakID AND k.CikisTarihi IS NULL
GROUP BY b.BinaAdi, od.OdaNo, od.Kapasite
ORDER BY DolulukYuzde DESC, b.BinaAdi, od.OdaNo;
GO

-- ##SORGU 4 | Borçlu öğrenciler (kalan borca göre)
/* İHTİYAÇ : Muhasebe, ödenmemiş borcu olan öğrencileri en yüksek borçtan başlayarak takip eder.
   YAPI    : INNER JOIN + LEFT JOIN, ALT SORGU (türetilmiş tablo: borç başına ödeme toplamı),
             GROUP BY, HAVING (yalnızca kalan borcu > 0 olanlar), SUM, COUNT
   YORUM   : Ödemeler doğrudan Borclar'a JOIN edilseydi, birden fazla ödemesi olan borç iki kez
             sayılırdı. Borçlu dönem sayısına yalnızca bakiyesi pozitif aylar girer. Bu yüzden önce borç başına ödeme toplamı alt sorguda hesaplanır.
   BEKLENEN: 8 satır. En yüksek kalan borç Oğuz Taş (4 ay hiç ödeme yok: 12.800,00), sonra Burak Kılıç (6.200,00).
   NOT: Aynı borca iki ödeme yapılırsa borç iki satırda görünür. Önce taksitleri toplayıp bu tekrarı önlüyorum. */
SELECT  o.OgrenciID,
        CONCAT(o.Ad, N' ', o.Soyad)       AS AdSoyad,
        COUNT(DISTINCT CASE WHEN b.Tutar > ISNULL(od.Odenen, 0)
                            THEN b.Donem END) AS BorcluDonemSayisi,
        SUM(b.Tutar)                      AS ToplamBorc,
        SUM(ISNULL(od.Odenen, 0))         AS ToplamOdenen,
        SUM(b.Tutar) - SUM(ISNULL(od.Odenen, 0)) AS KalanBorc
FROM    dbo.Ogrenciler AS o
        INNER JOIN dbo.Konaklamalar AS k ON k.OgrenciID = o.OgrenciID
        INNER JOIN dbo.Borclar      AS b ON b.KonaklamaID = k.KonaklamaID
        LEFT  JOIN (SELECT BorcID, SUM(Tutar) AS Odenen
                    FROM   dbo.Odemeler
                    GROUP BY BorcID) AS od ON od.BorcID = b.BorcID
GROUP BY o.OgrenciID, o.Ad, o.Soyad
HAVING  SUM(b.Tutar) - SUM(ISNULL(od.Odenen, 0)) > 0
ORDER BY KalanBorc DESC, AdSoyad;
GO

-- ##SORGU 5 | Aylık tahsilat özeti
/* İHTİYAÇ : Yönetim, ay ay ne kadar tahsilat yapıldığını ve ödeme büyüklüklerini izler (gelir raporu).
   YAPI    : GROUP BY (yıl, ay), SUM, AVG, COUNT, MIN, MAX bir arada
   BEKLENEN: Eylül, Ekim, Kasım ve Aralık 2026 için 4 satır; Eylül-Kasım'da ödeme sayısı yüksek, Aralık'ta düşüktür.
   NOT: Yılla ayı birlikte grupluyorum. Aksi hâlde iki farklı yılın aralık ayları birleşir. */
SELECT  YEAR(od.OdemeTarihi)   AS Yil,
        MONTH(od.OdemeTarihi)  AS Ay,
        COUNT(*)               AS OdemeSayisi,
        SUM(od.Tutar)          AS ToplamTahsilat,
        AVG(od.Tutar)          AS OrtalamaOdeme,
        MIN(od.Tutar)          AS EnKucukOdeme,
        MAX(od.Tutar)          AS EnBuyukOdeme
FROM    dbo.Odemeler AS od
GROUP BY YEAR(od.OdemeTarihi), MONTH(od.OdemeTarihi)
ORDER BY Yil, Ay;
GO

-- ##SORGU 6 | Hiç ödeme yapmamış yurtlu öğrenciler
/* İHTİYAÇ : Yurtta kalıp bugüne kadar HİÇ ödeme yapmamış öğrencileri uyarmak.
   YAPI    : NOT EXISTS ile ilişkili ALT SORGU (3 tablolu), INNER JOIN, WHERE, ORDER BY
   BEKLENEN: 1 satır: Oğuz Taş.
   NOT: NOT EXISTS öğrencinin herhangi bir konaklamasında ödeme yapılmışsa o öğrenciyi listeden çıkarır. */
SELECT  o.OgrenciID,
        CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad,
        o.Telefon,
        o.VeliAdSoyad,
        o.VeliTelefon,
        k.GirisTarihi
FROM    dbo.Ogrenciler AS o
        INNER JOIN dbo.Konaklamalar AS k ON k.OgrenciID = o.OgrenciID AND k.CikisTarihi IS NULL
WHERE   NOT EXISTS (SELECT 1
                    FROM   dbo.Konaklamalar AS k2
                           INNER JOIN dbo.Borclar  AS b  ON b.KonaklamaID = k2.KonaklamaID
                           INNER JOIN dbo.Odemeler AS od ON od.BorcID     = b.BorcID
                    WHERE  k2.OgrenciID = o.OgrenciID)
ORDER BY AdSoyad;
GO

-- ##SORGU 7 | Kapasitesi ortalamanın üzerindeki odalar
/* İHTİYAÇ : Toplu yerleştirme planında büyük (ortalamadan geniş) odaları belirlemek.
   YAPI    : WHERE içinde skaler ALT SORGU (AVG), SELECT listesinde ikinci alt sorgu, INNER JOIN
   BEKLENEN: Ortalama kapasite 2,70 olduğu için 4 oda: A102, B101, B102, C102.
   NOT: Ortalama 2,70 çıkıyor. Ondalıklı dönüşüm, ortalamanın tam sayıya düşmesini önlüyor. */
SELECT  b.BinaAdi,
        od.OdaNo,
        od.Kapasite,
        (SELECT AVG(CAST(Kapasite AS DECIMAL(5,2))) FROM dbo.Odalar) AS OrtalamaKapasite,
        t.TarifeAdi,
        t.AylikUcret
FROM    dbo.Odalar AS od
        INNER JOIN dbo.Binalar         AS b ON b.BinaID   = od.BinaID
        INNER JOIN dbo.UcretTarifeleri AS t ON t.TarifeID = od.TarifeID
WHERE   od.Kapasite > (SELECT AVG(CAST(Kapasite AS DECIMAL(5,2))) FROM dbo.Odalar)
ORDER BY b.BinaAdi, od.OdaNo;
GO

-- ##SORGU 8 | Şu anda izinli olan öğrenciler
/* İHTİYAÇ : Güvenlik ve yönetim, hangi öğrencilerin onaylı izin süresi içinde olduğunu bilmek ister.
   YAPI    : INNER JOIN (6 tablo), koşullu sorgu (BETWEEN + Durum), DATEDIFF ile kalan süre
   BEKLENEN: Referans an 20.12.2026 18:00 için 1 satır: Ahmet Şahin (izin bitişine 26 saat kalmış).
   NOT: İznin hem onaylanmış olması hem de sorgu anını kapsaması gerekiyor. Arayüz güncel saati alır. */
DECLARE @Simdi DATETIME2(0) = '2026-12-20T18:00:00';
SELECT  CONCAT(o.Ad, N' ', o.Soyad)               AS AdSoyad,
        b.BinaAdi,
        od.OdaNo,
        iz.IzinTuru,
        iz.BaslangicTarihi,
        iz.BitisTarihi,
        DATEDIFF(HOUR, @Simdi, iz.BitisTarihi)     AS KalanSaat,
        iz.Neden
FROM    dbo.Izinler AS iz
        INNER JOIN dbo.Ogrenciler   AS o  ON o.OgrenciID = iz.OgrenciID
        INNER JOIN dbo.Konaklamalar AS k  ON k.OgrenciID = o.OgrenciID AND k.CikisTarihi IS NULL
        INNER JOIN dbo.Yataklar     AS y  ON y.YatakID   = k.YatakID
        INNER JOIN dbo.Odalar       AS od ON od.OdaID    = y.OdaID
        INNER JOIN dbo.Binalar      AS b  ON b.BinaID    = od.BinaID
WHERE   iz.Durum = 'Onaylandi'
  AND   @Simdi BETWEEN iz.BaslangicTarihi AND iz.BitisTarihi
ORDER BY iz.BitisTarihi;
GO

-- ##SORGU 9 | Birden fazla açık görev ataması olan personel
/* İHTİYAÇ : İş yükü dengesini görmek: kimler birden fazla görev/binada çalışıyor?
   YAPI    : 4 tablolu INNER JOIN, GROUP BY, HAVING COUNT(*) > 1, STRING_AGG (SQL Server 2017+)
   BEKLENEN: 5 satır: Hasan Yücel 3 atama, Nermin Aksu, Kadir Öner, Sevgi Balcı, Gülay Eren 2'şer atama.
             İşten ayrılan Mahmut Sarı listede yoktur.
   NOT: Bir kişiye ait açık atamaları sayıyorum. HAVING, sayım bittikten sonra birden fazla ataması olanları seçer. */
SELECT  p.PersonelID,
        CONCAT(p.Ad, N' ', p.Soyad) AS Personel,
        COUNT(*)                    AS AcikAtamaSayisi,
        STRING_AGG(CONCAT(g.GorevAdi, N' - ', b.BinaAdi, N' (', pg.Vardiya, N')'), N'; ') AS Gorevler
FROM    dbo.Personeller AS p
        INNER JOIN dbo.PersonelGorevleri AS pg ON pg.PersonelID = p.PersonelID
        INNER JOIN dbo.Gorevler          AS g  ON g.GorevID     = pg.GorevID
        INNER JOIN dbo.Binalar           AS b  ON b.BinaID      = pg.BinaID
WHERE   pg.BitisTarihi IS NULL
  AND   p.AktifMi = 1
GROUP BY p.PersonelID, p.Ad, p.Soyad
HAVING  COUNT(*) > 1
ORDER BY AcikAtamaSayisi DESC, Personel;
GO

-- ##SORGU 10 | Oda değişikliği geçmişi
/* İHTİYAÇ : Öğrencinin hangi odadan hangi odaya, ne zaman, neden ve kim tarafından taşındığını izlemek.
   YAPI    : Aynı tabloya (Konaklamalar, Yataklar, Odalar) İKİ KEZ JOIN (eski/yeni), toplam 9 tablo
   BEKLENEN: 1 satır: Can Aksoy, B102 yatak 3 -> B201 yatak 2, 10.11.2026, işlemi yapan Nermin Aksu.
   NOT: Aynı tabloya iki ad veriyorum. Böylece eski ve yeni yatağı tek satırda gösterebiliyorum. */
SELECT  CONCAT(o.Ad, N' ', o.Soyad)                       AS AdSoyad,
        CONCAT(be.BinaAdi, N' ', oe.OdaNo, N' / Yatak ', ye.YatakNo) AS EskiYer,
        CONCAT(bn.BinaAdi, N' ', on1.OdaNo, N' / Yatak ', yn.YatakNo) AS YeniYer,
        d.DegisiklikTarihi,
        d.Neden,
        CONCAT(p.Ad, N' ', p.Soyad)                       AS IslemYapan
FROM    dbo.OdaDegisiklikleri AS d
        INNER JOIN dbo.Konaklamalar AS ke  ON ke.KonaklamaID = d.EskiKonaklamaID
        INNER JOIN dbo.Konaklamalar AS kn  ON kn.KonaklamaID = d.YeniKonaklamaID
        INNER JOIN dbo.Ogrenciler   AS o   ON o.OgrenciID    = ke.OgrenciID
        INNER JOIN dbo.Yataklar     AS ye  ON ye.YatakID     = ke.YatakID
        INNER JOIN dbo.Odalar       AS oe  ON oe.OdaID       = ye.OdaID
        INNER JOIN dbo.Binalar      AS be  ON be.BinaID      = oe.BinaID
        INNER JOIN dbo.Yataklar     AS yn  ON yn.YatakID     = kn.YatakID
        INNER JOIN dbo.Odalar       AS on1 ON on1.OdaID      = yn.OdaID
        INNER JOIN dbo.Binalar      AS bn  ON bn.BinaID      = on1.BinaID
        INNER JOIN dbo.Personeller  AS p   ON p.PersonelID   = d.IslemYapanPersonelID
ORDER BY d.DegisiklikTarihi DESC;
GO

-- ##SORGU 11 | Ayrılma nedenlerine göre kalış süresi analizi
/* İHTİYAÇ : Öğrenciler yurttan neden ayrılıyor, ortalama ne kadar kalıyorlar?
   YAPI    : INNER JOIN, GROUP BY, COUNT, AVG, MIN, MAX, DATEDIFF (gün farkı)
   BEKLENEN: 4 satır (Mezuniyet 1, DonemSonu 2, KendiIstegi 1, Disiplin 1 -> toplam 5 ayrılma, 4 neden).
   NOT: Önce her konaklamanın süresini gün olarak buluyorum. Sonra ayrılış nedenlerine göre karşılaştırıyorum. */
SELECT  a.AyrilmaNedeni,
        COUNT(*)                                          AS AyrilanSayisi,
        AVG(CAST(DATEDIFF(DAY, k.GirisTarihi, k.CikisTarihi) AS DECIMAL(10,2)))  AS OrtalamaKalisGunu,
        MIN(DATEDIFF(DAY, k.GirisTarihi, k.CikisTarihi))  AS EnKisaKalis,
        MAX(DATEDIFF(DAY, k.GirisTarihi, k.CikisTarihi))  AS EnUzunKalis
FROM    dbo.AyrilmaKayitlari AS a
        INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = a.KonaklamaID
GROUP BY a.AyrilmaNedeni
ORDER BY AyrilanSayisi DESC, a.AyrilmaNedeni;
GO

-- ##SORGU 12 | Üniversite ve bölüm bazında yurtta kalan öğrenci sayısı
/* İHTİYAÇ : Yurdun hangi üniversite/bölümlerden öğrenci aldığını raporlamak (hiç öğrencisi olmayan bölümler dahil).
   YAPI    : LEFT JOIN x2 (öğrencisi olmayan bölüm 0 görünür), GROUP BY, COUNT, ORDER BY
   BEKLENEN: 11 satır. Atatürk Üniversitesi Yazılım Mühendisliği 3 öğrenciyle ilk sırada. İki bölümde sayı 0.
   NOT: Bölümleri solda tuttuğum için yurtta hiç öğrencisi olmayan bölümler de sonuçta sıfırla görünür. */
SELECT  u.UniversiteAdi,
        bo.BolumAdi,
        COUNT(k.KonaklamaID) AS YurttaKalanOgrenci
FROM    dbo.Universiteler AS u
        INNER JOIN dbo.Bolumler     AS bo ON bo.UniversiteID = u.UniversiteID
        LEFT  JOIN dbo.Ogrenciler   AS o  ON o.BolumID       = bo.BolumID
        LEFT  JOIN dbo.Konaklamalar AS k  ON k.OgrenciID     = o.OgrenciID AND k.CikisTarihi IS NULL
GROUP BY u.UniversiteAdi, bo.BolumAdi
ORDER BY YurttaKalanOgrenci DESC, u.UniversiteAdi, bo.BolumAdi;
GO

-- ##SORGU 13 | Gecikmiş borçlar ve gecikme sınıfı
/* İHTİYAÇ : Son ödeme tarihi geçmiş ve hâlâ ödenmemiş/kısmi ödenmiş borçları gecikme süresine göre uyarmak.
   YAPI    : INNER JOIN + LEFT JOIN + ALT SORGU (türetilmiş tablo), CASE ile sınıflandırma, DATEDIFF, ORDER BY
   BEKLENEN: Referans gün 20.12.2026 için 14 satır; en uzun gecikme Oğuz Taş'ın Eylül borcu (96 gün, "60+ gün (kritik)").
   NOT: Önce açık ve vadesi geçmiş borçları seçiyorum. CASE gecikme gününe göre sınıfı belirliyor. */
DECLARE @Bugun DATE = '20261220';
SELECT  CONCAT(o.Ad, N' ', o.Soyad)                 AS AdSoyad,
        b.Donem,
        b.Tutar,
        ISNULL(od.Odenen, 0)                        AS Odenen,
        b.Tutar - ISNULL(od.Odenen, 0)              AS Kalan,
        b.SonOdemeTarihi,
        DATEDIFF(DAY, b.SonOdemeTarihi, @Bugun)     AS GecikmeGunu,
        CASE WHEN DATEDIFF(DAY, b.SonOdemeTarihi, @Bugun) > 60 THEN N'60+ gün (kritik)'
             WHEN DATEDIFF(DAY, b.SonOdemeTarihi, @Bugun) > 30 THEN N'31-60 gün'
             ELSE N'1-30 gün' END                   AS GecikmeSinifi
FROM    dbo.Borclar AS b
        INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = b.KonaklamaID
        INNER JOIN dbo.Ogrenciler   AS o ON o.OgrenciID   = k.OgrenciID
        LEFT  JOIN (SELECT BorcID, SUM(Tutar) AS Odenen
                    FROM   dbo.Odemeler
                    GROUP BY BorcID) AS od ON od.BorcID = b.BorcID
WHERE   b.Durum <> 'Odendi'
  AND   b.SonOdemeTarihi < @Bugun
ORDER BY GecikmeGunu DESC, AdSoyad;
GO

-- ##SORGU 14 | Şu anda yurt dışında görünen öğrenciler (son hareketi "Çıkış" olanlar)
/* İHTİYAÇ : Güvenlik, kapıdaki son kayda göre kimlerin dışarıda olduğunu görmek ister.
   YAPI    : İlişkili ALT SORGU (her öğrenci için en son hareket), MAX ile son hareket zamanı, INNER JOIN, WHERE
   BEKLENEN: 2 satır: Ahmet Şahin (izinli) ve Hakan Güneş (izinsiz gündüz çıkışı).
   NOT: Aynı saniyede iki hareket varsa büyük hareket numarası daha son girilen kaydı belirler. */
SELECT  CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad,
        b.BinaAdi,
        od.OdaNo,
        (SELECT MAX(g.HareketZamani)
         FROM   dbo.GirisCikis AS g
         WHERE  g.OgrenciID = o.OgrenciID) AS SonHareketZamani,
        (SELECT TOP 1 g.IzinID
         FROM   dbo.GirisCikis AS g
         WHERE  g.OgrenciID = o.OgrenciID
         ORDER BY g.HareketZamani DESC, g.HareketID DESC) AS DayanakIzinID
FROM    dbo.Ogrenciler AS o
        INNER JOIN dbo.Konaklamalar AS k  ON k.OgrenciID = o.OgrenciID AND k.CikisTarihi IS NULL
        INNER JOIN dbo.Yataklar     AS y  ON y.YatakID   = k.YatakID
        INNER JOIN dbo.Odalar       AS od ON od.OdaID    = y.OdaID
        INNER JOIN dbo.Binalar      AS b  ON b.BinaID    = od.BinaID
WHERE   (SELECT TOP 1 g.HareketTuru
         FROM   dbo.GirisCikis AS g
         WHERE  g.OgrenciID = o.OgrenciID
         ORDER BY g.HareketZamani DESC, g.HareketID DESC) = 'Cikis'
ORDER BY SonHareketZamani DESC;
GO
