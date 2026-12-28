# Windows üzerinde kurulum

[English setup](README.md#run-on-windows) · [Türkçe proje özeti](README.tr.md)

## 1. Sunucu ve bağlantı

Windows üzerinde SQL Server, SQL Server Management Studio (SSMS), Python 3.10 veya üzeri, Tkinter ve Microsoft ODBC Driver 18 for SQL Server kullanılıyor. Otomatik kurulum için ayrıca `sqlcmd` gerekiyor. SSMS tek başına SQL Server hizmetini kurmaz.

> [!WARNING]
> `02_Tablolar.sql`, `YurtYonetimDB` içindeki proje tablolarını siler. `Kurulum.bat` ve `00_TumunuCalistir.sql` bu adımı içerir. İlk kurulumda ayrı bir deneme sunucusu kullan. Mevcut kurulumu açmak için doğrudan 4. adıma geç.

PowerShell'i projenin ana klasöründe aç. SSMS'te bağlandığın sunucu adını kontrol et. Varsayılan SQL Server örneği `.\SQLEXPRESS`. Windows hesabının veri tabanı ve nesne oluşturma yetkisi olmalı.

## 2. Veri tabanını kur

Aşağıdaki iki yöntemden birini seç.

### Otomatik kurulum

```powershell
.\SQL\Kurulum.bat
```

Sunucu farklıysa bu komutun yerine örneğin `.\SQL\Kurulum.bat "BILGISAYAR\ORNEK"` kullan. Sunucuyu kontrol ettikten sonra E ile onayla veya H ile iptal et. Hata ayrıntıları `SQL/kurulum_log.txt` içine yazılır. Python ayarları BAT dosyasının hedefini belirlemez.

### SSMS ile elle kurulum

Her dosyayı aynı sunucuda ayrı ayrı açıp tamamını F5 ile çalıştır. Bir hata alırsan sonraki adıma geçmeden İletiler sekmesine bak.

| Sıra | Dosya | Görev |
|---|---|---|
| 1 | [01_Veritabani.sql](SQL/01_Veritabani.sql) | YurtYonetimDB oluşturur |
| 2 | [02_Tablolar.sql](SQL/02_Tablolar.sql) | Tabloları yeniden oluşturur |
| 3 | [03_OrnekVeriler.sql](SQL/03_OrnekVeriler.sql) | Örnek verileri yükler |
| 4 | [05_StoredProcedures.sql](SQL/05_StoredProcedures.sql) | Saklı yordamları oluşturur |
| 5 | [06_Triggers.sql](SQL/06_Triggers.sql) | Tetikleyicileri tanımlar |
| 6 | [09_Goruntuler.sql](SQL/09_Goruntuler.sql) | Görünümleri oluşturur |

## 3. Başlangıç verisini doğrula

- [Kurulum_Kontrol.sql](SQL/Kurulum_Kontrol.sql) çıktısındaki altı satırda `TAMAM` beklenir.
- [08_Testler.sql](SQL/08_Testler.sql) dosyasını arayüzden kayıt değiştirmeden önce tek seferde çalıştır. İlk sonuç senaryoları, ikinci sonuç sayıları, üçüncüsü başarısız testleri gösterir. [Sonuçları yorumlama](Test/Test_Sonuclari.md).
- [04_Sorgular.sql](SQL/04_Sorgular.sql) yalnızca okur. Örnek veride 13 aktif konaklama ve 34.600 TL toplam bakiye bulunur.
- [07_Transactions.sql](SQL/07_Transactions.sql) kurulumun parçası değildir. Dört senaryoyu sırasıyla, testlerden sonra çalıştır. İlk ve üçüncü senaryo oda değişikliği geçmişine kalıcı kayıt ekler.

## 4. Uygulamayı aç

Varsayılan bağlantı yerel SQL Server Express ve Windows kimlik doğrulamasını kullanır. Farklı bir sunucu için [ayarlar.example.json](Arayuz/YurtYonetimPy/ayarlar.example.json) dosyasını aynı klasöre `ayarlar.json` adıyla kopyala ve `SERVER` değerini değiştir. JSON içinde ters eğik çizgiyi iki kez yaz. Bağlantıda önce `YURT_DB_CONNECTION` ortam değişkeni, ardından yerel ayar dosyası, son olarak [db.py](Arayuz/YurtYonetimPy/db.py) içindeki varsayılan değer okunur.

İlk çalıştırmada proje kökünde sanal ortamı oluştur ve bağımlılığı yükle.

```powershell
py -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r .\Arayuz\YurtYonetimPy\requirements.txt
```

Uygulamayı açmak için sonraki çalıştırmalarda da bu komutu kullan.

```powershell
.\.venv\Scripts\python.exe .\Arayuz\YurtYonetimPy\yurt_app.py
```

Bağlantı kurulamazsa sunucu adını, SQL Server hizmetini, ODBC sürücüsünü ve etkin ortam değişkenini kontrol et. Personel seçimi için sağ üstteki listeyi kullan. Raporlar sekmesindeki 8. ve 13. sorgular sunucu tarihine göre çalışır. SQL dosyasındaki sabit tarih 20 Aralık 2026 olduğu için sonuçlar farklı olabilir.

## 5. Geliştirici araçları

- `py -m unittest discover -s Test -v` pencere açmadan yedi Python kontrolünü çalıştırır. Tkinter kurulu olmalı.
- `py Araclar/arayuz_duman_testi.py` grafik ortamında örnek veritabanı nesnesiyle sekmeleri dener.
- `py Araclar/rapor_uret.py` SQL sorgularından `raporlar.py` dosyasını yeniden üretir.
- `py Araclar/sema_araclari.py` alan sözlüğünü ve Mermaid dosyasını yeniden yazar. PNG diyagramını ayrıca güncellemek gerekir.

Yerel ayarları, gerçek öğrenci kayıtlarını, veri tabanı yedeklerini ve CSV dışa aktarımlarını Git'e dahil etme.
