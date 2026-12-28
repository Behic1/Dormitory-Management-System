/* =====================================================================
   DOSYA      : 02_Tablolar.sql
   PROJE      : Yurt Yönetim Sistemi
   DBMS       : Microsoft SQL Server (T-SQL)
   AMAÇ       : Tüm tabloları, kısıtlamaları (PK, FK, UNIQUE, CHECK,
                DEFAULT, NOT NULL) ve indeksleri oluşturur.
   ÇALIŞTIRMA : 01_Veritabani.sql'den SONRA çalıştırılır.
                Dosya tekrar çalıştırılabilir: önce tabloları siler
                (bağımlılığın tersi sırayla), sonra yeniden oluşturur.
                DİKKAT: Çalıştırıldığında YurtYonetimDB içindeki tüm
                tablo verileri silinir.

   OLUŞTURMA SIRASI (Foreign Key bağımlılığına göre):
     1 Universiteler   2 Bolumler        3 Binalar        4 UcretTarifeleri
     5 Gorevler        6 Personeller     7 PersonelGorevleri
     8 Ogrenciler      9 Odalar         10 Yataklar      11 Konaklamalar
    12 OdaDegisiklikleri 13 Borclar     14 Odemeler      15 Izinler
    16 GirisCikis     17 AyrilmaKayitlari  18 IslemGecmisi

   İSİMLENDİRME STANDARDI (tüm proje boyunca sabit):
     Tablo     : PascalCase, çoğul, Türkçe karaktersiz   (Ogrenciler)
     Kolon     : PascalCase                               (OgrenciID)
     PK        : PK_<Tablo>
     FK        : FK_<Tablo>_<ReferansTablo>[_<Kolon>]
     UNIQUE    : UQ_<Tablo>_<Kolon(lar)>
     CHECK     : CK_<Tablo>_<Kural>
     DEFAULT   : DF_<Tablo>_<Kolon>
     İndeks    : IX_<Tablo>_<Kolon>  /  UX_ (unique)
   ===================================================================== */

USE YurtYonetimDB;
GO
-- Bağlantı ayarlarını filtreli indekslerle uyumlu tutuyorum.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ARITHABORT ON;
GO

/* ---------------------------------------------------------------------
   0) Eski tabloları sil (FK bağımlılığının tersi sırayla)
   --------------------------------------------------------------------- */
-- Uyarı: Buradan itibaren mevcut proje tabloları ve kayıtları silinir.
-- Önce bağlı tabloları kaldırıyorum. Örneğin ödemeler dururken borç tablosunu silemem.
DROP SEQUENCE IF EXISTS dbo.seq_MakbuzNo;
DROP TABLE IF EXISTS dbo.IslemGecmisi;
DROP TABLE IF EXISTS dbo.AyrilmaKayitlari;
DROP TABLE IF EXISTS dbo.GirisCikis;
DROP TABLE IF EXISTS dbo.Izinler;
DROP TABLE IF EXISTS dbo.Odemeler;
DROP TABLE IF EXISTS dbo.Borclar;
DROP TABLE IF EXISTS dbo.OdaDegisiklikleri;
DROP TABLE IF EXISTS dbo.Konaklamalar;
DROP TABLE IF EXISTS dbo.Yataklar;
DROP TABLE IF EXISTS dbo.Odalar;
DROP TABLE IF EXISTS dbo.Ogrenciler;
DROP TABLE IF EXISTS dbo.PersonelGorevleri;
DROP TABLE IF EXISTS dbo.Personeller;
DROP TABLE IF EXISTS dbo.Gorevler;
DROP TABLE IF EXISTS dbo.UcretTarifeleri;
DROP TABLE IF EXISTS dbo.Binalar;
DROP TABLE IF EXISTS dbo.Bolumler;
DROP TABLE IF EXISTS dbo.Universiteler;
GO

/* ---------------------------------------------------------------------
   1) Universiteler
   Amaç: Üniversite adını her öğrenci satırında tekrar yazmamak (3NF).
   --------------------------------------------------------------------- */
-- IDENTITY(1,1) ilk sayıyı 1 yapar, her yeni kayıtta bir artırır. Benzersizliği PK sağlar.
CREATE TABLE dbo.Universiteler
(
    UniversiteID   INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Universiteler PRIMARY KEY,
    UniversiteAdi  NVARCHAR(150)      NOT NULL CONSTRAINT UQ_Universiteler_UniversiteAdi UNIQUE
);
GO

/* ---------------------------------------------------------------------
   2) Bolumler
   Bir bölüm bir üniversiteye aittir (1 üniversite -> N bölüm).
   --------------------------------------------------------------------- */
-- Üniversite adını bölüm satırına kopyalamıyorum. UniversiteID ile asıl kayda ulaşıyorum.
CREATE TABLE dbo.Bolumler
(
    BolumID        INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Bolumler PRIMARY KEY,
    UniversiteID   INT                NOT NULL CONSTRAINT FK_Bolumler_Universiteler REFERENCES dbo.Universiteler(UniversiteID),
    BolumAdi       NVARCHAR(150)      NOT NULL,
    -- Bir üniversitede aynı bölüm adı bir kez geçer. Başka üniversitede aynı ad kullanılabilir.
    CONSTRAINT UQ_Bolumler_UniversiteID_BolumAdi UNIQUE (UniversiteID, BolumAdi)
);
GO

/* ---------------------------------------------------------------------
   3) Binalar
   Yurdun blokları. BinaTuru: K = Kız yurdu, E = Erkek yurdu.
   --------------------------------------------------------------------- */
-- Bina türünü burada tuttuğum için her odada tekrar girmeme gerek yok.
CREATE TABLE dbo.Binalar
(
    BinaID     INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Binalar PRIMARY KEY,
    BinaAdi    NVARCHAR(50)       NOT NULL CONSTRAINT UQ_Binalar_BinaAdi UNIQUE,
    BinaTuru   CHAR(1)            NOT NULL CONSTRAINT CK_Binalar_BinaTuru CHECK (BinaTuru IN ('K','E')),
    Adres      NVARCHAR(250)      NULL,
    AktifMi    BIT                NOT NULL CONSTRAINT DF_Binalar_AktifMi DEFAULT (1)
);
GO

/* ---------------------------------------------------------------------
   4) UcretTarifeleri
   Oda tipine göre aylık ücret. Ücret odada değil tarifede tutulur;
   böylece her odaya fiyat yazmak (tekrar) gerekmez.
   --------------------------------------------------------------------- */
-- Güncel fiyat burada. Daha önce çıkarılan borcun tutarı Borclar tablosunda korunur.
CREATE TABLE dbo.UcretTarifeleri
(
    TarifeID    INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_UcretTarifeleri PRIMARY KEY,
    TarifeAdi   NVARCHAR(60)       NOT NULL CONSTRAINT UQ_UcretTarifeleri_TarifeAdi UNIQUE,
    AylikUcret  DECIMAL(10,2)      NOT NULL CONSTRAINT CK_UcretTarifeleri_AylikUcret CHECK (AylikUcret > 0),
    Aciklama    NVARCHAR(200)      NULL
);
GO

/* ---------------------------------------------------------------------
   5) Gorevler
   Görev TANIMLARI (Güvenlik, Temizlik, Yurt Müdürü ...).
   --------------------------------------------------------------------- */
-- Görev adını bir kez tanımlıyorum. Kimin hangi işi yaptığı atama tablosunda.
CREATE TABLE dbo.Gorevler
(
    GorevID    INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Gorevler PRIMARY KEY,
    GorevAdi   NVARCHAR(60)       NOT NULL CONSTRAINT UQ_Gorevler_GorevAdi UNIQUE,
    Aciklama   NVARCHAR(200)      NULL
);
GO

/* ---------------------------------------------------------------------
   6) Personeller
   --------------------------------------------------------------------- */
-- Personel işten ayrıldığında eski işlemlerdeki adı kaybolmasın diye AktifMi kullanıyorum.
CREATE TABLE dbo.Personeller
(
    PersonelID     INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Personeller PRIMARY KEY,
    TCKimlikNo     CHAR(11)           NOT NULL CONSTRAINT CK_Personeller_TCKimlikNo CHECK (TCKimlikNo NOT LIKE '%[^0-9]%' AND TCKimlikNo NOT LIKE '0%'),
    Ad             NVARCHAR(50)       NOT NULL,
    Soyad          NVARCHAR(50)       NOT NULL,
    Telefon        VARCHAR(15)        NOT NULL CONSTRAINT CK_Personeller_Telefon CHECK (LEN(Telefon) BETWEEN 10 AND 15 AND Telefon NOT LIKE '%[^0-9]%'),
    Eposta         VARCHAR(100)       NOT NULL CONSTRAINT CK_Personeller_Eposta CHECK (Eposta LIKE '%_@_%._%'),
    IseGirisTarihi DATE               NOT NULL CONSTRAINT DF_Personeller_IseGirisTarihi DEFAULT (CAST(GETDATE() AS DATE)),
    AktifMi        BIT                NOT NULL CONSTRAINT DF_Personeller_AktifMi DEFAULT (1),
    CONSTRAINT UQ_Personeller_TCKimlikNo UNIQUE (TCKimlikNo),
    CONSTRAINT UQ_Personeller_Eposta     UNIQUE (Eposta)
);
GO

/* ---------------------------------------------------------------------
   7) PersonelGorevleri  (Personeller N-N Gorevler, + Bina + Vardiya)
   Bir personel birden fazla görevde çalışabilir; bir görevi birden
   fazla personel yapabilir. BitisTarihi NULL ise görev devam ediyor.
   --------------------------------------------------------------------- */
-- Bu ara tablo çoktan çoğa ilişkiyi çözüyor. Aynı kişi farklı binalarda görev alabilir.
CREATE TABLE dbo.PersonelGorevleri
(
    PersonelGorevID  INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_PersonelGorevleri PRIMARY KEY,
    PersonelID       INT                NOT NULL CONSTRAINT FK_PersonelGorevleri_Personeller REFERENCES dbo.Personeller(PersonelID),
    GorevID          INT                NOT NULL CONSTRAINT FK_PersonelGorevleri_Gorevler REFERENCES dbo.Gorevler(GorevID),
    BinaID           INT                NOT NULL CONSTRAINT FK_PersonelGorevleri_Binalar REFERENCES dbo.Binalar(BinaID),
    Vardiya          VARCHAR(10)        NOT NULL CONSTRAINT CK_PersonelGorevleri_Vardiya CHECK (Vardiya IN ('Gunduz','Aksam','Gece')),
    BaslangicTarihi  DATE               NOT NULL CONSTRAINT DF_PersonelGorevleri_BaslangicTarihi DEFAULT (CAST(GETDATE() AS DATE)),
    BitisTarihi      DATE               NULL,
    CONSTRAINT CK_PersonelGorevleri_Tarihler CHECK (BitisTarihi IS NULL OR BitisTarihi >= BaslangicTarihi),
    -- Birincil anahtar tek alan. Alttaki beşli UNIQUE ise aynı atamanın tekrarını önler.
    CONSTRAINT UQ_PersonelGorevleri_Atama UNIQUE (PersonelID, GorevID, BinaID, Vardiya, BaslangicTarihi)
);
GO

/* ---------------------------------------------------------------------
   8) Ogrenciler
   AktifMi = 0 -> "soft delete" (pasif öğrenci). Kayıt fiziksel silinmez;
   böylece geçmiş konaklama ve ödeme kayıtları korunur.
   Üniversite bilgisi BolumID üzerinden bulunur (UniversiteID burada
   tutulmaz; aksi halde geçişli bağımlılık oluşurdu).
   --------------------------------------------------------------------- */
-- Öğrenci kayıtlı olsa da henüz bir yatağı olmayabilir. Konaklama ayrı tutuluyor.
CREATE TABLE dbo.Ogrenciler
(
    OgrenciID    INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Ogrenciler PRIMARY KEY,
    OgrenciNo    VARCHAR(20)        NOT NULL,
    TCKimlikNo   CHAR(11)           NOT NULL CONSTRAINT CK_Ogrenciler_TCKimlikNo CHECK (TCKimlikNo NOT LIKE '%[^0-9]%' AND TCKimlikNo NOT LIKE '0%'),
    Ad           NVARCHAR(50)       NOT NULL,
    Soyad        NVARCHAR(50)       NOT NULL,
    Cinsiyet     CHAR(1)            NOT NULL CONSTRAINT CK_Ogrenciler_Cinsiyet CHECK (Cinsiyet IN ('K','E')),
    DogumTarihi  DATE               NOT NULL CONSTRAINT CK_Ogrenciler_DogumTarihi CHECK (DogumTarihi >= '19500101'),
    Telefon      VARCHAR(15)        NOT NULL CONSTRAINT CK_Ogrenciler_Telefon CHECK (LEN(Telefon) BETWEEN 10 AND 15 AND Telefon NOT LIKE '%[^0-9]%'),
    Eposta       VARCHAR(100)       NOT NULL CONSTRAINT CK_Ogrenciler_Eposta CHECK (Eposta LIKE '%_@_%._%'),
    BolumID      INT                NOT NULL CONSTRAINT FK_Ogrenciler_Bolumler REFERENCES dbo.Bolumler(BolumID),
    Sinif        TINYINT            NOT NULL CONSTRAINT CK_Ogrenciler_Sinif CHECK (Sinif BETWEEN 0 AND 6),
    VeliAdSoyad  NVARCHAR(100)      NOT NULL,
    VeliTelefon  VARCHAR(15)        NOT NULL CONSTRAINT CK_Ogrenciler_VeliTelefon CHECK (LEN(VeliTelefon) BETWEEN 10 AND 15 AND VeliTelefon NOT LIKE '%[^0-9]%'),
    KayitTarihi  DATE               NOT NULL CONSTRAINT DF_Ogrenciler_KayitTarihi DEFAULT (CAST(GETDATE() AS DATE)),
    AktifMi      BIT                NOT NULL CONSTRAINT DF_Ogrenciler_AktifMi DEFAULT (1),
    -- Okul numarası, kimlik numarası ve e-posta ayrı ayrı benzersiz olmalı.
    CONSTRAINT UQ_Ogrenciler_OgrenciNo  UNIQUE (OgrenciNo),
    CONSTRAINT UQ_Ogrenciler_TCKimlikNo UNIQUE (TCKimlikNo),
    CONSTRAINT UQ_Ogrenciler_Eposta     UNIQUE (Eposta)
);
GO

/* ---------------------------------------------------------------------
   9) Odalar
   Kapasite = odanın izin verilen en fazla yatak/öğrenci sayısı.
   Fiilî doluluk ayrı saklanmaz; Konaklamalar'dan hesaplanır.
   --------------------------------------------------------------------- */
-- Kapasite izin verilen üst sınırdır. Gerçek yatakları Yataklar tablosundan sayıyorum.
CREATE TABLE dbo.Odalar
(
    OdaID      INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Odalar PRIMARY KEY,
    BinaID     INT                NOT NULL CONSTRAINT FK_Odalar_Binalar REFERENCES dbo.Binalar(BinaID),
    OdaNo      VARCHAR(10)        NOT NULL,
    Kat        TINYINT            NOT NULL CONSTRAINT CK_Odalar_Kat CHECK (Kat BETWEEN 0 AND 20),
    Kapasite   TINYINT            NOT NULL CONSTRAINT CK_Odalar_Kapasite CHECK (Kapasite BETWEEN 1 AND 6),
    TarifeID   INT                NOT NULL CONSTRAINT FK_Odalar_UcretTarifeleri REFERENCES dbo.UcretTarifeleri(TarifeID),
    AktifMi    BIT                NOT NULL CONSTRAINT DF_Odalar_AktifMi DEFAULT (1),
    CONSTRAINT UQ_Odalar_BinaID_OdaNo UNIQUE (BinaID, OdaNo)
);
GO

/* ---------------------------------------------------------------------
   10) Yataklar
   Durum: Bos / Dolu / Bakimda.
   "Dolu" ve "Bos" değerlerini YALNIZCA trigger (06_Triggers.sql) günceller;
   prosedürler ve arayüz bu kolona doğrudan yazmaz.
   --------------------------------------------------------------------- */
-- Bir odanın 1 numaralı yatağı başka odanın 1 numaralı yatağıyla karışmaz.
CREATE TABLE dbo.Yataklar
(
    YatakID    INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Yataklar PRIMARY KEY,
    OdaID      INT                NOT NULL CONSTRAINT FK_Yataklar_Odalar REFERENCES dbo.Odalar(OdaID),
    YatakNo    TINYINT            NOT NULL CONSTRAINT CK_Yataklar_YatakNo CHECK (YatakNo BETWEEN 1 AND 6),
    Durum      VARCHAR(10)        NOT NULL CONSTRAINT DF_Yataklar_Durum DEFAULT ('Bos')
                   CONSTRAINT CK_Yataklar_Durum CHECK (Durum IN ('Bos','Dolu','Bakimda')),
    CONSTRAINT UQ_Yataklar_OdaID_YatakNo UNIQUE (OdaID, YatakNo)
);
GO

/* ---------------------------------------------------------------------
   11) Konaklamalar
   Bir öğrencinin bir yatakta kaldığı dönem. CikisTarihi NULL ise
   konaklama AKTİF'tir (ayrı bir "Durum" kolonu tutulmaz: türetilebilir).
   Oda değişikliğinde eski kayıt kapatılır, yeni kayıt açılır -> tarihçe.
   --------------------------------------------------------------------- */
-- Öğrenci ile yatağın hangi tarihlerde eşleştiğini bu satır gösterir.
CREATE TABLE dbo.Konaklamalar
(
    KonaklamaID  INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Konaklamalar PRIMARY KEY,
    OgrenciID    INT                NOT NULL CONSTRAINT FK_Konaklamalar_Ogrenciler REFERENCES dbo.Ogrenciler(OgrenciID),
    YatakID      INT                NOT NULL CONSTRAINT FK_Konaklamalar_Yataklar REFERENCES dbo.Yataklar(YatakID),
    GirisTarihi  DATE               NOT NULL CONSTRAINT DF_Konaklamalar_GirisTarihi DEFAULT (CAST(GETDATE() AS DATE)),
    CikisTarihi  DATE               NULL,
    Aciklama     NVARCHAR(200)      NULL,
    CONSTRAINT CK_Konaklamalar_Tarihler CHECK (CikisTarihi IS NULL OR CikisTarihi >= GirisTarihi)
);
GO

-- İş kuralı 1: Bir öğrencinin aynı anda EN FAZLA BİR aktif konaklaması olur.
-- Yalnızca açık konaklamaları denetliyorum. Geçmişteki kayıtlar bu indekse girmez.
CREATE UNIQUE INDEX UX_Konaklamalar_AktifOgrenci ON dbo.Konaklamalar (OgrenciID) WHERE CikisTarihi IS NULL;
-- İş kuralı 2: Bir yatakta aynı anda EN FAZLA BİR aktif öğrenci olur.
-- Öğrenci ve yatağı tek bir ortak anahtara alsaydım farklı iki öğrenci aynı yatağa yazılabilirdi.
CREATE UNIQUE INDEX UX_Konaklamalar_AktifYatak   ON dbo.Konaklamalar (YatakID)   WHERE CikisTarihi IS NULL;
GO

/* ---------------------------------------------------------------------
   12) OdaDegisiklikleri
   Eski ve yeni konaklama kayıtlarını bağlar. Öğrenci / eski yatak / yeni
   yatak bilgisi Konaklamalar üzerinden bulunur (tekrar yok -> 3NF).
   --------------------------------------------------------------------- */
-- İki yabancı anahtar da Konaklamalar tablosuna gider. Biri ayrıldığı, diğeri geçtiği yeri bulur.
CREATE TABLE dbo.OdaDegisiklikleri
(
    DegisiklikID          INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_OdaDegisiklikleri PRIMARY KEY,
    EskiKonaklamaID       INT                NOT NULL CONSTRAINT FK_OdaDegisiklikleri_EskiKonaklama REFERENCES dbo.Konaklamalar(KonaklamaID)
                              CONSTRAINT UQ_OdaDegisiklikleri_EskiKonaklamaID UNIQUE,
    YeniKonaklamaID       INT                NOT NULL CONSTRAINT FK_OdaDegisiklikleri_YeniKonaklama REFERENCES dbo.Konaklamalar(KonaklamaID)
                              CONSTRAINT UQ_OdaDegisiklikleri_YeniKonaklamaID UNIQUE,
    DegisiklikTarihi      DATETIME2(0)       NOT NULL CONSTRAINT DF_OdaDegisiklikleri_DegisiklikTarihi DEFAULT (SYSDATETIME()),
    Neden                 NVARCHAR(200)      NOT NULL,
    IslemYapanPersonelID  INT                NOT NULL CONSTRAINT FK_OdaDegisiklikleri_Personeller REFERENCES dbo.Personeller(PersonelID),
    CONSTRAINT CK_OdaDegisiklikleri_FarkliKayit CHECK (EskiKonaklamaID <> YeniKonaklamaID)
);
GO

/* ---------------------------------------------------------------------
   13) Borclar  (aylık ücret tahakkuku)
   Tutar, tahakkuk anındaki tarifeden KOPYALANIR: tarife sonradan
   zamlansa bile geçmiş borç değişmesin (bu tekrar değil, tarihsel kayıt).
   Durum (Odenmedi/Kismi/Odendi) Odemeler üzerindeki trigger ile güncellenir.
   --------------------------------------------------------------------- */
-- Dönemi ayın ilk günüyle temsil ediyorum. Aynı konaklama için aynı dönemi iki kez açamam.
CREATE TABLE dbo.Borclar
(
    BorcID           INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Borclar PRIMARY KEY,
    KonaklamaID      INT                NOT NULL CONSTRAINT FK_Borclar_Konaklamalar REFERENCES dbo.Konaklamalar(KonaklamaID),
    Donem            DATE               NOT NULL CONSTRAINT CK_Borclar_Donem CHECK (DAY(Donem) = 1),
    Tutar            DECIMAL(10,2)      NOT NULL CONSTRAINT CK_Borclar_Tutar CHECK (Tutar > 0),
    SonOdemeTarihi   DATE               NOT NULL,
    Durum            VARCHAR(10)        NOT NULL CONSTRAINT DF_Borclar_Durum DEFAULT ('Odenmedi')
                         CONSTRAINT CK_Borclar_Durum CHECK (Durum IN ('Odenmedi','Kismi','Odendi')),
    CONSTRAINT CK_Borclar_SonOdemeTarihi CHECK (SonOdemeTarihi >= Donem),
    CONSTRAINT UQ_Borclar_KonaklamaID_Donem UNIQUE (KonaklamaID, Donem)
);
GO

/* ---------------------------------------------------------------------
   14) Odemeler
   Bir borca birden fazla (kısmi) ödeme yapılabilir.
   Tutar > 0 CHECK'i negatif/sıfır ödemeyi engeller.
   --------------------------------------------------------------------- */
-- Bir borcun iki taksiti iki ayrı ödeme satırıdır. BorcID tekrar edebilir, MakbuzNo edemez.
CREATE TABLE dbo.Odemeler
(
    OdemeID         INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Odemeler PRIMARY KEY,
    BorcID          INT                NOT NULL CONSTRAINT FK_Odemeler_Borclar REFERENCES dbo.Borclar(BorcID),
    Tutar           DECIMAL(10,2)      NOT NULL CONSTRAINT CK_Odemeler_Tutar CHECK (Tutar > 0),
    OdemeTarihi     DATETIME2(0)       NOT NULL CONSTRAINT DF_Odemeler_OdemeTarihi DEFAULT (SYSDATETIME()),
    OdemeYontemi    VARCHAR(12)        NOT NULL CONSTRAINT CK_Odemeler_OdemeYontemi CHECK (OdemeYontemi IN ('Nakit','Havale','KrediKarti')),
    MakbuzNo        VARCHAR(20)        NOT NULL CONSTRAINT UQ_Odemeler_MakbuzNo UNIQUE,
    AlanPersonelID  INT                NOT NULL CONSTRAINT FK_Odemeler_Personeller REFERENCES dbo.Personeller(PersonelID)
);
GO

/* ---------------------------------------------------------------------
   15) Izinler
   Durum akışı: Beklemede -> Onaylandi | Reddedildi (| Iptal).
   Onay/red kararında OnaylayanPersonelID zorunludur (CHECK ile garanti).
   --------------------------------------------------------------------- */
-- Talep ile karar ayrı aşamalardır. Bekleyen iznin henüz onaylayan personeli olmayabilir.
CREATE TABLE dbo.Izinler
(
    IzinID              INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_Izinler PRIMARY KEY,
    OgrenciID           INT                NOT NULL CONSTRAINT FK_Izinler_Ogrenciler REFERENCES dbo.Ogrenciler(OgrenciID),
    IzinTuru            VARCHAR(12)        NOT NULL CONSTRAINT CK_Izinler_IzinTuru CHECK (IzinTuru IN ('Gunluk','HaftaSonu','Mazeret','Saglik')),
    BaslangicTarihi     DATETIME2(0)       NOT NULL,
    BitisTarihi         DATETIME2(0)       NOT NULL,
    Neden               NVARCHAR(200)      NOT NULL,
    Durum               VARCHAR(12)        NOT NULL CONSTRAINT DF_Izinler_Durum DEFAULT ('Beklemede')
                            CONSTRAINT CK_Izinler_Durum CHECK (Durum IN ('Beklemede','Onaylandi','Reddedildi','Iptal')),
    TalepTarihi         DATETIME2(0)       NOT NULL CONSTRAINT DF_Izinler_TalepTarihi DEFAULT (SYSDATETIME()),
    OnaylayanPersonelID INT                NULL     CONSTRAINT FK_Izinler_Personeller REFERENCES dbo.Personeller(PersonelID),
    CONSTRAINT CK_Izinler_Tarihler CHECK (BitisTarihi > BaslangicTarihi),
    CONSTRAINT CK_Izinler_KararPersoneli CHECK ((Durum IN ('Onaylandi','Reddedildi') AND OnaylayanPersonelID IS NOT NULL) OR Durum IN ('Beklemede','Iptal'))
);
GO

/* ---------------------------------------------------------------------
   16) GirisCikis
   Kapıdaki giriş/çıkış hareketleri. Gece çıkışı (23:00-06:00) için onaylı
   izin şartı trigger ile uygulanır (IzinID dolu olmalı).
   --------------------------------------------------------------------- */
-- Bir izin verilmiş olması öğrencinin çıktığını göstermez. Gerçek hareketi burada tutuyorum.
CREATE TABLE dbo.GirisCikis
(
    HareketID           INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_GirisCikis PRIMARY KEY,
    OgrenciID           INT                NOT NULL CONSTRAINT FK_GirisCikis_Ogrenciler REFERENCES dbo.Ogrenciler(OgrenciID),
    HareketTuru         VARCHAR(5)         NOT NULL CONSTRAINT CK_GirisCikis_HareketTuru CHECK (HareketTuru IN ('Giris','Cikis')),
    HareketZamani       DATETIME2(0)       NOT NULL CONSTRAINT DF_GirisCikis_HareketZamani DEFAULT (SYSDATETIME()),
    IzinID              INT                NULL     CONSTRAINT FK_GirisCikis_Izinler REFERENCES dbo.Izinler(IzinID),
    KaydedenPersonelID  INT                NOT NULL CONSTRAINT FK_GirisCikis_Personeller REFERENCES dbo.Personeller(PersonelID),
    Aciklama            NVARCHAR(200)      NULL
);
GO

/* ---------------------------------------------------------------------
   17) AyrilmaKayitlari
   Her konaklama en fazla BİR kez sonlanır -> KonaklamaID UNIQUE (1-1).
   Öğrenci bilgisi Konaklamalar üzerinden bulunur. Kayıt eklenince
   trigger Konaklamalar.CikisTarihi alanını doldurur, yatak boşalır.
   --------------------------------------------------------------------- */
-- Konaklama henüz kapanmamış olabilir. UNIQUE aynı konaklamaya ikinci ayrılışı engeller.
CREATE TABLE dbo.AyrilmaKayitlari
(
    AyrilmaID             INT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_AyrilmaKayitlari PRIMARY KEY,
    KonaklamaID           INT                NOT NULL CONSTRAINT FK_AyrilmaKayitlari_Konaklamalar REFERENCES dbo.Konaklamalar(KonaklamaID)
                              CONSTRAINT UQ_AyrilmaKayitlari_KonaklamaID UNIQUE,
    AyrilmaTarihi         DATE               NOT NULL,
    AyrilmaNedeni         VARCHAR(15)        NOT NULL CONSTRAINT CK_AyrilmaKayitlari_AyrilmaNedeni CHECK (AyrilmaNedeni IN ('Mezuniyet','KendiIstegi','Disiplin','DonemSonu','Diger')),
    Aciklama              NVARCHAR(250)      NULL,
    OdaTeslimEdildiMi     BIT                NOT NULL CONSTRAINT DF_AyrilmaKayitlari_OdaTeslimEdildiMi DEFAULT (0),
    IslemYapanPersonelID  INT                NOT NULL CONSTRAINT FK_AyrilmaKayitlari_Personeller REFERENCES dbo.Personeller(PersonelID)
);
GO

/* ---------------------------------------------------------------------
   18) IslemGecmisi  (denetim / audit kaydı)
   Bilerek FOREIGN KEY İÇERMEZ: farklı tablolardan gelen kayıtları tutar
   ve kaynak kayıt silinse bile günlük korunmalıdır.
   --------------------------------------------------------------------- */
-- Kayıt numarası tek başına yetmez. Örneğin 5 numaralı öğrenci ile 5 numaralı ödeme farklıdır.
CREATE TABLE dbo.IslemGecmisi
(
    LogID        BIGINT IDENTITY(1,1)  NOT NULL CONSTRAINT PK_IslemGecmisi PRIMARY KEY,
    TabloAdi     NVARCHAR(128)         NOT NULL,
    KayitID      INT                   NOT NULL,
    IslemTuru    VARCHAR(6)            NOT NULL CONSTRAINT CK_IslemGecmisi_IslemTuru CHECK (IslemTuru IN ('INSERT','UPDATE','DELETE')),
    Aciklama     NVARCHAR(500)         NULL,
    EskiDeger    NVARCHAR(MAX)         NULL,
    YeniDeger    NVARCHAR(MAX)         NULL,
    IslemZamani  DATETIME2(0)          NOT NULL CONSTRAINT DF_IslemGecmisi_IslemZamani DEFAULT (SYSDATETIME()),
    KullaniciAdi NVARCHAR(128)         NOT NULL CONSTRAINT DF_IslemGecmisi_KullaniciAdi DEFAULT (SUSER_SNAME())
);
GO

/* ---------------------------------------------------------------------
   İNDEKSLER (Foreign Key kolonlarında JOIN ve filtre hızı için)
   --------------------------------------------------------------------- */
-- Buradaki normal indeksler aramayı kolaylaştırır. UNIQUE yazılmadıkça tekrarı engellemez.
CREATE INDEX IX_Ogrenciler_BolumID          ON dbo.Ogrenciler (BolumID);
CREATE INDEX IX_Odalar_BinaID               ON dbo.Odalar (BinaID);
CREATE INDEX IX_Odalar_TarifeID             ON dbo.Odalar (TarifeID);
CREATE INDEX IX_Yataklar_OdaID_Durum        ON dbo.Yataklar (OdaID, Durum);
CREATE INDEX IX_Konaklamalar_OgrenciID      ON dbo.Konaklamalar (OgrenciID, GirisTarihi);
CREATE INDEX IX_Konaklamalar_YatakID        ON dbo.Konaklamalar (YatakID, GirisTarihi);
CREATE INDEX IX_Odemeler_BorcID             ON dbo.Odemeler (BorcID);
CREATE INDEX IX_Izinler_OgrenciID           ON dbo.Izinler (OgrenciID, BaslangicTarihi);
CREATE INDEX IX_GirisCikis_OgrenciID        ON dbo.GirisCikis (OgrenciID, HareketZamani);
CREATE INDEX IX_PersonelGorevleri_PersonelID ON dbo.PersonelGorevleri (PersonelID);
CREATE INDEX IX_IslemGecmisi_Tablo_Kayit    ON dbo.IslemGecmisi (TabloAdi, KayitID);
GO

/* ---------------------------------------------------------------------
   MAKBUZ NUMARASI SAYACI (SEQUENCE)
   Neden? İki kişi aynı anda ödeme alırsa aynı makbuz numarası çıkmasın.
   Örnek veride MKB-2026-0001 ... 0045 kullanıldığı için sayaç 46'dan başlar.
   --------------------------------------------------------------------- */
-- Örnek veride 45 makbuz bulunuyor. Yeni sıra 46 ile başlıyor. Geri alınan işlemlerde numara atlayabilir.
CREATE SEQUENCE dbo.seq_MakbuzNo AS INT START WITH 46 INCREMENT BY 1;
GO

PRINT N'02_Tablolar.sql: 18 tablo, 1 sequence ve indeksler oluşturuldu.';
GO
