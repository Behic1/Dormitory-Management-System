# SQL Server test results / SQL Server test sonuçları

**99 passed · 0 failed** on the original seed data. The suite checks 29 valid operations and 70 expected rejections. The recorded run covers [08_Testler.sql](../SQL/08_Testler.sql). Desktop behavior and the 14 reporting queries are checked separately.

![SQL Server test summary showing 99 passed and 0 failed](../Rapor/Ekran/E03_test_ozet.png)

[Senaryo listesi](Test_Plani.md) · [Beklenen değerler](Beklenen_Sonuclar.csv) · [Kurulum](../KURULUM.md)

## Sonuçlar nasıl okunur?

Hatalı bir işlemde yalnızca beklenen hata kodu alınırsa test geçer. Örneğin aynı kimlik numarasıyla ikinci öğrenci kaydı açılmak istendiğinde T02, 51002 kodunu bekler.

| Test | Kontrol edilen davranış |
|---|---|
| T40 | 3.200 TL borca 1.000 TL ve 2.200 TL yatırılınca bakiye sıfıra iner. |
| T43 ve T47 | Fazla ödeme prosedürde 51035, doğrudan INSERT işleminde tetikleyicide 52020 ile durdurulur. |
| T52 | Aynı ay için iki kez borç oluşturulduğunda ilk çağrı 13, ikinci çağrı 0 kayıt ekler. |
| T99 | Dolu yatak ve açık konaklama sayıları başlangıçta 13’tür. |

## Tekrar çalıştırma

Testler belirli başlangıç kayıtlarına bağlıdır. Örneğin T15, 19 numaralı öğrencinin yurtta kalmadığını varsayar. Bu öğrenciyi önce arayüzden yerleştirirsen dolu yatak kontrolünden önce aktif konaklama kontrolü çalışır. 51014 yerine 51012 alınır.

Testleri temiz bir deneme ortamında, kayıt değişikliklerinden ve [işlem senaryolarından](../SQL/07_Transactions.sql) önce çalıştır. İkinci işlem senaryosunda oda değişikliği sırasında hata oluşur. İşlem geri alındığında önceki ve sonraki kayıt sayıları eşittir ve tek aktif konaklama kalır. Dördüncü senaryoda ikinci ödeme reddedilir ve ilk ödeme de geri alınır.

[Python testleri](test_proje.py) ayrı çalışır. Yedi kontrol sırasında SQL Server bağlantısı açılmaz.
