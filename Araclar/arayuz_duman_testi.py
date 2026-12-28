#!/usr/bin/env python3
"""
arayuz_duman_testi.py - Python/Tkinter arayüzünü SAHTE bir veritabanıyla uçtan uca dener.

NE İŞE YARAR?
  SQL Server olmayan bir makinede bile şunları yakalar:
   - Arayüz açılırken/yenilenirken bir hata var mı?
   - Her düğmenin çağırdığı stored procedure'ün PARAMETRE ADLARI gerçek 05_StoredProcedures.sql ile
     birebir uyuyor mu? (zorunlu parametre eksik mi, olmayan parametre mi gönderiliyor?)
   - SQL metinlerindeki @parametreler için değer verilmiş mi?
   - Basit SELECT'lerde istenen sütunlar tablo/görünümde gerçekten var mı? (02 ve 09 dosyalarına göre)
NE YAPMAZ?
  İş kurallarını (SP/trigger) çalıştırmaz; onlar için SQL/08_Testler.sql vardır.

ÇALIŞTIRMA (ekransız ortam): xvfb-run python3 Araclar/arayuz_duman_testi.py
"""
import re
import sys
import tempfile
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path

KOK = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(KOK / "Arayuz" / "YurtYonetimPy"))

import db  # noqa: E402
import ui  # noqa: E402

# ---------------------------------------------------------------- gerçek şema bilgisi
SQL02 = (KOK / "SQL" / "02_Tablolar.sql").read_text(encoding="utf-8")
SQL05 = (KOK / "SQL" / "05_StoredProcedures.sql").read_text(encoding="utf-8")
SQL09 = (KOK / "SQL" / "09_Goruntuler.sql").read_text(encoding="utf-8")


def ust_duzey_bol(metin, ayirac=","):
    """Parantez içindekileri bölmeden, üst düzey virgüllerden böler."""
    parcalar, derin, bas = [], 0, 0
    for i, ch in enumerate(metin):
        if ch == "(":
            derin += 1
        elif ch == ")":
            derin -= 1
        elif ch == ayirac and derin == 0:
            parcalar.append(metin[bas:i])
            bas = i + 1
    parcalar.append(metin[bas:])
    return [p.strip() for p in parcalar if p.strip()]


def secim_listesi(sql):
    """İlk SELECT'in sütun listesini (metin) verir; üst düzey FROM'a kadar."""
    m = re.search(r"\bSELECT\b\s+(?:DISTINCT\s+)?(?:TOP\s+\d+\s+)?", sql, re.I)
    if not m:
        return None
    gövde, derin = sql[m.end():], 0
    for i, ch in enumerate(gövde):
        if ch == "(":
            derin += 1
        elif ch == ")":
            derin -= 1
        elif derin == 0 and re.match(r"\sFROM\s", gövde[i:i + 6], re.I):
            return gövde[:i]
    return gövde


def cikti_kolonlari(sql):
    liste = secim_listesi(sql)
    if liste is None:
        return ["Kolon"]
    adlar = []
    for oge in ust_duzey_bol(liste):
        oge = re.sub(r"\s+", " ", oge)
        m = re.search(r"\bAS\s+(\w+)\s*$", oge, re.I)
        adlar.append(m.group(1) if m else re.split(r"[.\s]", oge)[-1])
    return adlar


# tablo -> sütunlar (02), görünüm -> sütunlar (09)
NESNELER = {}
for m in re.finditer(r"CREATE TABLE dbo\.(\w+)\s*\((.*?)\n\);", SQL02, re.S):
    NESNELER[m.group(1)] = {l.split()[0] for l in m.group(2).splitlines()
                           if re.match(r"\s+[A-Za-z]\w*\s+[A-Z]", l) and not l.strip().startswith(("CONSTRAINT", "--"))}
for m in re.finditer(r"CREATE OR ALTER VIEW dbo\.(\w+)\s+AS\s+SELECT(.*?)\n\s*FROM\b", SQL09, re.S | re.I):
    NESNELER[m.group(1)] = set(cikti_kolonlari("SELECT " + m.group(2) + " FROM x"))

# prosedür -> {parametre: (zorunlu_mu, output_mu)}
PROSEDURLER = {}
for m in re.finditer(r"CREATE OR ALTER PROCEDURE dbo\.(\w+)\s*(.*?)\nAS\b", SQL05, re.S):
    ps = {}
    for satir in m.group(2).splitlines():
        s = re.match(r"\s*@(\w+)\s+([A-Z]+(?:\([^)]*\))?)\s*(=\s*\S+)?\s*(OUTPUT)?", satir.strip().rstrip(","))
        if s:
            ps[s.group(1)] = (s.group(3) is None, s.group(4) is not None)
    PROSEDURLER[m.group(1)] = ps


# Bu kontrol basit sütun adlarını karşılaştırır. SQL Server üzerinde sorgu çalıştırmaz.
def basit_sutun_kontrolu(sql):
    """Tek nesneli, JOIN'siz SELECT'lerde sütun adlarını gerçek şemayla karşılaştırır."""
    if re.search(r"\bJOIN\b|\bUNION\b|\bWITH\b", sql, re.I):
        return
    f = re.search(r"\sFROM\s+dbo\.(\w+)", sql, re.I)
    liste = secim_listesi(sql)
    if not f or f.group(1) not in NESNELER or liste is None:
        return
    gecerli = NESNELER[f.group(1)]
    for oge in ust_duzey_bol(liste):
        ad = re.sub(r"\s+AS\s+\w+\s*$", "", oge, flags=re.I).strip()
        if re.fullmatch(r"\w+", ad) and ad != "*":
            assert ad in gecerli, f"{f.group(1)} nesnesinde '{ad}' sütunu yok. SQL: {sql[:90]}"


# ---------------------------------------------------------------- sahte veritabanı
def sahte_deger(kolon, n):
    k = kolon.lower()
    if k.endswith("id") and k != "aktifmi":
        return n
    if k == "durum":
        return ("Odenmedi", "Odendi")[n - 1]
    if k == "cinsiyet":
        return "K"
    if k in ("aktifmi", "odaTeslimEdildiMi".lower()):
        return True
    if "tarih" in k or "zaman" in k:
        return datetime(2026, 12, 20, 10, 0) if "zaman" in k else date(2026, 12, 1)
    if k in ("donem",):
        return date(2026, 12, 1)
    if any(x in k for x in ("tutar", "kalan", "odenen", "ucret", "yuzde", "borc")):
        return Decimal("100.00")
    if k in ("sinif", "kapasite", "kat", "yatakno", "doluyatak", "boskapasite"):
        return 2
    return f"{kolon}{n}"


class SahteVT:
    cumle = "sahte-baglanti"

    def __init__(self):
        self.kayit = []          # (prosedür, girdi) çağrıları
        self.sql_sayisi = 0

    def _satirlar(self, kolonlar):
        return [tuple(sahte_deger(k, n) for k in kolonlar) for n in (1, 2)]

    def sorgu(self, sql, parametreler=None):
        self.sql_sayisi += 1
        if parametreler:
            db._adlandirilmis(sql, parametreler)     # eksik parametre varsa KeyError
        basit_sutun_kontrolu(sql)
        kolonlar = (list(NESNELER["vw_OgrenciListesi"]) if re.search(r"SELECT\s+\*", sql) else cikti_kolonlari(sql))
        return kolonlar, self._satirlar(kolonlar)

    def skaler(self, sql, parametreler=None):
        return 5

    def calistir(self, sql, parametreler=None):
        self.sql_sayisi += 1
        if parametreler:
            db._adlandirilmis(sql, parametreler)
        return 1

    def prosedur(self, ad, girdi, cikti=None):
        assert ad in PROSEDURLER, f"Bilinmeyen prosedür: {ad}"
        tanim = PROSEDURLER[ad]
        for k in list(girdi) + list(cikti or {}):
            assert k in tanim, f"{ad}: '{k}' adlı parametre yok (var olanlar: {list(tanim)})"
        for k in (cikti or {}):
            assert tanim[k][1], f"{ad}: '{k}' OUTPUT değil"
        for k, (zorunlu, out) in tanim.items():
            if zorunlu and not out:
                assert k in girdi, f"{ad}: zorunlu '{k}' parametresi gönderilmedi"
        self.kayit.append((ad, dict(girdi)))
        return {k: (Decimal("0.00") if "Kalan" in k else (f"MKB-X" if "Makbuz" in k else 1)) for k in (cikti or {})}

    def prosedur_tablo(self, ad, girdi=None):
        assert ad in PROSEDURLER, f"Bilinmeyen prosedür: {ad}"
        for k in (girdi or {}):
            assert k in PROSEDURLER[ad], f"{ad}: '{k}' adlı parametre yok"
        kol = {"usp_BosYataklariListele": ["YatakID", "BinaID", "BinaAdi", "BinaTuru", "OdaNo", "YatakNo", "TarifeAdi", "AylikUcret"]}.get(
            ad, ["OgrenciID", "AdSoyad", "ToplamBorc", "ToplamOdenen", "KalanBorc"])
        return kol, self._satirlar(kol)


# ---------------------------------------------------------------- test akışı
# Pencere ve düğmeler için deneme verisi kullanıyorum. Gerçek iş kuralı testleri 08 dosyasındadır.
def main():
    with tempfile.TemporaryDirectory() as klasor:
        dene(str(Path(klasor) / "rapor.csv"))


def dene(cikti_csv):
    mesajlar = []
    ui.messagebox.showinfo = lambda *a, **k: mesajlar.append(("bilgi", a[1] if len(a) > 1 else ""))
    ui.messagebox.showwarning = lambda *a, **k: mesajlar.append(("UYARI", a[1] if len(a) > 1 else ""))
    ui.messagebox.showerror = lambda *a, **k: mesajlar.append(("HATA", a[1] if len(a) > 1 else ""))
    ui.messagebox.askyesno = lambda *a, **k: True
    ui.simpledialog.askstring = lambda *a, **k: "Test sebebi"
    from tkinter import filedialog
    filedialog.asksaveasfilename = lambda **k: cikti_csv

    sahte = SahteVT()
    db.vt = sahte
    import yurt_app

    app = yurt_app.Uygulama()
    app.update()
    sekmeler = [app.defter.nametowidget(t) for t in app.defter.tabs()]
    assert len(sekmeler) == 10, "10 sekme olmalı"
    assert ui.Oturum.personel_id == 1, "oturum personeli seçilmedi"
    print(f"[ok] pencere açıldı, 10 sekme yenilendi, {sahte.sql_sayisi} SQL çalıştı")

    oz, ogr, oy, yer, ode, izg, per, ayr, rap, den = sekmeler

    def sec(tablo, n=0):
        tablo.agac.selection_set(str(n))
        tablo.agac.focus(str(n))
        app.update()

    # --- Öğrenci
    sec(ogr.tablo)
    assert ogr.secili_id == 1
    ogr.guncelle(); ogr.pasifle(); ogr.aktifle(); ogr.sil_dene(); ogr.temizle()
    ui.yaz(ogr.no, "20269999"); ui.yaz(ogr.tc, "12345678901"); ui.yaz(ogr.ad, "A"); ui.yaz(ogr.soyad, "B")
    ogr.ekle()
    ui.yaz(ogr.ara, "ay"); ogr.yenile()
    # --- Oda-yatak
    sec(oy.yatak); sec(oy.oda); oy.bakim(); oy.yatak_ekle(); oy.kapasite_guncelle()
    # --- Yerleştirme
    yer.yerlestir(); ui.yaz(yer.neden, "Test"); yer.degistir()
    # --- Ödeme
    sec(ode.borc); ode.odeme_al(); sec(ode.odeme); ode.odeme_sil(); ode.aylik_borc()
    # --- İzin / giriş-çıkış
    sec(izg.izinler); izg.izin_olustur(); izg.karar("Onaylandi"); izg.karar("Reddedildi"); izg.hareket()
    # --- Personel
    ui.yaz(per.tc, "11111111110"); ui.yaz(per.ad, "A"); ui.yaz(per.soyad, "B")
    per.ekle(); per.gorev_ata(); per.pasifle()
    # --- Ayrılış
    ayr.ayril()
    # --- Raporlar: 16 raporun hepsini çalıştır, CSV aktar
    for i in range(len(rap.liste_tanim)):
        rap.kutu.selection_clear(0, "end"); rap.kutu.selection_set(i); rap._secildi(); rap.calistir()
        assert rap.tablo.kolonlar, f"rapor {i} boş"
    rap.csv_aktar()
    assert Path(cikti_csv).exists()
    # --- Denetim
    den.listele()
    # --- Hatalı girdi: bozuk tarih anlaşılır mesaj vermeli
    ogr.dogum.delete(0, "end"); ogr.dogum.insert(0, "32.13.2026"); mesajlar.clear(); ogr.ekle()
    assert any("gg.aa.yyyy" in m for _, m in mesajlar), "bozuk tarih için anlaşılır mesaj yok"
    ogr.dogum.yaz(date(2005, 1, 1))
    # --- Veritabanı hatası mesajı kullanıcıya iletilmeli
    def reddet(*a, **k):
        raise db.VeritabaniHatasi("Yatak dolu.", 51014)
    sahte.prosedur = reddet
    mesajlar.clear(); yer.yerlestir()
    assert any("51014" in m and "Yatak dolu" in m for _, m in mesajlar), "SQL hatası kullanıcıya gösterilmedi"

    beklenmeyen = [m for t, m in mesajlar if "Beklenmeyen" in m]
    assert not beklenmeyen, beklenmeyen
    cagrilan = sorted({a for a, _ in sahte.kayit})
    print(f"[ok] {len(sahte.kayit)} prosedür çağrısı parametre adlarıyla doğrulandı: {', '.join(cagrilan)}")
    print("[ok] 16 rapor çalıştı, CSV yazıldı, hata mesajları doğru iletildi")
    app.destroy()


if __name__ == "__main__":
    main()
    print("DUMAN TESTI GECTI")
