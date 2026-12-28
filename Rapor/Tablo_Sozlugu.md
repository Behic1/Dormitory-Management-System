# Tablo ve Alan Sözlüğü

> Bu dosya `SQL/02_Tablolar.sql` dosyasından otomatik üretilmiştir (`Araclar/sema_araclari.py`). Elle düzenlemeyin; SQL değişirse yeniden üretin.

## 1. Universiteler

**Amaç:** Öğrencilerin okuduğu üniversiteler (arama/tekrar azaltma tablosu).

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| UniversiteID | INT | NOT NULL | PK | IDENTITY | Üniversite kimliği (otomatik artan). |
| UniversiteAdi | NVARCHAR(150) | NOT NULL | - | UNIQUE | Üniversitenin resmî adı; tekrar edemez. |

## 2. Bolumler

**Amaç:** Üniversitelere bağlı bölümler.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| BolumID | INT | NOT NULL | PK | IDENTITY | Bölüm kimliği. |
| UniversiteID | INT | NOT NULL | FK → Universiteler.UniversiteID | - | Bölümün bağlı olduğu üniversite. |
| BolumAdi | NVARCHAR(150) | NOT NULL | - | - | Bölüm adı; aynı üniversitede tekrar edemez. |

**Tablo düzeyi kısıtlar:** `UNIQUE (UniversiteID, BolumAdi)`

## 3. Binalar

**Amaç:** Yurt blokları; kız/erkek ayrımı bina düzeyinde tutulur.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| BinaID | INT | NOT NULL | PK | IDENTITY | Bina kimliği. |
| BinaAdi | NVARCHAR(50) | NOT NULL | - | UNIQUE | Bina/blok adı. |
| BinaTuru | CHAR(1) | NOT NULL | - | CHECK BinaTuru IN ('K','E') | K = kız yurdu, E = erkek yurdu. |
| Adres | NVARCHAR(250) | NULL | - | - | Binanın adresi (isteğe bağlı). |
| AktifMi | BIT | NOT NULL | - | DEFAULT 1 | 1 = kullanımda, 0 = kapalı. |

## 4. UcretTarifeleri

**Amaç:** Oda tiplerine göre aylık yurt ücreti tarifeleri.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| TarifeID | INT | NOT NULL | PK | IDENTITY | Tarife kimliği. |
| TarifeAdi | NVARCHAR(60) | NOT NULL | - | UNIQUE | Tarife adı (ör. 4 Kişilik Standart). |
| AylikUcret | DECIMAL(10,2) | NOT NULL | - | CHECK AylikUcret > 0 | Öğrencinin aylık ödeyeceği ücret (TL), sıfırdan büyük. |
| Aciklama | NVARCHAR(200) | NULL | - | - | Tarife açıklaması. |

## 5. Gorevler

**Amaç:** Personel görev tanımları (güvenlik, temizlik vb.).

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| GorevID | INT | NOT NULL | PK | IDENTITY | Görev kimliği. |
| GorevAdi | NVARCHAR(60) | NOT NULL | - | UNIQUE | Görev adı; tekrar edemez. |
| Aciklama | NVARCHAR(200) | NULL | - | - | Görev tanımı. |

## 6. Personeller

**Amaç:** Yurt personelinin kişisel ve iletişim bilgileri.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| PersonelID | INT | NOT NULL | PK | IDENTITY | Personel kimliği. |
| TCKimlikNo | CHAR(11) | NOT NULL | - | UNIQUE<br>CHECK TCKimlikNo NOT LIKE '%[^0-9]%' AND TCKimlikNo NOT LIKE '0%' | 11 haneli T.C. kimlik no (başında 0 olamaz); metin olarak saklanır. |
| Ad | NVARCHAR(50) | NOT NULL | - | - | Personelin adı. |
| Soyad | NVARCHAR(50) | NOT NULL | - | - | Personelin soyadı. |
| Telefon | VARCHAR(15) | NOT NULL | - | CHECK LEN(Telefon) BETWEEN 10 AND 15 AND Telefon NOT LIKE '%[^0-9]%' | Telefon (yalnızca rakam, 10-15 hane). |
| Eposta | VARCHAR(100) | NOT NULL | - | UNIQUE<br>CHECK Eposta LIKE '%_@_%._%' | E-posta adresi; tekrar edemez. |
| IseGirisTarihi | DATE | NOT NULL | - | DEFAULT CAST(GETDATE() AS DATE) | İşe başlama tarihi (varsayılan: bugün). |
| AktifMi | BIT | NOT NULL | - | DEFAULT 1 | 1 = çalışıyor, 0 = ayrıldı (soft delete). |

## 7. PersonelGorevleri

**Amaç:** Personel-görev-bina-vardiya ataması (N-N ilişki çözümü).

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| PersonelGorevID | INT | NOT NULL | PK | IDENTITY | Atama kimliği. |
| PersonelID | INT | NOT NULL | FK → Personeller.PersonelID | - | Göreve atanan personel. |
| GorevID | INT | NOT NULL | FK → Gorevler.GorevID | - | Atanan görev. |
| BinaID | INT | NOT NULL | FK → Binalar.BinaID | - | Görevin yapıldığı bina. |
| Vardiya | VARCHAR(10) | NOT NULL | - | CHECK Vardiya IN ('Gunduz','Aksam','Gece') | Gunduz / Aksam / Gece. |
| BaslangicTarihi | DATE | NOT NULL | - | DEFAULT CAST(GETDATE() AS DATE) | Görev başlangıcı. |
| BitisTarihi | DATE | NULL | - | - | Görev bitişi; NULL ise devam ediyor. |

**Tablo düzeyi kısıtlar:** `UNIQUE (PersonelID, GorevID, BinaID, Vardiya, BaslangicTarihi)`; `CHECK BitisTarihi IS NULL OR BitisTarihi >= BaslangicTarihi`

## 8. Ogrenciler

**Amaç:** Yurt öğrencilerinin kayıt bilgileri (soft delete: AktifMi).

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| OgrenciID | INT | NOT NULL | PK | IDENTITY | Öğrenci kimliği. |
| OgrenciNo | VARCHAR(20) | NOT NULL | - | UNIQUE | Üniversite öğrenci numarası; tekrar edemez. |
| TCKimlikNo | CHAR(11) | NOT NULL | - | UNIQUE<br>CHECK TCKimlikNo NOT LIKE '%[^0-9]%' AND TCKimlikNo NOT LIKE '0%' | 11 haneli T.C. kimlik no; tekrar edemez; metin olarak saklanır. |
| Ad | NVARCHAR(50) | NOT NULL | - | - | Öğrencinin adı. |
| Soyad | NVARCHAR(50) | NOT NULL | - | - | Öğrencinin soyadı. |
| Cinsiyet | CHAR(1) | NOT NULL | - | CHECK Cinsiyet IN ('K','E') | K = kız, E = erkek (bina türüyle eşleştirmede kullanılır). |
| DogumTarihi | DATE | NOT NULL | - | CHECK DogumTarihi >= '19500101' | Doğum tarihi (1950 sonrası). |
| Telefon | VARCHAR(15) | NOT NULL | - | CHECK LEN(Telefon) BETWEEN 10 AND 15 AND Telefon NOT LIKE '%[^0-9]%' | Öğrenci telefonu (yalnızca rakam). |
| Eposta | VARCHAR(100) | NOT NULL | - | UNIQUE<br>CHECK Eposta LIKE '%_@_%._%' | E-posta; tekrar edemez. |
| BolumID | INT | NOT NULL | FK → Bolumler.BolumID | - | Öğrencinin bölümü (üniversite bu yoldan bulunur). |
| Sinif | TINYINT | NOT NULL | - | CHECK Sinif BETWEEN 0 AND 6 | Sınıf (0 = hazırlık, 1-6). |
| VeliAdSoyad | NVARCHAR(100) | NOT NULL | - | - | Acil durumda aranacak veli. |
| VeliTelefon | VARCHAR(15) | NOT NULL | - | CHECK LEN(VeliTelefon) BETWEEN 10 AND 15 AND VeliTelefon NOT LIKE '%[^0-9]%' | Veli telefonu. |
| KayitTarihi | DATE | NOT NULL | - | DEFAULT CAST(GETDATE() AS DATE) | Sisteme kayıt tarihi (varsayılan: bugün). |
| AktifMi | BIT | NOT NULL | - | DEFAULT 1 | 1 = aktif kayıt, 0 = pasif (soft delete). |

## 9. Odalar

**Amaç:** Binalardaki odalar ve oda kapasitesi.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| OdaID | INT | NOT NULL | PK | IDENTITY | Oda kimliği. |
| BinaID | INT | NOT NULL | FK → Binalar.BinaID | - | Odanın bulunduğu bina. |
| OdaNo | VARCHAR(10) | NOT NULL | - | - | Oda numarası; bina içinde tekrar edemez. |
| Kat | TINYINT | NOT NULL | - | CHECK Kat BETWEEN 0 AND 20 | Kat (0 = zemin). |
| Kapasite | TINYINT | NOT NULL | - | CHECK Kapasite BETWEEN 1 AND 6 | Odaya yerleştirilebilecek en fazla öğrenci/yatak (1-6). |
| TarifeID | INT | NOT NULL | FK → UcretTarifeleri.TarifeID | - | Odanın ücret tarifesi. |
| AktifMi | BIT | NOT NULL | - | DEFAULT 1 | 1 = kullanıma açık, 0 = kapalı. |

**Tablo düzeyi kısıtlar:** `UNIQUE (BinaID, OdaNo)`

## 10. Yataklar

**Amaç:** Odalardaki tek tek yataklar ve doluluk durumu.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| YatakID | INT | NOT NULL | PK | IDENTITY | Yatak kimliği. |
| OdaID | INT | NOT NULL | FK → Odalar.OdaID | - | Yatağın odası. |
| YatakNo | TINYINT | NOT NULL | - | CHECK YatakNo BETWEEN 1 AND 6 | Oda içindeki yatak numarası. |
| Durum | VARCHAR(10) | NOT NULL | - | CHECK Durum IN ('Bos','Dolu','Bakimda')<br>DEFAULT 'Bos' | Bos / Dolu / Bakimda (Bos-Dolu'yu trigger günceller). |

**Tablo düzeyi kısıtlar:** `UNIQUE (OdaID, YatakNo)`

## 11. Konaklamalar

**Amaç:** Öğrencinin bir yatakta kaldığı dönem (tarihçe tablosu).

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| KonaklamaID | INT | NOT NULL | PK | IDENTITY | Konaklama kimliği. |
| OgrenciID | INT | NOT NULL | FK → Ogrenciler.OgrenciID | - | Kalan öğrenci. |
| YatakID | INT | NOT NULL | FK → Yataklar.YatakID | - | Kalınan yatak. |
| GirisTarihi | DATE | NOT NULL | - | DEFAULT CAST(GETDATE() AS DATE) | Yatağa giriş tarihi. |
| CikisTarihi | DATE | NULL | - | - | Çıkış tarihi; NULL ise konaklama AKTİF. |
| Aciklama | NVARCHAR(200) | NULL | - | - | Serbest not. |

**Tablo düzeyi kısıtlar:** `CHECK CikisTarihi IS NULL OR CikisTarihi >= GirisTarihi`

## 12. OdaDegisiklikleri

**Amaç:** Oda değişikliği geçmişi: eski ve yeni konaklamayı bağlar.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| DegisiklikID | INT | NOT NULL | PK | IDENTITY | Değişiklik kimliği. |
| EskiKonaklamaID | INT | NOT NULL | FK → Konaklamalar.KonaklamaID | UNIQUE | Kapatılan (eski) konaklama. |
| YeniKonaklamaID | INT | NOT NULL | FK → Konaklamalar.KonaklamaID | UNIQUE | Açılan (yeni) konaklama. |
| DegisiklikTarihi | DATETIME2(0) | NOT NULL | - | DEFAULT SYSDATETIME() | İşlemin yapıldığı an. |
| Neden | NVARCHAR(200) | NOT NULL | - | - | Oda değişikliği sebebi. |
| IslemYapanPersonelID | INT | NOT NULL | FK → Personeller.PersonelID | - | İşlemi yapan personel. |

**Tablo düzeyi kısıtlar:** `CHECK EskiKonaklamaID <> YeniKonaklamaID`

## 13. Borclar

**Amaç:** Konaklamaya bağlı aylık ücret tahakkukları.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| BorcID | INT | NOT NULL | PK | IDENTITY | Borç kimliği. |
| KonaklamaID | INT | NOT NULL | FK → Konaklamalar.KonaklamaID | - | Borcun ait olduğu konaklama. |
| Donem | DATE | NOT NULL | - | CHECK DAY(Donem) = 1 | Borç dönemi (ayın 1'i). |
| Tutar | DECIMAL(10,2) | NOT NULL | - | CHECK Tutar > 0 | Tahakkuk eden tutar (TL); tarifeden kopyalanır. |
| SonOdemeTarihi | DATE | NOT NULL | - | - | Son ödeme günü. |
| Durum | VARCHAR(10) | NOT NULL | - | CHECK Durum IN ('Odenmedi','Kismi','Odendi')<br>DEFAULT 'Odenmedi' | Odenmedi / Kismi / Odendi (Odemeler trigger'ı günceller). |

**Tablo düzeyi kısıtlar:** `UNIQUE (KonaklamaID, Donem)`; `CHECK SonOdemeTarihi >= Donem`

## 14. Odemeler

**Amaç:** Borçlara yapılan (kısmi olabilen) ödemeler.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| OdemeID | INT | NOT NULL | PK | IDENTITY | Ödeme kimliği. |
| BorcID | INT | NOT NULL | FK → Borclar.BorcID | - | Ödemenin yapıldığı borç. |
| Tutar | DECIMAL(10,2) | NOT NULL | - | CHECK Tutar > 0 | Ödenen tutar (TL), sıfırdan büyük. |
| OdemeTarihi | DATETIME2(0) | NOT NULL | - | DEFAULT SYSDATETIME() | Ödemenin alındığı an. |
| OdemeYontemi | VARCHAR(12) | NOT NULL | - | CHECK OdemeYontemi IN ('Nakit','Havale','KrediKarti') | Nakit / Havale / KrediKarti. |
| MakbuzNo | VARCHAR(20) | NOT NULL | - | UNIQUE | Makbuz numarası; tekrar edemez. |
| AlanPersonelID | INT | NOT NULL | FK → Personeller.PersonelID | - | Ödemeyi alan personel. |

## 15. Izinler

**Amaç:** Öğrenci izin talepleri ve onay durumu.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| IzinID | INT | NOT NULL | PK | IDENTITY | İzin kimliği. |
| OgrenciID | INT | NOT NULL | FK → Ogrenciler.OgrenciID | - | İzin isteyen öğrenci. |
| IzinTuru | VARCHAR(12) | NOT NULL | - | CHECK IzinTuru IN ('Gunluk','HaftaSonu','Mazeret','Saglik') | Gunluk / HaftaSonu / Mazeret / Saglik. |
| BaslangicTarihi | DATETIME2(0) | NOT NULL | - | - | İzin başlangıç zamanı. |
| BitisTarihi | DATETIME2(0) | NOT NULL | - | - | İzin bitiş zamanı (başlangıçtan sonra olmalı). |
| Neden | NVARCHAR(200) | NOT NULL | - | - | İzin sebebi. |
| Durum | VARCHAR(12) | NOT NULL | - | CHECK Durum IN ('Beklemede','Onaylandi','Reddedildi','Iptal')<br>DEFAULT 'Beklemede' | Beklemede / Onaylandi / Reddedildi / Iptal. |
| TalepTarihi | DATETIME2(0) | NOT NULL | - | DEFAULT SYSDATETIME() | Talebin oluşturulduğu an. |
| OnaylayanPersonelID | INT | NULL | FK → Personeller.PersonelID | - | Kararı veren personel (onay/redde zorunlu). |

**Tablo düzeyi kısıtlar:** `CHECK BitisTarihi > BaslangicTarihi`; `CHECK (Durum IN ('Onaylandi','Reddedildi') AND OnaylayanPersonelID IS NOT NULL) OR Durum IN ('Beklemede','Iptal')`

## 16. GirisCikis

**Amaç:** Yurt kapısındaki giriş-çıkış hareketleri.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| HareketID | INT | NOT NULL | PK | IDENTITY | Hareket kimliği. |
| OgrenciID | INT | NOT NULL | FK → Ogrenciler.OgrenciID | - | Giren/çıkan öğrenci. |
| HareketTuru | VARCHAR(5) | NOT NULL | - | CHECK HareketTuru IN ('Giris','Cikis') | Giris veya Cikis. |
| HareketZamani | DATETIME2(0) | NOT NULL | - | DEFAULT SYSDATETIME() | Hareketin zamanı. |
| IzinID | INT | NULL | FK → Izinler.IzinID | - | Çıkışın dayandığı izin (gece çıkışında zorunlu). |
| KaydedenPersonelID | INT | NOT NULL | FK → Personeller.PersonelID | - | Hareketi kaydeden (ör. güvenlik) personel. |
| Aciklama | NVARCHAR(200) | NULL | - | - | Serbest not. |

## 17. AyrilmaKayitlari

**Amaç:** Yurttan ayrılış kayıtları (konaklamayı sonlandırır).

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| AyrilmaID | INT | NOT NULL | PK | IDENTITY | Ayrılma kimliği. |
| KonaklamaID | INT | NOT NULL | FK → Konaklamalar.KonaklamaID | UNIQUE | Sonlandırılan konaklama (1-1). |
| AyrilmaTarihi | DATE | NOT NULL | - | - | Ayrılış tarihi. |
| AyrilmaNedeni | VARCHAR(15) | NOT NULL | - | CHECK AyrilmaNedeni IN ('Mezuniyet','KendiIstegi','Disiplin','DonemSonu','Diger') | Mezuniyet / KendiIstegi / Disiplin / DonemSonu / Diger. |
| Aciklama | NVARCHAR(250) | NULL | - | - | Serbest not. |
| OdaTeslimEdildiMi | BIT | NOT NULL | - | DEFAULT 0 | 1 = oda ve eşyalar teslim alındı. |
| IslemYapanPersonelID | INT | NOT NULL | FK → Personeller.PersonelID | - | İşlemi yapan personel. |

## 18. IslemGecmisi

**Amaç:** Trigger'ların yazdığı denetim (audit) günlüğü.

| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |
|---|---|---|---|---|---|
| LogID | BIGINT | NOT NULL | PK | IDENTITY | Günlük kaydı kimliği. |
| TabloAdi | NVARCHAR(128) | NOT NULL | - | - | Değişen tablonun adı. |
| KayitID | INT | NOT NULL | - | - | Değişen satırın ID değeri. |
| IslemTuru | VARCHAR(6) | NOT NULL | - | CHECK IslemTuru IN ('INSERT','UPDATE','DELETE') | INSERT / UPDATE / DELETE. |
| Aciklama | NVARCHAR(500) | NULL | - | - | Kısa açıklama. |
| EskiDeger | NVARCHAR(MAX) | NULL | - | - | Değişiklik öncesi değerler. |
| YeniDeger | NVARCHAR(MAX) | NULL | - | - | Değişiklik sonrası değerler. |
| IslemZamani | DATETIME2(0) | NOT NULL | - | DEFAULT SYSDATETIME() | Kaydın yazıldığı an. |
| KullaniciAdi | NVARCHAR(128) | NOT NULL | - | DEFAULT SUSER_SNAME() | İşlemi yapan SQL oturumu (SUSER_SNAME). |
