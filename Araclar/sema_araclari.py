#!/usr/bin/env python3
"""
sema_araclari.py
----------------
02_Tablolar.sql dosyasını OKUR ve şunları üretir:
  1) Diyagram/ER_Diyagrami.mmd   (Mermaid ER kodu)
  2) Rapor/Tablo_Sozlugu.md      (tablo ve alan açıklamaları)
Neden? ER diyagramı ile SQL şemasının BİREBİR aynı olması gerekiyor.
Diyagramı elle çizmek yerine doğrudan SQL'den ürettiğimiz için
isim/tip/ilişki farkı oluşamaz.

Kullanım:  python3 -I Araclar/sema_araclari.py
"""
import re
import sys
from pathlib import Path

KOK = Path(__file__).resolve().parent.parent
SQL_DOSYASI = KOK / "SQL" / "02_Tablolar.sql"

# ---------------------------------------------------------------- açıklamalar
TABLO_AMACI = {
    "Universiteler": "Öğrencilerin okuduğu üniversiteler (arama/tekrar azaltma tablosu).",
    "Bolumler": "Üniversitelere bağlı bölümler.",
    "Binalar": "Yurt blokları; kız/erkek ayrımı bina düzeyinde tutulur.",
    "UcretTarifeleri": "Oda tiplerine göre aylık yurt ücreti tarifeleri.",
    "Gorevler": "Personel görev tanımları (güvenlik, temizlik vb.).",
    "Personeller": "Yurt personelinin kişisel ve iletişim bilgileri.",
    "PersonelGorevleri": "Personel-görev-bina-vardiya ataması (N-N ilişki çözümü).",
    "Ogrenciler": "Yurt öğrencilerinin kayıt bilgileri (soft delete: AktifMi).",
    "Odalar": "Binalardaki odalar ve oda kapasitesi.",
    "Yataklar": "Odalardaki tek tek yataklar ve doluluk durumu.",
    "Konaklamalar": "Öğrencinin bir yatakta kaldığı dönem (tarihçe tablosu).",
    "OdaDegisiklikleri": "Oda değişikliği geçmişi: eski ve yeni konaklamayı bağlar.",
    "Borclar": "Konaklamaya bağlı aylık ücret tahakkukları.",
    "Odemeler": "Borçlara yapılan (kısmi olabilen) ödemeler.",
    "Izinler": "Öğrenci izin talepleri ve onay durumu.",
    "GirisCikis": "Yurt kapısındaki giriş-çıkış hareketleri.",
    "AyrilmaKayitlari": "Yurttan ayrılış kayıtları (konaklamayı sonlandırır).",
    "IslemGecmisi": "Trigger'ların yazdığı denetim (audit) günlüğü.",
}

KOLON_ANLAMI = {
    "Universiteler.UniversiteID": "Üniversite kimliği (otomatik artan).",
    "Universiteler.UniversiteAdi": "Üniversitenin resmî adı; tekrar edemez.",
    "Bolumler.BolumID": "Bölüm kimliği.",
    "Bolumler.UniversiteID": "Bölümün bağlı olduğu üniversite.",
    "Bolumler.BolumAdi": "Bölüm adı; aynı üniversitede tekrar edemez.",
    "Binalar.BinaID": "Bina kimliği.",
    "Binalar.BinaAdi": "Bina/blok adı.",
    "Binalar.BinaTuru": "K = kız yurdu, E = erkek yurdu.",
    "Binalar.Adres": "Binanın adresi (isteğe bağlı).",
    "Binalar.AktifMi": "1 = kullanımda, 0 = kapalı.",
    "UcretTarifeleri.TarifeID": "Tarife kimliği.",
    "UcretTarifeleri.TarifeAdi": "Tarife adı (ör. 4 Kişilik Standart).",
    "UcretTarifeleri.AylikUcret": "Öğrencinin aylık ödeyeceği ücret (TL), sıfırdan büyük.",
    "UcretTarifeleri.Aciklama": "Tarife açıklaması.",
    "Gorevler.GorevID": "Görev kimliği.",
    "Gorevler.GorevAdi": "Görev adı; tekrar edemez.",
    "Gorevler.Aciklama": "Görev tanımı.",
    "Personeller.PersonelID": "Personel kimliği.",
    "Personeller.TCKimlikNo": "11 haneli T.C. kimlik no (başında 0 olamaz); metin olarak saklanır.",
    "Personeller.Ad": "Personelin adı.",
    "Personeller.Soyad": "Personelin soyadı.",
    "Personeller.Telefon": "Telefon (yalnızca rakam, 10-15 hane).",
    "Personeller.Eposta": "E-posta adresi; tekrar edemez.",
    "Personeller.IseGirisTarihi": "İşe başlama tarihi (varsayılan: bugün).",
    "Personeller.AktifMi": "1 = çalışıyor, 0 = ayrıldı (soft delete).",
    "PersonelGorevleri.PersonelGorevID": "Atama kimliği.",
    "PersonelGorevleri.PersonelID": "Göreve atanan personel.",
    "PersonelGorevleri.GorevID": "Atanan görev.",
    "PersonelGorevleri.BinaID": "Görevin yapıldığı bina.",
    "PersonelGorevleri.Vardiya": "Gunduz / Aksam / Gece.",
    "PersonelGorevleri.BaslangicTarihi": "Görev başlangıcı.",
    "PersonelGorevleri.BitisTarihi": "Görev bitişi; NULL ise devam ediyor.",
    "Ogrenciler.OgrenciID": "Öğrenci kimliği.",
    "Ogrenciler.OgrenciNo": "Üniversite öğrenci numarası; tekrar edemez.",
    "Ogrenciler.TCKimlikNo": "11 haneli T.C. kimlik no; tekrar edemez; metin olarak saklanır.",
    "Ogrenciler.Ad": "Öğrencinin adı.",
    "Ogrenciler.Soyad": "Öğrencinin soyadı.",
    "Ogrenciler.Cinsiyet": "K = kız, E = erkek (bina türüyle eşleştirmede kullanılır).",
    "Ogrenciler.DogumTarihi": "Doğum tarihi (1950 sonrası).",
    "Ogrenciler.Telefon": "Öğrenci telefonu (yalnızca rakam).",
    "Ogrenciler.Eposta": "E-posta; tekrar edemez.",
    "Ogrenciler.BolumID": "Öğrencinin bölümü (üniversite bu yoldan bulunur).",
    "Ogrenciler.Sinif": "Sınıf (0 = hazırlık, 1-6).",
    "Ogrenciler.VeliAdSoyad": "Acil durumda aranacak veli.",
    "Ogrenciler.VeliTelefon": "Veli telefonu.",
    "Ogrenciler.KayitTarihi": "Sisteme kayıt tarihi (varsayılan: bugün).",
    "Ogrenciler.AktifMi": "1 = aktif kayıt, 0 = pasif (soft delete).",
    "Odalar.OdaID": "Oda kimliği.",
    "Odalar.BinaID": "Odanın bulunduğu bina.",
    "Odalar.OdaNo": "Oda numarası; bina içinde tekrar edemez.",
    "Odalar.Kat": "Kat (0 = zemin).",
    "Odalar.Kapasite": "Odaya yerleştirilebilecek en fazla öğrenci/yatak (1-6).",
    "Odalar.TarifeID": "Odanın ücret tarifesi.",
    "Odalar.AktifMi": "1 = kullanıma açık, 0 = kapalı.",
    "Yataklar.YatakID": "Yatak kimliği.",
    "Yataklar.OdaID": "Yatağın odası.",
    "Yataklar.YatakNo": "Oda içindeki yatak numarası.",
    "Yataklar.Durum": "Bos / Dolu / Bakimda (Bos-Dolu'yu trigger günceller).",
    "Konaklamalar.KonaklamaID": "Konaklama kimliği.",
    "Konaklamalar.OgrenciID": "Kalan öğrenci.",
    "Konaklamalar.YatakID": "Kalınan yatak.",
    "Konaklamalar.GirisTarihi": "Yatağa giriş tarihi.",
    "Konaklamalar.CikisTarihi": "Çıkış tarihi; NULL ise konaklama AKTİF.",
    "Konaklamalar.Aciklama": "Serbest not.",
    "OdaDegisiklikleri.DegisiklikID": "Değişiklik kimliği.",
    "OdaDegisiklikleri.EskiKonaklamaID": "Kapatılan (eski) konaklama.",
    "OdaDegisiklikleri.YeniKonaklamaID": "Açılan (yeni) konaklama.",
    "OdaDegisiklikleri.DegisiklikTarihi": "İşlemin yapıldığı an.",
    "OdaDegisiklikleri.Neden": "Oda değişikliği sebebi.",
    "OdaDegisiklikleri.IslemYapanPersonelID": "İşlemi yapan personel.",
    "Borclar.BorcID": "Borç kimliği.",
    "Borclar.KonaklamaID": "Borcun ait olduğu konaklama.",
    "Borclar.Donem": "Borç dönemi (ayın 1'i).",
    "Borclar.Tutar": "Tahakkuk eden tutar (TL); tarifeden kopyalanır.",
    "Borclar.SonOdemeTarihi": "Son ödeme günü.",
    "Borclar.Durum": "Odenmedi / Kismi / Odendi (Odemeler trigger'ı günceller).",
    "Odemeler.OdemeID": "Ödeme kimliği.",
    "Odemeler.BorcID": "Ödemenin yapıldığı borç.",
    "Odemeler.Tutar": "Ödenen tutar (TL), sıfırdan büyük.",
    "Odemeler.OdemeTarihi": "Ödemenin alındığı an.",
    "Odemeler.OdemeYontemi": "Nakit / Havale / KrediKarti.",
    "Odemeler.MakbuzNo": "Makbuz numarası; tekrar edemez.",
    "Odemeler.AlanPersonelID": "Ödemeyi alan personel.",
    "Izinler.IzinID": "İzin kimliği.",
    "Izinler.OgrenciID": "İzin isteyen öğrenci.",
    "Izinler.IzinTuru": "Gunluk / HaftaSonu / Mazeret / Saglik.",
    "Izinler.BaslangicTarihi": "İzin başlangıç zamanı.",
    "Izinler.BitisTarihi": "İzin bitiş zamanı (başlangıçtan sonra olmalı).",
    "Izinler.Neden": "İzin sebebi.",
    "Izinler.Durum": "Beklemede / Onaylandi / Reddedildi / Iptal.",
    "Izinler.TalepTarihi": "Talebin oluşturulduğu an.",
    "Izinler.OnaylayanPersonelID": "Kararı veren personel (onay/redde zorunlu).",
    "GirisCikis.HareketID": "Hareket kimliği.",
    "GirisCikis.OgrenciID": "Giren/çıkan öğrenci.",
    "GirisCikis.HareketTuru": "Giris veya Cikis.",
    "GirisCikis.HareketZamani": "Hareketin zamanı.",
    "GirisCikis.IzinID": "Çıkışın dayandığı izin (gece çıkışında zorunlu).",
    "GirisCikis.KaydedenPersonelID": "Hareketi kaydeden (ör. güvenlik) personel.",
    "GirisCikis.Aciklama": "Serbest not.",
    "AyrilmaKayitlari.AyrilmaID": "Ayrılma kimliği.",
    "AyrilmaKayitlari.KonaklamaID": "Sonlandırılan konaklama (1-1).",
    "AyrilmaKayitlari.AyrilmaTarihi": "Ayrılış tarihi.",
    "AyrilmaKayitlari.AyrilmaNedeni": "Mezuniyet / KendiIstegi / Disiplin / DonemSonu / Diger.",
    "AyrilmaKayitlari.Aciklama": "Serbest not.",
    "AyrilmaKayitlari.OdaTeslimEdildiMi": "1 = oda ve eşyalar teslim alındı.",
    "AyrilmaKayitlari.IslemYapanPersonelID": "İşlemi yapan personel.",
    "IslemGecmisi.LogID": "Günlük kaydı kimliği.",
    "IslemGecmisi.TabloAdi": "Değişen tablonun adı.",
    "IslemGecmisi.KayitID": "Değişen satırın ID değeri.",
    "IslemGecmisi.IslemTuru": "INSERT / UPDATE / DELETE.",
    "IslemGecmisi.Aciklama": "Kısa açıklama.",
    "IslemGecmisi.EskiDeger": "Değişiklik öncesi değerler.",
    "IslemGecmisi.YeniDeger": "Değişiklik sonrası değerler.",
    "IslemGecmisi.IslemZamani": "Kaydın yazıldığı an.",
    "IslemGecmisi.KullaniciAdi": "İşlemi yapan SQL oturumu (SUSER_SNAME).",
}


# ---------------------------------------------------------------- ayrıştırıcı
def yorumlari_temizle(sql: str) -> str:
    sql = re.sub(r"/\*.*?\*/", "", sql, flags=re.S)
    sql = re.sub(r"--[^\n]*", "", sql)
    return sql


def ust_duzey_bol(metin: str):
    """Parantez derinliği 0 iken virgüllerden böler."""
    parcalar, derinlik, son = [], 0, 0
    for i, c in enumerate(metin):
        if c == "(":
            derinlik += 1
        elif c == ")":
            derinlik -= 1
        elif c == "," and derinlik == 0:
            parcalar.append(metin[son:i])
            son = i + 1
    parcalar.append(metin[son:])
    return [" ".join(p.split()) for p in parcalar if p.strip()]


def eslesen_parantez(metin: str, baslangic: int) -> int:
    derinlik = 0
    for i in range(baslangic, len(metin)):
        if metin[i] == "(":
            derinlik += 1
        elif metin[i] == ")":
            derinlik -= 1
            if derinlik == 0:
                return i
    raise ValueError("Parantez kapanmadı")


# Tablo ve alan adlarını SQL tanımlarından okuyorum. Bu işlem sunucuya bağlanmaz.
def sema_oku():
    sql = yorumlari_temizle(SQL_DOSYASI.read_text(encoding="utf-8"))
    tablolar = {}
    for m in re.finditer(r"CREATE TABLE dbo\.(\w+)\s*\(", sql):
        ad = m.group(1)
        acilis = m.end() - 1
        kapanis = eslesen_parantez(sql, acilis)
        govde = sql[acilis + 1:kapanis]
        kolonlar, tablo_kisitlari = [], []
        for oge in ust_duzey_bol(govde):
            if oge.upper().startswith("CONSTRAINT"):
                tablo_kisitlari.append(oge)
                continue
            km = re.match(r"(\w+)\s+([A-Z][A-Z0-9]*(?:\(\s*[\w, ]+\s*\))?)\s*(.*)", oge)
            adi, tip, geri = km.group(1), km.group(2).replace(" ", ""), km.group(3)
            kolon = {
                "ad": adi,
                "tip": tip,
                "identity": "IDENTITY" in geri.upper(),
                "not_null": "NOT NULL" in geri.upper(),
                "pk": "PRIMARY KEY" in geri.upper(),
                "unique": bool(re.search(r"\bUNIQUE\b", geri)),
                "fk": None,
                "default": None,
                "check": [],
            }
            fk = re.search(r"REFERENCES dbo\.(\w+)\((\w+)\)", geri)
            if fk:
                kolon["fk"] = (fk.group(1), fk.group(2))
            for dm in re.finditer(r"DEFAULT\s*\(", geri):
                s = dm.end() - 1
                e = eslesen_parantez(geri, s)
                kolon["default"] = geri[s + 1:e]
            for cm in re.finditer(r"CHECK\s*\(", geri):
                s = cm.end() - 1
                e = eslesen_parantez(geri, s)
                kolon["check"].append(geri[s + 1:e])
            kolonlar.append(kolon)
        tablolar[ad] = {"kolonlar": kolonlar, "tablo_kisitlari": tablo_kisitlari}
    return tablolar


def tablo_duzeyi_unique(tablo):
    """Tek kolonlu tablo-düzeyi UNIQUE ve çok kolonlu UNIQUE listesi."""
    tekler, coklar = set(), []
    for k in tablo["tablo_kisitlari"]:
        m = re.search(r"UNIQUE\s*\(([^)]*)\)", k)
        if m:
            kolonlar = [x.strip() for x in m.group(1).split(",")]
            if len(kolonlar) == 1:
                tekler.add(kolonlar[0])
            else:
                coklar.append(kolonlar)
    return tekler, coklar


# ---------------------------------------------------------------- Mermaid
def mermaid_tip(tip: str) -> str:
    return re.sub(r"[(),]", "_", tip).strip("_").replace("__", "_")


# Tablolar ile aralarındaki bağlantıları Mermaid metnine çeviriyorum.
def mermaid_uret(tablolar) -> str:
    satirlar = ["erDiagram"]
    iliskiler = []
    for ad, t in tablolar.items():
        tekler, _ = tablo_duzeyi_unique(t)
        satirlar.append(f"    {ad} {{")
        for k in t["kolonlar"]:
            anahtar = []
            if k["pk"]:
                anahtar.append("PK")
            if k["fk"]:
                anahtar.append("FK")
            if (k["unique"] or k["ad"] in tekler) and not k["pk"]:
                anahtar.append("UK")
            etiket = ", ".join(anahtar)
            satirlar.append(f"        {mermaid_tip(k['tip'])} {k['ad']}" + (f" {etiket}" if etiket else ""))
            if k["fk"]:
                tekil = k["unique"] or k["ad"] in tekler
                if tekil:
                    sembol = "||--o|"
                elif not k["not_null"]:
                    sembol = "|o--o{"
                else:
                    sembol = "||--o{"
                iliskiler.append(f'    {k["fk"][0]} {sembol} {ad} : "{k["ad"]}"')
        satirlar.append("    }")
    satirlar.append("")
    satirlar.extend(iliskiler)
    return "\n".join(satirlar) + "\n"


# ---------------------------------------------------------------- Sözlük
def kisa_check(c: str) -> str:
    return " ".join(c.split())


# Sütun tiplerini ve açıklamaları alan sözlüğüne aktarıyorum.
def sozluk_uret(tablolar) -> str:
    eksik = []
    cikti = ["# Tablo ve Alan Sözlüğü", "",
             "> Bu dosya `SQL/02_Tablolar.sql` dosyasından otomatik üretilmiştir "
             "(`Araclar/sema_araclari.py`). Elle düzenlemeyin; SQL değişirse yeniden üretin.", ""]
    for no, (ad, t) in enumerate(tablolar.items(), 1):
        tekler, coklar = tablo_duzeyi_unique(t)
        cikti.append(f"## {no}. {ad}")
        cikti.append("")
        cikti.append(f"**Amaç:** {TABLO_AMACI[ad]}")
        cikti.append("")
        cikti.append("| Alan | Veri tipi | NULL | Anahtar | Kısıtlama / varsayılan | Anlamı |")
        cikti.append("|---|---|---|---|---|---|")
        for k in t["kolonlar"]:
            anahtar = []
            if k["pk"]:
                anahtar.append("PK")
            if k["fk"]:
                anahtar.append(f"FK → {k['fk'][0]}.{k['fk'][1]}")
            kis = []
            if k["identity"]:
                kis.append("IDENTITY")
            if k["unique"] or k["ad"] in tekler:
                kis.append("UNIQUE")
            for c in k["check"]:
                kis.append("CHECK " + kisa_check(c))
            if k["default"] is not None:
                kis.append("DEFAULT " + k["default"])
            anlam = KOLON_ANLAMI.get(f"{ad}.{k['ad']}")
            if anlam is None:
                eksik.append(f"{ad}.{k['ad']}")
                anlam = "?"
            cikti.append(
                "| {} | {} | {} | {} | {} | {} |".format(
                    k["ad"], k["tip"], "NOT NULL" if k["not_null"] else "NULL",
                    "; ".join(anahtar) or "-", "<br>".join(kis).replace("|", "\\|") or "-", anlam)
            )
        ek = []
        for c in coklar:
            ek.append("UNIQUE (" + ", ".join(c) + ")")
        for k in t["tablo_kisitlari"]:
            m = re.match(r"CONSTRAINT \w+ CHECK \((.*)\)$", k)
            if m:
                ek.append("CHECK " + m.group(1))
        if ek:
            cikti.append("")
            cikti.append("**Tablo düzeyi kısıtlar:** " + "; ".join(f"`{e}`" for e in ek))
        cikti.append("")
    if eksik:
        print("EKSİK AÇIKLAMA:", eksik, file=sys.stderr)
        sys.exit(1)
    return "\n".join(cikti)


def ozet(tablolar):
    toplam_kolon = sum(len(t["kolonlar"]) for t in tablolar.values())
    fk = sum(1 for t in tablolar.values() for k in t["kolonlar"] if k["fk"])
    print(f"{len(tablolar)} tablo, {toplam_kolon} kolon, {fk} foreign key")


if __name__ == "__main__":
    tablolar = sema_oku()
    ozet(tablolar)
    (KOK / "Diyagram").mkdir(exist_ok=True)
    (KOK / "Diyagram" / "ER_Diyagrami.mmd").write_text(mermaid_uret(tablolar), encoding="utf-8")
    (KOK / "Rapor" / "Tablo_Sozlugu.md").write_text(sozluk_uret(tablolar), encoding="utf-8")
    print("Üretildi: Diyagram/ER_Diyagrami.mmd, Rapor/Tablo_Sozlugu.md")
