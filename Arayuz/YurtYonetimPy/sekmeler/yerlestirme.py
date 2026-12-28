"""Yerleştirme sekmesi: boş yatağa yerleştirme ve oda değiştirme.

Yerleştirme ve oda değiştirme; boş yatak listesini prosedürden alıyorum. Bina uygunluğunu SQL Server kontrol ediyor.
"""
from tkinter import ttk

import db
import raporlar
import ui


class YerlestirmeSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        ust = ttk.Frame(self)
        ust.pack(fill="x")

        sol = ttk.Frame(ust)
        sol.pack(side="left", anchor="n", padx=(0, 30))
        ui.baslik(sol, "1) Yeni yerleştirme").pack(anchor="w")
        y = ui.Form(sol)
        y.pack()
        self.bekleyen = y.secim("Yerleşmeyi bekleyen öğrenci", 38)
        self.bos_yatak = y.secim("Boş yatak", 38)
        self.giris = y.tarih("Giriş tarihi")
        y.dugmeler(("Yerleştir (usp_OgrenciYerlestir)", self.yerlestir, True))

        sag = ttk.Frame(ust)
        sag.pack(side="left", anchor="n")
        ui.baslik(sag, "2) Oda değiştirme").pack(anchor="w")
        d = ui.Form(sag)
        d.pack()
        self.yurtlu = d.secim("Yurtta kalan öğrenci", 38)
        self.yeni_yatak = d.secim("Yeni (boş) yatak", 38)
        self.neden = d.metin("Değişiklik nedeni", 40)
        d.dugmeler(("Oda değiştir (usp_OdaDegistir)", self.degistir, True))

        ui.baslik(self, "Oda değişikliği geçmişi (Sorgu 10)").pack(anchor="w", pady=(10, 0))
        self.gecmis = ui.Tablo(self, yukseklik=10)
        self.gecmis.pack(fill="both", expand=True)

    # Öğrenci ve yatağın kimliklerini gönderiyorum. Dönen iki numara konaklamaya ve ilk borca aittir.
    def yerlestir(self):
        ogr, yatak = self.bekleyen.deger(), self.bos_yatak.deger()
        if ogr is None or yatak is None:
            return ui.bilgi("Öğrenci ve yatak seçin.")
        try:
            tarih = self.giris.deger()
        except ui.GirdiHatasi as e:
            return ui.hata(e)
        r = ui.calis(lambda: db.vt.prosedur(
            "usp_OgrenciYerlestir", {"OgrenciID": ogr, "YatakID": yatak, "GirisTarihi": tarih},
            {"KonaklamaID": "INT", "BorcID": "INT"}))
        if r is not None:
            ui.bilgi(f"Yerleştirildi. Konaklama no: {r.get('KonaklamaID')}, ilk ay borç no: {r.get('BorcID')}")

    # Eski konaklamayı SQL bulur. Yeni yatak, personel ve değişiklik nedenini ekrandan alıyorum.
    def degistir(self):
        ogr, yatak = self.yurtlu.deger(), self.yeni_yatak.deger()
        if ogr is None or yatak is None:
            return ui.bilgi("Öğrenci ve yeni yatak seçin.")
        sonuc = ui.calis(lambda: db.vt.prosedur(
            "usp_OdaDegistir", {"OgrenciID": ogr, "YeniYatakID": yatak, "Neden": self.neden.get().strip(),
                                "PersonelID": ui.Oturum.personel_id}),
            "Oda değişikliği tamamlandı (3 tablo birlikte güncellendi).")
        if sonuc is not None:
            ui.yaz(self.neden, "")

    # Bekleyenleri NOT EXISTS ile buluyorum. Uygun yataklar için ayrı bir prosedür çağırıyorum.
    def yenile(self):
        self.bekleyen.yukle_sorgu(
            "SELECT o.OgrenciID, CONCAT(o.Ad, N' ', o.Soyad, N' (', o.OgrenciNo, N', ', o.Cinsiyet, N')') "
            "FROM dbo.Ogrenciler AS o WHERE o.AktifMi = 1 AND NOT EXISTS (SELECT 1 FROM dbo.Konaklamalar AS k "
            "WHERE k.OgrenciID = o.OgrenciID AND k.CikisTarihi IS NULL) ORDER BY o.Ad")
        self.yurtlu.yukle_sorgu(
            "SELECT OgrenciID, CONCAT(AdSoyad, N' - ', BinaAdi, N' ', OdaNo, N'/', YatakNo) "
            "FROM dbo.vw_AktifKonaklamalar ORDER BY AdSoyad")
        # Boş yatak listesi stored procedure'den gelir (usp_BosYataklariListele)
        kolonlar, satirlar = db.vt.prosedur_tablo("usp_BosYataklariListele")
        liste = []
        for s in satirlar:
            r = dict(zip(kolonlar, s))
            liste.append((f"{r['BinaAdi']} {r['OdaNo']} / Yatak {r['YatakNo']} ({r['AylikUcret']:.0f} TL)", r["YatakID"]))
        self.bos_yatak.yukle(liste)
        self.yeni_yatak.yukle(liste)
        sorgu10 = next(r for r in raporlar.RAPORLAR if r["no"] == 10)["sql"]
        self.gecmis.doldur(*db.vt.sorgu(sorgu10))
