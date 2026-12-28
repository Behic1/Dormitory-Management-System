# Yurt Yönetim Sistemi

[English](README.md) · [Kurulum](KURULUM.md) · [ER diyagramı](Diyagram/ER_Diyagrami.png) · [Test sonuçları](Test/Test_Sonuclari.md)

![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-28557B)
![SQL Server](https://img.shields.io/badge/SQL%20Server-T--SQL-953B35)
![Masaüstü](https://img.shields.io/badge/Tkinter-pyodbc-007669)
![SQL testleri](https://img.shields.io/badge/SQL-99%20test-465367)

Bu projeyi Veri Tabanı Yönetim Sistemleri dersi için geliştirdim. Bir öğrenci oda değiştirdiğinde önceki odasını görebilmek, taksitle ödeme yaptığında da hangi ay için ne kadar borcu kaldığını takip etmek istedim.

Masaüstü arayüzünü Python ve Tkinter ile hazırladım. Uygulama SQL Server’a pyodbc ile bağlanıyor. Öğrenci yerleştirme, izin, giriş çıkış, personel görevlendirme, ödeme ve yurttan ayrılma işlemlerini aynı uygulamada yönetebiliyorum.

[![Odalar, yatak durumları ve katlara göre doluluk](Rapor/Ekran/U02b_odayatak.png)](Rapor/Ekran/U02b_odayatak.png)

*C102 odasında kimse kalmıyor. Dört yatağın biri bakımda olduğu için odaya üç öğrenci yerleşebilir. Üçüncü sorguda boş kapasiteyi ve yerleşime uygun yatak sayısını ayrı hesapladım.*

## Üç örnek üzerinden veri tabanı

| Soru | Nasıl çözdüm? |
|---|---|
| İki öğrenci aynı yatağa yerleşebilir mi? | [İki filtreli benzersiz indeks](SQL/02_Tablolar.sql) ile çıkış tarihi boş olan kayıtlarda hem öğrenci hem yatak numarasını ayrı ayrı kontrol ettim. Eski kayıtlar böylece korunuyor. |
| Oda değişikliği yarıda kalırsa ne olur? | [İkinci işlem senaryosunda](SQL/07_Transactions.sql) yeni yatak dolu çıkıyor. ROLLBACK sayesinde eski konaklama açık kalıyor ve öğrenci yatağını kaybetmiyor. |
| İki taksitte ödenen borç neden iki kez sayılmıyor? | [Dördüncü sorguda](SQL/04_Sorgular.sql) taksitleri önce borç numarasına göre topladım. Ödeme eklenince, değişince veya silinince [tetikleyici](SQL/06_Triggers.sql) borcun durumunu yeniden hesaplıyor. |

| Oda değişikliği | Borç ve ödeme |
|:---:|:---:|
| [![Yerleştirme ve oda geçmişi](Rapor/Ekran/U03_yerlestirme.png)](Rapor/Ekran/U03_yerlestirme.png) | [![Aylık borçlar ve ödemeler](Rapor/Ekran/U04_odeme.png)](Rapor/Ekran/U04_odeme.png) |
| [İzin ve giriş çıkış](Rapor/Ekran/U05_izin.png) | [Dolu yatağı bakıma alma uyarısı](Rapor/Ekran/U08_hata.png) |

## İlk çalıştırma

> [!WARNING]
> `SQL/Kurulum.bat` mevcut proje tablolarını silip örnek verileri yeniden yükler. Ayrı bir deneme sunucusu kullan. Çalışan bir kurulumun varsa bu adımı atla.

1. [Kurulum rehberini](KURULUM.md) izleyerek SQL Server ve Python bağlantısını hazırla.
2. Başlangıç verilerini değiştirmeden [99 SQL testini](SQL/08_Testler.sql) çalıştır. [Kaydedilen sonuçta](Test/Test_Sonuclari.md) 99 test geçti. 29 senaryo geçerli işlemleri, 70 senaryo hatalı işlemlerin reddedilmesini kontrol ediyor.
3. **Raporlar** sekmesinde 7, 10 ve 13 numaralı sorguları sırayla seçip **Çalıştır** düğmesine bas. 14 sorgu ve iki rapor prosedürünün sonuçlarını CSV olarak kaydedebilirsin.

## Proje dosyaları

| Dizin | İçerik |
|---|---|
| [SQL](SQL) | 18 tablo, 23 yabancı anahtar, 20 saklı yordam, 12 tetikleyici ve 7 görünüm |
| [Arayuz](Arayuz/YurtYonetimPy) | Tkinter ekranları ve [bağlantı kodu](Arayuz/YurtYonetimPy/db.py) |
| [Diyagram](Diyagram) | [ER diyagramı](Diyagram/ER_Diyagrami.png) ve [Mermaid kaynağı](Diyagram/ER_Diyagrami.mmd) |
| [Rapor](Rapor) | [115 alanın açıklaması](Rapor/Tablo_Sozlugu.md) ve ekran görüntüleri |
| [Test](Test) | [Senaryolar](Test/Test_Plani.md), [beklenen sonuçlar](Test/Beklenen_Sonuclar.csv) ve [Python testleri](Test/test_proje.py) |
| [Araclar](Araclar) | Şema ve sorgu dosyalarını üreten betikler, örnek bağlantıyla arayüz denemesi |

Bu sürüm yerel deneme amaçlıdır. Personel seçimi işlem yapan kişiyi kayda geçirir. Uygulamada ayrı bir kullanıcı doğrulama ve yetkilendirme sistemi yoktur. Örnek kayıtlarla çalış ve gerçek öğrenci bilgilerini depoya yükleme.
