/* =====================================================================
   DOSYA      : 03_OrnekVeriler.sql
   PROJE      : Yurt Yönetim Sistemi
   AMAÇ       : Tüm senaryoları test etmeye yetecek, birbiriyle TUTARLI
                örnek veriyi ekler.
   ÇALIŞTIRMA : 02_Tablolar.sql'den SONRA, 04_Sorgular.sql'den ÖNCE.
                Tablolar BOŞ olmalıdır (aksi halde dosya hata verip durur).
   VERİLER    : Kişi, kimlik ve iletişim alanları örnek kayıtlar içindir.
                Gerçek öğrenci ve personel bilgilerini depoya eklemeyin.
   ÖNEMLİ     : Bu dosya trigger'lar (06_Triggers.sql) oluşturulmadan ÖNCE
                çalışır. Bu yüzden Yataklar.Durum ve Borclar.Durum
                değerleri burada doğru hesaplanmış olarak ELLE yazılmıştır;
                trigger'lar sonradan aynı mantığı otomatik uygular.
   KİMLİKLER  : ID'ler IDENTITY_INSERT ile AÇIKÇA verilmiştir; böylece
                test dosyaları (08_Testler.sql) sabit ID'lere güvenebilir.

   "BUGÜN"    : Örnek veri 20.12.2026 tarihine göre kurgulanmıştır.

   ÖRNEK VERİ ÖZETİ
     3 üniversite, 11 bölüm, 3 bina, 10 oda, 27 yatak
     20 öğrenci (13 aktif konaklama, 6 kapanmış konaklama,
        ilk yerleşimini bekleyen 4 öğrenci: Selin, Büşra, Berk, Tuna)
     8 personel, 14 görev ataması
     56 borç, 45 ödeme (tam / kısmi / hiç ödeme yok)
     11 izin (onaylı / reddedilmiş / bekleyen / iptal), 22 giriş-çıkış
     5 ayrılma kaydı, 1 oda değişikliği
   ===================================================================== */

USE YurtYonetimDB;
GO
-- Bağlantı ayarlarını filtreli indekslerle uyumlu tutuyorum.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ARITHABORT ON;
GO

-- Güvenlik: tablolar boş değilse yanlışlıkla çift veri eklemeyelim.
IF EXISTS (SELECT 1 FROM dbo.Ogrenciler) OR EXISTS (SELECT 1 FROM dbo.Odalar)
BEGIN
    THROW 50001, N'Tablolar boş değil. Önce 02_Tablolar.sql dosyasını çalıştırın.', 1;
END
GO

-- 1) Üniversiteler
-- Testlerin hep aynı kişileri bulabilmesi için kimlik değerlerini burada açıkça veriyorum.
-- IDENTITY_INSERT OFF sonrasında otomatik numaralandırmaya dönülür.
SET IDENTITY_INSERT dbo.Universiteler ON;
INSERT INTO dbo.Universiteler (UniversiteID, UniversiteAdi) VALUES
    (1, N'Atatürk Üniversitesi'),
    (2, N'Erzurum Teknik Üniversitesi'),
    (3, N'Bayburt Üniversitesi');
SET IDENTITY_INSERT dbo.Universiteler OFF;
GO

-- 2) Bölümler
SET IDENTITY_INSERT dbo.Bolumler ON;
INSERT INTO dbo.Bolumler (BolumID, UniversiteID, BolumAdi) VALUES
    (1, 1, N'Bilgisayar Mühendisliği'),
    (2, 1, N'Yazılım Mühendisliği'),
    (3, 1, N'Hemşirelik'),
    (4, 1, N'Moleküler Biyoloji ve Genetik'),
    (5, 1, N'Hukuk'),
    (6, 1, N'Psikoloji'),
    (7, 1, N'Makine Mühendisliği'),
    (8, 2, N'Elektrik-Elektronik Mühendisliği'),
    (9, 2, N'İnşaat Mühendisliği'),
    (10, 2, N'Mimarlık'),
    (11, 3, N'Bilgisayar Mühendisliği');
SET IDENTITY_INSERT dbo.Bolumler OFF;
GO

-- 3) Binalar (A: kız, B ve C: erkek)
SET IDENTITY_INSERT dbo.Binalar ON;
INSERT INTO dbo.Binalar (BinaID, BinaAdi, BinaTuru, Adres, AktifMi) VALUES
    (1, N'A Blok', N'K', N'Yurt Kampüsü, Yakutiye / Erzurum', 1),
    (2, N'B Blok', N'E', N'Yurt Kampüsü, Yakutiye / Erzurum', 1),
    (3, N'C Blok', N'E', N'Yurt Kampüsü, Yakutiye / Erzurum', 1);
SET IDENTITY_INSERT dbo.Binalar OFF;
GO

-- 4) Ücret tarifeleri
SET IDENTITY_INSERT dbo.UcretTarifeleri ON;
INSERT INTO dbo.UcretTarifeleri (TarifeID, TarifeAdi, AylikUcret, Aciklama) VALUES
    (1, N'Tek Kişilik', 4500.00, N'Tek kişilik oda, özel banyo'),
    (2, N'2 Kişilik', 3200.00, N'İki kişilik oda'),
    (3, N'4 Kişilik', 2400.00, N'Dört kişilik standart oda');
SET IDENTITY_INSERT dbo.UcretTarifeleri OFF;
GO

-- 5) Görev tanımları
SET IDENTITY_INSERT dbo.Gorevler ON;
INSERT INTO dbo.Gorevler (GorevID, GorevAdi, Aciklama) VALUES
    (1, N'Yurt Müdürü', N'Yurdun genel yönetimi'),
    (2, N'Müdür Yardımcısı', N'Öğrenci işleri, izin onayı, yerleştirme'),
    (3, N'Güvenlik', N'Kapı kontrolü ve giriş-çıkış kaydı'),
    (4, N'Temizlik', N'Ortak alan ve oda temizliği'),
    (5, N'Muhasebe', N'Ücret tahsilatı ve makbuz işlemleri'),
    (6, N'Teknik Bakım', N'Tesisat, elektrik ve yatak/mobilya onarımı');
SET IDENTITY_INSERT dbo.Gorevler OFF;
GO

-- 6) Personeller (8. personel işten ayrılmıştır: AktifMi = 0)
SET IDENTITY_INSERT dbo.Personeller ON;
INSERT INTO dbo.Personeller (PersonelID, TCKimlikNo, Ad, Soyad, Telefon, Eposta, IseGirisTarihi, AktifMi) VALUES
    (1, N'20000000010', N'Hasan', N'Yücel', N'05301000001', N'hasan.yucel@yurt.example.com', '20180301', 1),
    (2, N'20000000028', N'Nermin', N'Aksu', N'05301000002', N'nermin.aksu@yurt.example.com', '20200907', 1),
    (3, N'20000000036', N'Rıza', N'Tekin', N'05301000003', N'riza.tekin@yurt.example.com', '20210215', 1),
    (4, N'20000000044', N'Kadir', N'Öner', N'05301000004', N'kadir.oner@yurt.example.com', '20220601', 1),
    (5, N'20000000052', N'Sevgi', N'Balcı', N'05301000005', N'sevgi.balci@yurt.example.com', '20191014', 1),
    (6, N'20000000060', N'Orhan', N'Sezer', N'05301000006', N'orhan.sezer@yurt.example.com', '20170109', 1),
    (7, N'20000000078', N'Gülay', N'Eren', N'05301000007', N'gulay.eren@yurt.example.com', '20230821', 1),
    (8, N'20000000086', N'Mahmut', N'Sarı', N'05301000008', N'mahmut.sari@yurt.example.com', '20190506', 0);
SET IDENTITY_INSERT dbo.Personeller OFF;
GO

-- 7) Personel görev atamaları (1, 4, 5 ve 7 numaralı personel birden fazla görev/binada çalışır)
-- Atama satırı sayısı kişi sayısından büyük olabilir. Bir çalışan birden fazla vardiyada çalışabilir.
SET IDENTITY_INSERT dbo.PersonelGorevleri ON;
INSERT INTO dbo.PersonelGorevleri (PersonelGorevID, PersonelID, GorevID, BinaID, Vardiya, BaslangicTarihi, BitisTarihi) VALUES
    (1, 1, 1, 1, N'Gunduz', '20180301', NULL),
    (2, 1, 1, 2, N'Gunduz', '20180301', NULL),
    (3, 1, 1, 3, N'Gunduz', '20180301', NULL),
    (4, 2, 2, 1, N'Gunduz', '20200907', NULL),
    (5, 2, 2, 2, N'Gunduz', '20200907', NULL),
    (6, 3, 3, 2, N'Gunduz', '20210215', NULL),
    (7, 4, 3, 2, N'Gece', '20220601', NULL),
    (8, 4, 6, 3, N'Gunduz', '20240108', NULL),
    (9, 5, 4, 1, N'Gunduz', '20191014', NULL),
    (10, 5, 4, 3, N'Gunduz', '20210901', NULL),
    (11, 6, 5, 1, N'Gunduz', '20170109', NULL),
    (12, 7, 3, 1, N'Aksam', '20230821', NULL),
    (13, 7, 3, 1, N'Gece', '20230821', NULL),
    (14, 8, 4, 2, N'Gunduz', '20190506', '20260831');
SET IDENTITY_INSERT dbo.PersonelGorevleri OFF;
GO

-- 8) Öğrenciler (Merve mezun olduğu için pasif: AktifMi = 0)
-- Öğrenci ve konaklama sayılarının farklı olması normal. Her öğrenci şu anda yurtta kalmıyor.
SET IDENTITY_INSERT dbo.Ogrenciler ON;
INSERT INTO dbo.Ogrenciler (OgrenciID, OgrenciNo, TCKimlikNo, Ad, Soyad, Cinsiyet, DogumTarihi, Telefon, Eposta, BolumID, Sinif, VeliAdSoyad, VeliTelefon, KayitTarihi, AktifMi) VALUES
    (1, N'20260001', N'10000007919', N'Ayşe', N'Demir', N'K', '20050314', N'05051000037', N'ayse.demir@ogr.example.edu.tr', 1, 2, N'Fadime Demir', N'05332000053', '20250901', 1),
    (2, N'20260002', N'10000015838', N'Elif', N'Kaya', N'K', '20040702', N'05051000074', N'elif.kaya@ogr.example.edu.tr', 2, 3, N'Hatice Kaya', N'05332000106', '20250901', 1),
    (3, N'20260003', N'10000023757', N'Zeynep', N'Yıldız', N'K', '20051123', N'05051000111', N'zeynep.yildiz@ogr.example.edu.tr', 3, 2, N'Songül Yıldız', N'05332000159', '20260901', 1),
    (4, N'20260004', N'10000031676', N'Fatma', N'Çelik', N'K', '20030130', N'05051000148', N'fatma.celik@ogr.example.edu.tr', 4, 4, N'Ayten Çelik', N'05332000212', '20240902', 1),
    (5, N'20260005', N'10000039595', N'Merve', N'Arslan', N'K', '20020509', N'05051000185', N'merve.arslan@ogr.example.edu.tr', 5, 4, N'Nuray Arslan', N'05332000265', '20250901', 0),
    (6, N'20260006', N'10000047514', N'Selin', N'Aydın', N'K', '20060217', N'05051000222', N'selin.aydin@ogr.example.edu.tr', 6, 1, N'Gül Aydın', N'05332000318', '20261210', 1),
    (7, N'20260007', N'10000055433', N'Büşra', N'Koç', N'K', '20060805', N'05051000259', N'busra.koc@ogr.example.edu.tr', 10, 1, N'Hülya Koç', N'05332000371', '20261211', 1),
    (8, N'20260008', N'10000063352', N'Mehmet', N'Öztürk', N'E', '20040418', N'05051000296', N'mehmet.ozturk@ogr.example.edu.tr', 1, 3, N'Ali Öztürk', N'05332000424', '20250901', 1),
    (9, N'20260009', N'10000071271', N'Ahmet', N'Şahin', N'E', '20040927', N'05051000333', N'ahmet.sahin@ogr.example.edu.tr', 2, 3, N'Hasan Şahin', N'05332000477', '20250901', 1),
    (10, N'20260010', N'10000079190', N'Mustafa', N'Doğan', N'E', '20031203', N'05051000370', N'mustafa.dogan@ogr.example.edu.tr', 8, 4, N'İbrahim Doğan', N'05332000530', '20240902', 1),
    (11, N'20260011', N'10000087109', N'Emre', N'Yılmaz', N'E', '20050621', N'05051000407', N'emre.yilmaz@ogr.example.edu.tr', 7, 2, N'Murat Yılmaz', N'05332000583', '20250901', 1),
    (12, N'20260012', N'10000095028', N'Burak', N'Kılıç', N'E', '20051008', N'05051000444', N'burak.kilic@ogr.example.edu.tr', 9, 2, N'Osman Kılıç', N'05332000636', '20250901', 1),
    (13, N'20260013', N'10000102947', N'Can', N'Aksoy', N'E', '20060112', N'05051000481', N'can.aksoy@ogr.example.edu.tr', 11, 1, N'Yaşar Aksoy', N'05332000689', '20260901', 1),
    (14, N'20260014', N'10000110866', N'Eren', N'Polat', N'E', '20050529', N'05051000518', N'eren.polat@ogr.example.edu.tr', 2, 2, N'Kemal Polat', N'05332000742', '20250901', 1),
    (15, N'20260015', N'10000118785', N'Hakan', N'Güneş', N'E', '20040307', N'05051000555', N'hakan.gunes@ogr.example.edu.tr', 5, 3, N'Recep Güneş', N'05332000795', '20260914', 1),
    (16, N'20260016', N'10000126704', N'Oğuz', N'Taş', N'E', '20050816', N'05051000592', N'oguz.tas@ogr.example.edu.tr', 4, 2, N'Süleyman Taş', N'05332000848', '20250901', 1),
    (17, N'20260017', N'10000134623', N'Kerem', N'Er', N'E', '20060425', N'05051000629', N'kerem.er@ogr.example.edu.tr', 7, 1, N'Tahsin Er', N'05332000901', '20260901', 1),
    (18, N'20260018', N'10000142542', N'Yusuf', N'Bulut', N'E', '20051219', N'05051000666', N'yusuf.bulut@ogr.example.edu.tr', 8, 2, N'Cemal Bulut', N'05332000954', '20260901', 1),
    (19, N'20260019', N'10000150461', N'Berk', N'Karaca', N'E', '20060603', N'05051000703', N'berk.karaca@ogr.example.edu.tr', 9, 1, N'Nihat Karaca', N'05332001007', '20261212', 1),
    (20, N'20260020', N'10000158380', N'Tuna', N'Erdem', N'E', '20060914', N'05051000740', N'tuna.erdem@ogr.example.edu.tr', 1, 1, N'Salih Erdem', N'05332001060', '20261214', 1);
SET IDENTITY_INSERT dbo.Ogrenciler OFF;
GO

-- 9) Odalar (kapasiteler: 1, 2 ve 4 kişilik)
SET IDENTITY_INSERT dbo.Odalar ON;
INSERT INTO dbo.Odalar (OdaID, BinaID, OdaNo, Kat, Kapasite, TarifeID, AktifMi) VALUES
    (1, 1, N'A101', 1, 2, 2, 1),
    (2, 1, N'A102', 1, 4, 3, 1),
    (3, 1, N'A201', 2, 1, 1, 1),
    (4, 1, N'A202', 2, 2, 2, 1),
    (5, 2, N'B101', 1, 4, 3, 1),
    (6, 2, N'B102', 1, 4, 3, 1),
    (7, 2, N'B201', 2, 2, 2, 1),
    (8, 2, N'B202', 2, 2, 2, 1),
    (9, 3, N'C101', 1, 2, 2, 1),
    (10, 3, N'C102', 1, 4, 3, 1);
SET IDENTITY_INSERT dbo.Odalar OFF;
GO

-- 10) Yataklar (Durum, aktif konaklamalara göre önceden hesaplanmıştır; C102 yatak 4 bakımda)
-- C102 odasının 4 numaralı yatağı bakımda. Sorgu 3 bu nedenle dört boş yer ama üç uygun yatak gösterir.
SET IDENTITY_INSERT dbo.Yataklar ON;
INSERT INTO dbo.Yataklar (YatakID, OdaID, YatakNo, Durum) VALUES
    (1, 1, 1, N'Dolu'),
    (2, 1, 2, N'Dolu'),
    (3, 2, 1, N'Dolu'),
    (4, 2, 2, N'Dolu'),
    (5, 2, 3, N'Bos'),
    (6, 2, 4, N'Bos'),
    (7, 3, 1, N'Bos'),
    (8, 4, 1, N'Bos'),
    (9, 4, 2, N'Bos'),
    (10, 5, 1, N'Dolu'),
    (11, 5, 2, N'Dolu'),
    (12, 5, 3, N'Dolu'),
    (13, 5, 4, N'Bos'),
    (14, 6, 1, N'Dolu'),
    (15, 6, 2, N'Dolu'),
    (16, 6, 3, N'Bos'),
    (17, 6, 4, N'Bos'),
    (18, 7, 1, N'Dolu'),
    (19, 7, 2, N'Dolu'),
    (20, 8, 1, N'Bos'),
    (21, 8, 2, N'Bos'),
    (22, 9, 1, N'Dolu'),
    (23, 9, 2, N'Dolu'),
    (24, 10, 1, N'Bos'),
    (25, 10, 2, N'Bos'),
    (26, 10, 3, N'Bos'),
    (27, 10, 4, N'Bakimda');
SET IDENTITY_INSERT dbo.Yataklar OFF;
GO

-- 11) Konaklamalar (CikisTarihi NULL olanlar AKTİF; geçmiş dönemler de tarihçe olarak durur)
-- Oda değişikliğinde yeni satır açıldığı için aynı öğrenci geçmişte birden fazla kez görünür.
SET IDENTITY_INSERT dbo.Konaklamalar ON;
INSERT INTO dbo.Konaklamalar (KonaklamaID, OgrenciID, YatakID, GirisTarihi, CikisTarihi, Aciklama) VALUES
    (1, 5, 7, '20250915', '20260630', N'2025-26 dönemi'),
    (2, 8, 18, '20250915', '20260630', N'2025-26 dönemi'),
    (3, 9, 11, '20250915', '20260630', N'2025-26 dönemi'),
    (4, 1, 1, '20260914', NULL, NULL),
    (5, 2, 2, '20260914', NULL, NULL),
    (6, 3, 3, '20261005', NULL, N'Ek yerleştirme'),
    (7, 4, 4, '20260914', NULL, NULL),
    (8, 8, 10, '20260914', NULL, NULL),
    (9, 9, 11, '20260914', NULL, NULL),
    (10, 10, 12, '20260914', NULL, NULL),
    (11, 11, 14, '20260914', NULL, NULL),
    (12, 12, 15, '20260914', NULL, NULL),
    (13, 13, 16, '20260914', '20261110', N'Oda değişikliği ile kapandı'),
    (14, 17, 17, '20260914', '20261102', N'Kendi isteğiyle ayrıldı'),
    (15, 15, 18, '20260920', NULL, NULL),
    (16, 13, 19, '20261110', NULL, N'Oda değişikliği ile açıldı'),
    (17, 14, 22, '20260914', NULL, NULL),
    (18, 16, 23, '20260914', NULL, NULL),
    (19, 18, 24, '20260914', '20261020', N'Disiplin nedeniyle ayrıldı');
SET IDENTITY_INSERT dbo.Konaklamalar OFF;
GO

-- 12) Oda değişiklikleri (Can: B102 yatak 3 -> B201 yatak 2)
-- Can'ın eski ve yeni konaklamaları aynı değişiklik kaydında birbirine bağlanıyor.
SET IDENTITY_INSERT dbo.OdaDegisiklikleri ON;
INSERT INTO dbo.OdaDegisiklikleri (DegisiklikID, EskiKonaklamaID, YeniKonaklamaID, DegisiklikTarihi, Neden, IslemYapanPersonelID) VALUES
    (1, 13, 16, '2026-11-10T14:30:00', N'Oda arkadaşı uyumsuzluğu; daha küçük odaya geçiş talebi', 2);
SET IDENTITY_INSERT dbo.OdaDegisiklikleri OFF;
GO

-- 13) Aylık borçlar (Eylül-Aralık 2026)
-- Önce borçları, sonra ödemeleri ekliyorum. Ödemenin işaret ettiği borç daha önce oluşmalı.
SET IDENTITY_INSERT dbo.Borclar ON;
INSERT INTO dbo.Borclar (BorcID, KonaklamaID, Donem, Tutar, SonOdemeTarihi, Durum) VALUES
    (1, 4, '20260901', 3200.00, '20260915', N'Odendi'),
    (2, 4, '20261001', 3200.00, '20261015', N'Odendi'),
    (3, 4, '20261101', 3200.00, '20261115', N'Odendi'),
    (4, 4, '20261201', 3200.00, '20261215', N'Odendi'),
    (5, 5, '20260901', 3200.00, '20260915', N'Odendi'),
    (6, 5, '20261001', 3200.00, '20261015', N'Odendi'),
    (7, 5, '20261101', 3200.00, '20261115', N'Odendi'),
    (8, 5, '20261201', 3200.00, '20261215', N'Odendi'),
    (9, 6, '20261001', 2400.00, '20261015', N'Odendi'),
    (10, 6, '20261101', 2400.00, '20261115', N'Odendi'),
    (11, 6, '20261201', 2400.00, '20261215', N'Odenmedi'),
    (12, 7, '20260901', 2400.00, '20260915', N'Odendi'),
    (13, 7, '20261001', 2400.00, '20261015', N'Odendi'),
    (14, 7, '20261101', 2400.00, '20261115', N'Kismi'),
    (15, 7, '20261201', 2400.00, '20261215', N'Odenmedi'),
    (16, 8, '20260901', 2400.00, '20260915', N'Odendi'),
    (17, 8, '20261001', 2400.00, '20261015', N'Odendi'),
    (18, 8, '20261101', 2400.00, '20261115', N'Odendi'),
    (19, 8, '20261201', 2400.00, '20261215', N'Odendi'),
    (20, 9, '20260901', 2400.00, '20260915', N'Odendi'),
    (21, 9, '20261001', 2400.00, '20261015', N'Odendi'),
    (22, 9, '20261101', 2400.00, '20261115', N'Odendi'),
    (23, 9, '20261201', 2400.00, '20261215', N'Odendi'),
    (24, 10, '20260901', 2400.00, '20260915', N'Odendi'),
    (25, 10, '20261001', 2400.00, '20261015', N'Odendi'),
    (26, 10, '20261101', 2400.00, '20261115', N'Odendi'),
    (27, 10, '20261201', 2400.00, '20261215', N'Odenmedi'),
    (28, 11, '20260901', 2400.00, '20260915', N'Odendi'),
    (29, 11, '20261001', 2400.00, '20261015', N'Odendi'),
    (30, 11, '20261101', 2400.00, '20261115', N'Odendi'),
    (31, 11, '20261201', 2400.00, '20261215', N'Odenmedi'),
    (32, 12, '20260901', 2400.00, '20260915', N'Odendi'),
    (33, 12, '20261001', 2400.00, '20261015', N'Kismi'),
    (34, 12, '20261101', 2400.00, '20261115', N'Odenmedi'),
    (35, 12, '20261201', 2400.00, '20261215', N'Odenmedi'),
    (36, 13, '20260901', 2400.00, '20260915', N'Odendi'),
    (37, 13, '20261001', 2400.00, '20261015', N'Odendi'),
    (38, 13, '20261101', 2400.00, '20261115', N'Odendi'),
    (39, 14, '20260901', 2400.00, '20260915', N'Odendi'),
    (40, 14, '20261001', 2400.00, '20261015', N'Odendi'),
    (41, 14, '20261101', 2400.00, '20261115', N'Odendi'),
    (42, 15, '20260901', 3200.00, '20260915', N'Odendi'),
    (43, 15, '20261001', 3200.00, '20261015', N'Odendi'),
    (44, 15, '20261101', 3200.00, '20261115', N'Odendi'),
    (45, 15, '20261201', 3200.00, '20261215', N'Odenmedi'),
    (46, 16, '20261201', 3200.00, '20261215', N'Kismi'),
    (47, 17, '20260901', 3200.00, '20260915', N'Odendi'),
    (48, 17, '20261001', 3200.00, '20261015', N'Odendi'),
    (49, 17, '20261101', 3200.00, '20261115', N'Odendi'),
    (50, 17, '20261201', 3200.00, '20261215', N'Odendi'),
    (51, 18, '20260901', 3200.00, '20260915', N'Odenmedi'),
    (52, 18, '20261001', 3200.00, '20261015', N'Odenmedi'),
    (53, 18, '20261101', 3200.00, '20261115', N'Odenmedi'),
    (54, 18, '20261201', 3200.00, '20261215', N'Odenmedi'),
    (55, 19, '20260901', 2400.00, '20260915', N'Odendi'),
    (56, 19, '20261001', 2400.00, '20261015', N'Odendi');
SET IDENTITY_INSERT dbo.Borclar OFF;
GO

-- 14) Ödemeler (tam, kısmi ve hiç ödeme yapılmayan borçlar var)
-- Toplam 45 ödeme var. Borç satırını tekrar saymamak için 4. sorguda önce taksitleri topluyorum.
SET IDENTITY_INSERT dbo.Odemeler ON;
INSERT INTO dbo.Odemeler (OdemeID, BorcID, Tutar, OdemeTarihi, OdemeYontemi, MakbuzNo, AlanPersonelID) VALUES
    (1, 1, 3200.00, '2026-09-16T09:00:00', N'Nakit', N'MKB-2026-0001', 6),
    (2, 2, 3200.00, '2026-10-06T10:07:00', N'Havale', N'MKB-2026-0002', 6),
    (3, 3, 3200.00, '2026-11-06T11:14:00', N'KrediKarti', N'MKB-2026-0003', 6),
    (4, 4, 3200.00, '2026-12-06T12:21:00', N'Havale', N'MKB-2026-0004', 6),
    (5, 5, 3200.00, '2026-09-16T13:28:00', N'Nakit', N'MKB-2026-0005', 6),
    (6, 6, 3200.00, '2026-10-06T14:35:00', N'Havale', N'MKB-2026-0006', 6),
    (7, 7, 3200.00, '2026-11-06T15:42:00', N'KrediKarti', N'MKB-2026-0007', 6),
    (8, 8, 3200.00, '2026-12-06T16:49:00', N'Havale', N'MKB-2026-0008', 6),
    (9, 9, 2400.00, '2026-10-07T09:56:00', N'Nakit', N'MKB-2026-0009', 6),
    (10, 10, 2400.00, '2026-11-06T10:03:00', N'Havale', N'MKB-2026-0010', 6),
    (11, 12, 2400.00, '2026-09-16T11:10:00', N'KrediKarti', N'MKB-2026-0011', 6),
    (12, 13, 2400.00, '2026-10-06T12:17:00', N'Havale', N'MKB-2026-0012', 6),
    (13, 14, 1200.00, '2026-11-06T13:24:00', N'Nakit', N'MKB-2026-0013', 6),
    (14, 16, 2400.00, '2026-09-16T14:31:00', N'Havale', N'MKB-2026-0014', 6),
    (15, 17, 2400.00, '2026-10-06T15:38:00', N'KrediKarti', N'MKB-2026-0015', 6),
    (16, 18, 2400.00, '2026-11-06T16:45:00', N'Havale', N'MKB-2026-0016', 6),
    (17, 19, 2400.00, '2026-12-06T09:52:00', N'Nakit', N'MKB-2026-0017', 6),
    (18, 20, 2400.00, '2026-09-16T10:59:00', N'Havale', N'MKB-2026-0018', 6),
    (19, 21, 2400.00, '2026-10-06T11:06:00', N'KrediKarti', N'MKB-2026-0019', 6),
    (20, 22, 2400.00, '2026-11-06T12:13:00', N'Havale', N'MKB-2026-0020', 6),
    (21, 23, 2400.00, '2026-12-06T13:20:00', N'Nakit', N'MKB-2026-0021', 6),
    (22, 24, 2400.00, '2026-09-16T14:27:00', N'Havale', N'MKB-2026-0022', 6),
    (23, 25, 2400.00, '2026-10-06T15:34:00', N'KrediKarti', N'MKB-2026-0023', 6),
    (24, 26, 2400.00, '2026-11-06T16:41:00', N'Havale', N'MKB-2026-0024', 6),
    (25, 28, 2400.00, '2026-09-16T09:48:00', N'Nakit', N'MKB-2026-0025', 6),
    (26, 29, 2400.00, '2026-10-06T10:55:00', N'Havale', N'MKB-2026-0026', 6),
    (27, 30, 2400.00, '2026-11-06T11:02:00', N'KrediKarti', N'MKB-2026-0027', 6),
    (28, 32, 2400.00, '2026-09-16T12:09:00', N'Havale', N'MKB-2026-0028', 6),
    (29, 33, 1000.00, '2026-10-06T13:16:00', N'Nakit', N'MKB-2026-0029', 6),
    (30, 36, 2400.00, '2026-09-16T14:23:00', N'Havale', N'MKB-2026-0030', 6),
    (31, 37, 2400.00, '2026-10-06T15:30:00', N'KrediKarti', N'MKB-2026-0031', 6),
    (32, 38, 2400.00, '2026-11-06T16:37:00', N'Havale', N'MKB-2026-0032', 6),
    (33, 39, 2400.00, '2026-09-16T09:44:00', N'Nakit', N'MKB-2026-0033', 6),
    (34, 40, 2400.00, '2026-10-06T10:51:00', N'Havale', N'MKB-2026-0034', 6),
    (35, 41, 2400.00, '2026-11-06T11:58:00', N'KrediKarti', N'MKB-2026-0035', 6),
    (36, 42, 3200.00, '2026-09-22T12:05:00', N'Havale', N'MKB-2026-0036', 6),
    (37, 43, 3200.00, '2026-10-06T13:12:00', N'Nakit', N'MKB-2026-0037', 6),
    (38, 44, 3200.00, '2026-11-06T14:19:00', N'Havale', N'MKB-2026-0038', 6),
    (39, 46, 1600.00, '2026-12-06T15:26:00', N'KrediKarti', N'MKB-2026-0039', 6),
    (40, 47, 3200.00, '2026-09-16T16:33:00', N'Havale', N'MKB-2026-0040', 6),
    (41, 48, 3200.00, '2026-10-06T09:40:00', N'Nakit', N'MKB-2026-0041', 6),
    (42, 49, 3200.00, '2026-11-06T10:47:00', N'Havale', N'MKB-2026-0042', 6),
    (43, 50, 3200.00, '2026-12-06T11:54:00', N'KrediKarti', N'MKB-2026-0043', 6),
    (44, 55, 2400.00, '2026-09-16T12:01:00', N'Havale', N'MKB-2026-0044', 6),
    (45, 56, 2400.00, '2026-10-06T13:08:00', N'Nakit', N'MKB-2026-0045', 6);
SET IDENTITY_INSERT dbo.Odemeler OFF;
GO

-- 15) İzinler (Onaylandi / Reddedildi / Beklemede / Iptal)
-- Onay, ret, iptal ve bekleme durumlarını farklı kayıtlarla örneklendirdim.
SET IDENTITY_INSERT dbo.Izinler ON;
INSERT INTO dbo.Izinler (IzinID, OgrenciID, IzinTuru, BaslangicTarihi, BitisTarihi, Neden, Durum, TalepTarihi, OnaylayanPersonelID) VALUES
    (1, 1, N'HaftaSonu', '2026-12-11T14:00:00', '2026-12-13T20:00:00', N'Ailesini ziyaret', N'Onaylandi', '2026-12-09T10:00:00', 2),
    (2, 8, N'Gunluk', '2026-12-15T08:00:00', '2026-12-15T23:30:00', N'Hastane randevusu', N'Onaylandi', '2026-12-14T16:00:00', 2),
    (3, 9, N'Mazeret', '2026-12-18T17:00:00', '2026-12-21T20:00:00', N'Ailevi mazeret', N'Onaylandi', '2026-12-17T11:00:00', 1),
    (4, 14, N'Gunluk', '2026-12-19T23:00:00', '2026-12-20T09:00:00', N'Gece nöbeti, arkadaşının evinde ders çalışma', N'Onaylandi', '2026-12-19T15:00:00', 2),
    (5, 3, N'Saglik', '2026-12-22T09:00:00', '2026-12-23T18:00:00', N'Diş tedavisi', N'Beklemede', '2026-12-20T09:30:00', NULL),
    (6, 2, N'HaftaSonu', '2026-12-25T12:00:00', '2026-12-27T20:00:00', N'Yılbaşı öncesi memleket ziyareti', N'Beklemede', '2026-12-19T18:00:00', NULL),
    (7, 12, N'Gunluk', '2026-12-12T09:00:00', '2026-12-12T23:00:00', N'Şehir dışı gezi', N'Reddedildi', '2026-12-11T20:00:00', 2),
    (8, 4, N'Mazeret', '2026-11-20T08:00:00', '2026-11-22T20:00:00', N'Belirtilen sebep yetersiz', N'Reddedildi', '2026-11-19T12:00:00', 1),
    (9, 11, N'HaftaSonu', '2026-11-27T09:00:00', '2026-11-29T20:00:00', N'Ailesini ziyaret', N'Onaylandi', '2026-11-25T14:00:00', 2),
    (10, 10, N'Gunluk', '2026-12-05T08:00:00', '2026-12-05T22:00:00', N'Vazgeçti', N'Iptal', '2026-12-04T10:00:00', NULL),
    (11, 15, N'Mazeret', '2026-12-23T08:00:00', '2026-12-30T20:00:00', N'Yıl sonu ailevi sebep', N'Onaylandi', '2026-12-18T09:00:00', 1);
SET IDENTITY_INSERT dbo.Izinler OFF;
GO

-- 16) Giriş-çıkış hareketleri (Ahmet ve Hakan şu an yurt dışında)
-- 14. sorgu son hareketi bulur. Bir öğrencinin geçmişte çıkmış olması tek başına yeterli değildir.
SET IDENTITY_INSERT dbo.GirisCikis ON;
INSERT INTO dbo.GirisCikis (HareketID, OgrenciID, HareketTuru, HareketZamani, IzinID, KaydedenPersonelID, Aciklama) VALUES
    (1, 11, N'Cikis', '2026-11-27T10:00:00', 9, 3, NULL),
    (2, 11, N'Giris', '2026-11-29T18:45:00', NULL, 3, NULL),
    (3, 1, N'Cikis', '2026-12-11T14:20:00', 1, 7, NULL),
    (4, 1, N'Giris', '2026-12-13T19:40:00', NULL, 7, NULL),
    (5, 8, N'Cikis', '2026-12-15T08:30:00', 2, 3, NULL),
    (6, 8, N'Giris', '2026-12-15T22:10:00', NULL, 4, NULL),
    (7, 12, N'Cikis', '2026-12-16T13:00:00', NULL, 3, NULL),
    (8, 12, N'Giris', '2026-12-16T20:30:00', NULL, 3, NULL),
    (9, 2, N'Cikis', '2026-12-17T09:00:00', NULL, 7, NULL),
    (10, 2, N'Giris', '2026-12-17T18:30:00', NULL, 7, NULL),
    (11, 4, N'Cikis', '2026-12-18T08:15:00', NULL, 7, NULL),
    (12, 9, N'Cikis', '2026-12-18T17:10:00', 3, 3, NULL),
    (13, 4, N'Giris', '2026-12-18T17:45:00', NULL, 7, NULL),
    (14, 13, N'Cikis', '2026-12-19T09:30:00', NULL, 3, NULL),
    (15, 10, N'Cikis', '2026-12-19T10:00:00', NULL, 3, NULL),
    (16, 13, N'Giris', '2026-12-19T19:00:00', NULL, 3, NULL),
    (17, 10, N'Giris', '2026-12-19T21:00:00', NULL, 3, NULL),
    (18, 14, N'Cikis', '2026-12-19T23:30:00', 4, 4, NULL),
    (19, 14, N'Giris', '2026-12-20T07:15:00', NULL, 4, NULL),
    (20, 3, N'Cikis', '2026-12-20T09:10:00', NULL, 7, NULL),
    (21, 15, N'Cikis', '2026-12-20T11:00:00', NULL, 3, NULL),
    (22, 3, N'Giris', '2026-12-20T16:20:00', NULL, 7, NULL);
SET IDENTITY_INSERT dbo.GirisCikis OFF;
GO

-- 17) Yurttan ayrılma kayıtları
-- Ayrılma kayıtları önceki konaklamalara bağlı. Öğrenciyi silmeden yurttan ayrılışı saklıyorum.
SET IDENTITY_INSERT dbo.AyrilmaKayitlari ON;
INSERT INTO dbo.AyrilmaKayitlari (AyrilmaID, KonaklamaID, AyrilmaTarihi, AyrilmaNedeni, Aciklama, OdaTeslimEdildiMi, IslemYapanPersonelID) VALUES
    (1, 1, '20260630', N'Mezuniyet', N'Mezun oldu, odasını teslim etti', 1, 2),
    (2, 2, '20260630', N'DonemSonu', N'Dönem sonu çıkışı; ertesi yıl yeniden başvurdu', 1, 2),
    (3, 3, '20260630', N'DonemSonu', N'Dönem sonu çıkışı; ertesi yıl yeniden başvurdu', 1, 2),
    (4, 14, '20261102', N'KendiIstegi', N'Başka şehre nakil', 1, 2),
    (5, 19, '20261020', N'Disiplin', N'Disiplin kurulu kararı', 1, 1);
SET IDENTITY_INSERT dbo.AyrilmaKayitlari OFF;
GO

-- 18) IslemGecmisi bilerek BOŞ bırakıldı: trigger'lar (06_Triggers.sql) çalışınca dolacak.

/* ---------------------------------------------------------------------
   DOĞRULAMA SORGULARI: Yükleme sonrası tabloların satır sayıları.
   --------------------------------------------------------------------- */
SELECT N'Universiteler' AS Tablo, COUNT(*) AS Satir FROM dbo.Universiteler UNION ALL
SELECT N'Bolumler', COUNT(*) FROM dbo.Bolumler UNION ALL
SELECT N'Binalar', COUNT(*) FROM dbo.Binalar UNION ALL
SELECT N'UcretTarifeleri', COUNT(*) FROM dbo.UcretTarifeleri UNION ALL
SELECT N'Gorevler', COUNT(*) FROM dbo.Gorevler UNION ALL
SELECT N'Personeller', COUNT(*) FROM dbo.Personeller UNION ALL
SELECT N'PersonelGorevleri', COUNT(*) FROM dbo.PersonelGorevleri UNION ALL
SELECT N'Ogrenciler', COUNT(*) FROM dbo.Ogrenciler UNION ALL
SELECT N'Odalar', COUNT(*) FROM dbo.Odalar UNION ALL
SELECT N'Yataklar', COUNT(*) FROM dbo.Yataklar UNION ALL
SELECT N'Konaklamalar', COUNT(*) FROM dbo.Konaklamalar UNION ALL
SELECT N'OdaDegisiklikleri', COUNT(*) FROM dbo.OdaDegisiklikleri UNION ALL
SELECT N'Borclar', COUNT(*) FROM dbo.Borclar UNION ALL
SELECT N'Odemeler', COUNT(*) FROM dbo.Odemeler UNION ALL
SELECT N'Izinler', COUNT(*) FROM dbo.Izinler UNION ALL
SELECT N'GirisCikis', COUNT(*) FROM dbo.GirisCikis UNION ALL
SELECT N'AyrilmaKayitlari', COUNT(*) FROM dbo.AyrilmaKayitlari UNION ALL
SELECT N'IslemGecmisi', COUNT(*) FROM dbo.IslemGecmisi;
GO

-- Tutarlılık kontrolü: Yataklar.Durum ile aktif konaklamalar çelişiyor mu? (Beklenen: 0 satır)
SELECT y.YatakID, y.Durum
FROM dbo.Yataklar AS y
WHERE (y.Durum = 'Dolu' AND NOT EXISTS (SELECT 1 FROM dbo.Konaklamalar k WHERE k.YatakID = y.YatakID AND k.CikisTarihi IS NULL))
   OR (y.Durum = 'Bos'  AND     EXISTS (SELECT 1 FROM dbo.Konaklamalar k WHERE k.YatakID = y.YatakID AND k.CikisTarihi IS NULL));
GO

-- Tutarlılık kontrolü: Borclar.Durum ile ödeme toplamları çelişiyor mu? (Beklenen: 0 satır)
SELECT b.BorcID, b.Durum, b.Tutar, ISNULL(SUM(o.Tutar), 0) AS Odenen
FROM dbo.Borclar AS b
LEFT JOIN dbo.Odemeler AS o ON o.BorcID = b.BorcID
GROUP BY b.BorcID, b.Durum, b.Tutar
HAVING b.Durum <> CASE WHEN ISNULL(SUM(o.Tutar), 0) = 0 THEN 'Odenmedi'
                       WHEN ISNULL(SUM(o.Tutar), 0) < b.Tutar THEN 'Kismi' ELSE 'Odendi' END;
GO

PRINT N'03_OrnekVeriler.sql: örnek veriler yüklendi.';
GO
