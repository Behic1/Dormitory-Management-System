# Test planı

29 geçerli ve 70 hatalı işlem senaryosu var. Hatalı bir işlemde beklediğim hata kodu gelirse test başarılı sayılıyor. Tüm beklenen değerler Beklenen_Sonuclar.csv dosyasında, çalıştırma özeti Test_Sonuclari.md dosyasında yer alıyor.


## Öğrenci

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T01 | Geçerli öğrenci ekleme (usp_OgrenciEkle) | Başarılı | 1 kayıt; AktifMi=1 |
| T02 | Aynı T.C. kimlik numarasıyla ikinci öğrenci (prosedür) | Hatalı | Hata 51002 |
| T03 | Geçersiz T.C. kimlik numarası (11 haneli değil) | Hatalı | Hata 51001 |
| T04 | Geçersiz cinsiyet değeriyle doğrudan INSERT (CHECK kısıtı) | Hatalı | Hata 547 |
| T05 | Aynı T.C. ile doğrudan INSERT (UNIQUE kısıtı) | Hatalı | Hata 2627 |
| T06 | Var olmayan bölümle öğrenci ekleme | Hatalı | Hata 51005 |
| T07 | Öğrenci güncelleme ve işlem geçmişi kaydı (usp_OgrenciGuncelle + trigger) | Başarılı | 05059990000\|1 |
| T08 | Yurtta olmayan öğrenciyi pasifleştirme (usp_OgrenciPasifle) | Başarılı | 0 |
| T09 | Yurtta kalan öğrenciyi pasifleştirme | Hatalı | Hata 51008 |
| T10 | DELETE komutu fiziksel silme yerine pasifleştirir (INSTEAD OF DELETE) | Başarılı | 1\|0\|1 |
| T11 | Yurtta kalan öğrenciyi DELETE ile silme | Hatalı | Hata 52030 |
| T12 | Yurtta kalan öğrenciyi UPDATE ile pasifleştirme | Hatalı | Hata 52032 |
| T13 | Yurtta kalan öğrencinin cinsiyetini değiştirme | Hatalı | Hata 52031 |

## Yerleştirme

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T14 | Başarılı yerleştirme: Tuna -> B202 yatak 1 (yatak Dolu, ilk ay borcu açılır) | Başarılı | Dolu\|1\|3200.00 |
| T15 | Dolu yatağa yerleştirme (B101-1: Mehmet) | Hatalı | Hata 51014 |
| T16 | Kapasitesi dolu odaya yerleştirme (B201) | Hatalı | Hata 51018 |
| T17 | Kız öğrenciyi erkek binasına yerleştirme | Hatalı | Hata 51017 |
| T18 | Bakımdaki yatağa yerleştirme (C102-4) | Hatalı | Hata 51015 |
| T19 | Pasif (mezun) öğrenciyi yerleştirme | Hatalı | Hata 51011 |
| T20 | Zaten yurtta kalan öğrenciyi tekrar yerleştirme | Hatalı | Hata 51012 |
| T21 | Var olmayan öğrenciyi yerleştirme | Hatalı | Hata 51010 |
| T22 | Var olmayan yatağa yerleştirme | Hatalı | Hata 51013 |
| T23 | Doğrudan INSERT: dolu yatağa ikinci aktif öğrenci (benzersiz indeks) | Hatalı | Hata 2601 |
| T24 | Doğrudan INSERT: cinsiyet-bina uyumsuzluğu (trigger) | Hatalı | Hata 52003 |
| T25 | Doğrudan INSERT: bakımdaki yatak (trigger) | Hatalı | Hata 52002 |
| T26 | Doğrudan INSERT: yatakta tarih çakışması (trigger) | Hatalı | Hata 52005 |
| T27 | Doğrudan INSERT: öğrencide tarih çakışması (trigger) | Hatalı | Hata 52006 |
| T28 | Konaklama kaydının yatağını doğrudan UPDATE ile değiştirme | Hatalı | Hata 52010 |
| T29 | Kapanmış konaklamayı yeniden açma | Hatalı | Hata 52012 |
| T30 | Konaklama kaydını silme (geçmiş korunur) | Hatalı | Hata 52100 |

## Oda değişikliği

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T31 | Başarılı oda değişikliği: Mustafa B101-3 -> B102-3 (3 tablo birlikte) | Başarılı | Bos\|Dolu\|1\|1 |
| T32 | Dolu yatağa oda değişikliği | Hatalı | Hata 51023 |
| T33 | Aktif konaklaması olmayan öğrencinin oda değişikliği | Hatalı | Hata 51020 |
| T34 | Kız öğrenciyi erkek binasındaki yatağa taşıma | Hatalı | Hata 51025 |
| T35 | Aynı yatağa 'değişiklik' | Hatalı | Hata 51024 |
| T36 | Pasif personelle oda değişikliği | Hatalı | Hata 51021 |
| T37 | Nedensiz oda değişikliği | Hatalı | Hata 51028 |
| T38 | Hatalı oda değişikliği hiçbir izi bırakmaz (atomiklik) | Başarılı | 12 |
| T39 | Tutarsız oda değişikliği kaydı (farklı öğrenciler, kapanmamış konaklama) | Hatalı | Hata 52070 |

## Ödeme

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T40 | Kısmi ödeme sonra kalanı ödeme: Kismi -> Odendi (usp_OdemeAl + trigger) | Başarılı | Kismi\|Odendi\|0.00 |
| T41 | Negatif tutarlı ödeme (prosedür) | Hatalı | Hata 51031 |
| T42 | Var olmayan borca ödeme | Hatalı | Hata 51030 |
| T43 | Kalan borçtan fazla ödeme (prosedür) | Hatalı | Hata 51035 |
| T44 | Tamamen ödenmiş borca ödeme | Hatalı | Hata 51034 |
| T45 | Doğrudan INSERT: negatif ödeme (CHECK kısıtı) | Hatalı | Hata 547 |
| T46 | Doğrudan INSERT: var olmayan borç (FOREIGN KEY) | Hatalı | Hata 547 |
| T47 | Doğrudan INSERT: fazla ödeme (trigger) | Hatalı | Hata 52020 |
| T48 | Ödeme silinince borç durumu geri hesaplanır ve silme kaydedilir (DELETE trigger) | Başarılı | Odenmedi\|1 |
| T49 | Ödeme tutarı güncellenince borç durumu yeniden hesaplanır (UPDATE trigger) | Başarılı | Odendi |
| T50 | Sebepsiz ödeme silme (usp_OdemeSil) | Hatalı | Hata 51037 |
| T51 | Ödeme silme prosedürü (usp_OdemeSil) | Başarılı | Odenmedi |
| T52 | Aylık borç oluşturma ve tekrarında çift kayıt açmama (usp_AylikBorcOlustur) | Başarılı | 13\|0 |
| T53 | Ayın ilk günü olmayan borç dönemi | Hatalı | Hata 51040 |

## İzin

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T54 | Geçerli izin talebi (usp_IzinOlustur): durum Beklemede | Başarılı | Beklemede |
| T55 | Bitişi başlangıçtan önce olan izin | Hatalı | Hata 51051 |
| T56 | Yurtta kalmayan öğrenciye izin (prosedür) | Hatalı | Hata 51050 |
| T57 | Çakışan izin (Zeynep'in bekleyen izniyle) | Hatalı | Hata 51053 |
| T58 | Günlük izin iki güne yayılamaz | Hatalı | Hata 51054 |
| T59 | Bekleyen izni onaylama (usp_IzinKararVer) | Başarılı | Onaylandi\|2 |
| T60 | Reddedilmiş izni tekrar onaylama (prosedür) | Hatalı | Hata 51061 |
| T61 | Reddedilmiş izni doğrudan UPDATE ile onaylama (trigger) | Hatalı | Hata 52042 |
| T62 | Onaylayan personel olmadan onay (CHECK kısıtı) | Hatalı | Hata 547 |
| T63 | Doğrudan INSERT: yurtta kalmayan öğrenciye izin (trigger) | Hatalı | Hata 52040 |
| T64 | Doğrudan INSERT: çakışan izin (trigger) | Hatalı | Hata 52041 |

## Giriş-çıkış

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T65 | Gündüz çıkışı (izin gerekmez) | Başarılı | 3 |
| T66 | İzinsiz gece çıkışı (23:00-06:00) | Hatalı | Hata 52052 |
| T67 | Art arda iki çıkış kaydı | Hatalı | Hata 52051 |
| T68 | Onaylı izinle gece çıkışı (Hakan, izin 11) | Başarılı | 3 |
| T69 | Yurtta kalmayan öğrenci için hareket kaydı | Hatalı | Hata 51070 |
| T70 | Giriş kaydına izin bağlama | Hatalı | Hata 52053 |
| T71 | Pasif personelle hareket kaydı | Hatalı | Hata 51071 |

## Ayrılma

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T72 | Ödenmemiş borcu olan öğrencinin ayrılması (Oğuz) | Hatalı | Hata 51084 |
| T73 | Odayı teslim etmeden ayrılma | Hatalı | Hata 51085 |
| T74 | Başarılı ayrılış: konaklama kapanır, yatak Bos olur (Ayşe) | Başarılı | 1\|Bos\|0 |
| T75 | Mezuniyet ayrılışında öğrenci pasifleşir (Elif) | Başarılı | 0 |
| T76 | Aktif konaklaması olmayan öğrencinin ayrılışı | Hatalı | Hata 51080 |
| T77 | Giriş tarihinden önceki ayrılma tarihi (prosedür) | Hatalı | Hata 51083 |
| T78 | Doğrudan INSERT: kapanmış konaklama için ayrılma kaydı (trigger) | Hatalı | Hata 52060 |
| T79 | Doğrudan INSERT: giriş tarihinden önce ayrılma (trigger) | Hatalı | Hata 52061 |

## Oda ve yatak

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T80 | Kapasitesini aşan yatak ekleme (B201 kapasite 2) | Hatalı | Hata 52080 |
| T81 | Oda kapasitesini yerleşik öğrenci sayısının altına düşürme | Hatalı | Hata 52090 |
| T82 | Dolu yatağı elle 'Bos' yapma | Hatalı | Hata 52083 |
| T83 | Dolu yatağı doğrudan bakıma alma | Hatalı | Hata 52082 |
| T84 | Boş yatağı bakıma alma ve kaydetme (usp_YatakBakimDurumu) | Başarılı | Bakimda\|1 |
| T85 | Dolu yatağı prosedürle bakıma alma | Hatalı | Hata 51141 |
| T86 | İçinde öğrenci olan odayı kapatma | Hatalı | Hata 52091 |

## Personel

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T87 | Personele görev atama (usp_PersonelGorevAta) | Başarılı | 1 |
| T88 | Aynı görev atamasını tekrarlama | Hatalı | Hata 51090 |
| T89 | Personeli pasifleştirme: görevleri de biter (2 tablo) | Başarılı | 0\|0 |
| T90 | Aynı T.C. ile personel ekleme | Hatalı | Hata 51101 |
| T91 | Yeni personel ekleme | Başarılı | Test Personel\|1 |

## Rapor ve görünüm

| No | Senaryo | Tür | Beklenen sonuç |
|---|---|---|---|
| T92 | Boş yatak raporu (tümü) | Başarılı | 13 |
| T93 | Boş yatak raporu (yalnızca erkek binaları) | Başarılı | 8 |
| T94 | Borçlu öğrenciler raporu | Başarılı | 8\|12800.00 |
| T95 | Var olmayan öğrencinin borç raporu | Hatalı | Hata 51130 |
| T96 | Oda değişikliği yapan öğrencinin konaklama geçmişi | Başarılı | 2 |
| T97 | vw_AktifKonaklamalar satır sayısı | Başarılı | 13 |
| T98 | vw_BorcDurumu toplam kalan borç | Başarılı | 34600.00 |
| T99 | vw_YatakDurumu: dolu yatak sayısı ile aktif konaklama sayısı eşit | Başarılı | 13\|13 |
