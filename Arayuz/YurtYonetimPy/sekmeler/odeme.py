"""Borç ve ödeme sekmesi: ödeme alma, ödeme silme, aylık borç oluşturma.

Ödeme alma ve aylık borç çıkarma; makbuz numarasını veritabanı üretiyor, ben göstermekle yetiniyorum.
"""
from datetime import date
from tkinter import ttk

import db
import ui


class OdemeSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        ust = ttk.Frame(self)
        ust.pack(fill="x")
        self.sadece_borclu = ui.Kutu(ust, "Yalnızca ödenmemiş/kısmi", True)
        self.sadece_borclu.pack(side="left", padx=(0, 6))
        ttk.Button(ust, text="Listele", command=self.listele).pack(side="left")
        ttk.Label(ust, text="   Tutar:").pack(side="left")
        self.tutar = ttk.Entry(ust, width=10)
        self.tutar.pack(side="left", padx=4)
        self.yontem = ui.SecimKutusu(ust, 12)
        self.yontem.yukle([("Nakit", "Nakit"), ("Havale", "Havale"), ("Kredi kartı", "KrediKarti")])
        self.yontem.pack(side="left", padx=4)
        ttk.Button(ust, text="Seçili borca ödeme al", style="Vurgu.TButton", command=self.odeme_al).pack(side="left", padx=4)
        ttk.Button(ust, text="Seçili ödemeyi sil", command=self.odeme_sil).pack(side="left", padx=4)
        ttk.Label(ust, text="   Dönem (ay/yıl):").pack(side="left")
        self.ay = ui.SayiGiris(ust, 1, 12, date.today().month, 4)
        self.ay.pack(side="left", padx=2)
        self.yil = ui.SayiGiris(ust, 2020, 2100, date.today().year, 6)
        self.yil.pack(side="left", padx=2)
        ttk.Button(ust, text="Aylık borçları oluştur", command=self.aylik_borc).pack(side="left", padx=4)

        ui.baslik(self, "Borçlar (vw_BorcDurumu)").pack(anchor="w", pady=(8, 0))
        self.borc = ui.Tablo(self, yukseklik=12, secince=self._borc_secildi)
        self.borc.pack(fill="both", expand=True)
        ui.baslik(self, "Seçili borcun ödemeleri").pack(anchor="w", pady=(8, 0))
        self.odeme = ui.Tablo(self, yukseklik=6)
        self.odeme.pack(fill="both", expand=True)

    # Seçilen borcun taksitlerini BorcID üzerinden getirip kalan tutarı forma yazıyorum.
    def _borc_secildi(self):
        """Borç seçilince kalan tutarı kutuya yazar ve o borcun ödemelerini listeler."""
        borc_id = self.borc.secili("BorcID")
        if borc_id is None:
            return
        kalan = self.borc.secili("Kalan")
        if kalan is not None and kalan > 0:
            ui.yaz(self.tutar, f"{kalan:.2f}")
        self.odeme.doldur(*db.vt.sorgu(
            "SELECT OdemeID, OdemeTarihi, Tutar, OdemeYontemi, MakbuzNo FROM dbo.Odemeler "
            "WHERE BorcID = @b ORDER BY OdemeID", {"b": borc_id}), gizli=("OdemeID",))

    # Sıra önce usp_OdemeAl, sonra ödeme tetikleyicisi ve son olarak ekrandaki bakiye şeklindedir.
    def odeme_al(self):
        borc_id = self.borc.secili("BorcID")
        if borc_id is None:
            return ui.bilgi("Önce bir borç seçin.")
        try:
            tutar = ui.ondalik(self.tutar.get())
        except ui.GirdiHatasi as e:
            return ui.hata(e)
        r = ui.calis(lambda: db.vt.prosedur(
            "usp_OdemeAl", {"BorcID": borc_id, "Tutar": tutar, "OdemeYontemi": self.yontem.deger(),
                            "PersonelID": ui.Oturum.personel_id},
            {"OdemeID": "INT", "MakbuzNo": "VARCHAR(20)", "KalanBorc": "DECIMAL(10,2)"}))
        if r is not None:
            ui.bilgi(f"Ödeme alındı. Makbuz: {r.get('MakbuzNo')}\nKalan borç: {r.get('KalanBorc')} TL")

    # Sadece seçilen taksit silinir. Borcun kendisi korunur ve durumu yeniden hesaplanır.
    def odeme_sil(self):
        odeme_id = self.odeme.secili("OdemeID")
        if odeme_id is None:
            return ui.bilgi("Alttaki tablodan silinecek ödemeyi seçin.")
        sebep = ui.sor("Ödeme silme", "Silme sebebini yazın (zorunlu):")
        if sebep is None:
            return
        ui.calis(lambda: db.vt.prosedur("usp_OdemeSil", {"OdemeID": odeme_id, "Sebep": sebep}),
                 "Ödeme silindi, borç durumu yeniden hesaplandı.")

    # Ayın ilk gününü prosedüre veriyorum. EklenenSayi kaç borç açıldığını gösterir.
    def aylik_borc(self):
        try:
            donem = date(self.yil.deger(), self.ay.deger(), 1)
        except (ValueError, ui.GirdiHatasi):
            return ui.bilgi("Geçerli bir ay (1-12) ve yıl girin.")
        r = ui.calis(lambda: db.vt.prosedur("usp_AylikBorcOlustur", {"Donem": donem}, {"EklenenSayi": "INT"}))
        if r is not None:
            ui.bilgi(f"{r.get('EklenenSayi')} yeni borç kaydı oluşturuldu.")

    # Görünüm borç ve ödeme toplamını birleştirir. Onay kutusu ödenmişleri gizleyebilir.
    def listele(self):
        self.borc.doldur(*db.vt.sorgu(
            "SELECT BorcID, AdSoyad, Donem, Tutar, Odenen, Kalan, SonOdemeTarihi, Durum FROM dbo.vw_BorcDurumu "
            "WHERE (@s = 0 OR Durum <> 'Odendi') ORDER BY Donem DESC, AdSoyad",
            {"s": 1 if self.sadece_borclu.deger() else 0}), gizli=("BorcID",))

    def yenile(self):
        self.listele()
