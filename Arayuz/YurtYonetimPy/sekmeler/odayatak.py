"""Oda ve yatak sekmesi: durum görüntüleme, bakıma alma, yatak ekleme, kapasite değiştirme.

Yatak durumlarını görmek ve bakıma almak için; kapasite kuralları trigger'da olduğundan burada kontrol yok.
"""
from tkinter import ttk

import db
import ui


class OdaYatakSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        ust = ttk.Frame(self)
        ust.pack(fill="x")
        ttk.Label(ust, text="Bina:").pack(side="left")
        self.bina = ui.SecimKutusu(ust, 22)
        self.bina.pack(side="left", padx=6)
        self.bina.bind("<<ComboboxSelected>>", lambda _e: self.listele())
        ttk.Button(ust, text="Seçili yatağı bakıma al / bakımdan çıkar", command=self.bakim).pack(side="left", padx=4)
        ttk.Button(ust, text="Seçili odaya yatak ekle", command=self.yatak_ekle).pack(side="left", padx=4)
        ttk.Label(ust, text="Seçili odanın kapasitesi:").pack(side="left", padx=(12, 4))
        self.kapasite = ui.SayiGiris(ust, 1, 6, 2, 5)
        self.kapasite.pack(side="left")
        ttk.Button(ust, text="Kapasiteyi güncelle", command=self.kapasite_guncelle).pack(side="left", padx=6)

        ui.baslik(self, "Yataklar (vw_YatakDurumu)").pack(anchor="w", pady=(8, 0))
        self.yatak = ui.Tablo(self, yukseklik=10)
        self.yatak.pack(fill="both", expand=True)
        ui.baslik(self, "Odalar ve doluluk (vw_OdaDoluluk) - kapasite için bir satır seçin").pack(anchor="w", pady=(8, 0))
        self.oda = ui.Tablo(self, yukseklik=8, secince=self._oda_secildi)
        self.oda.pack(fill="both", expand=True)

    def _oda_secildi(self):
        k = self.oda.secili("Kapasite")
        if k is not None:
            self.kapasite.set(k)

    # Seçili yatak bakımda ise çıkarıyorum. Dolu yatak için son kararı prosedür verir.
    def bakim(self):
        yatak_id = self.yatak.secili("YatakID")
        if yatak_id is None:
            return
        bakima_al = self.yatak.secili("Durum") != "Bakimda"      # bakımda değilse bakıma al, bakımdaysa çıkar
        ui.calis(lambda: db.vt.prosedur("usp_YatakBakimDurumu", {"YatakID": yatak_id, "Bakimda": bakima_al}),
                 "Yatak bakıma alındı." if bakima_al else "Yatak bakımdan çıkarıldı.")

    # Seçilen odanın en büyük yatak numarasına bir ekliyorum. Fazla yatak eklenirse tetikleyici reddeder.
    def yatak_ekle(self):
        oda_id = self.oda.secili("OdaID")
        if oda_id is None:
            return
        # Yeni yatak no = mevcut en büyük + 1. Kapasiteyi aşarsa trigger (52080) reddeder.
        ui.calis(lambda: db.vt.calistir(
            "INSERT INTO dbo.Yataklar (OdaID, YatakNo) "
            "SELECT @oda, ISNULL(MAX(YatakNo), 0) + 1 FROM dbo.Yataklar WHERE OdaID = @oda", {"oda": oda_id}),
            "Yatak eklendi.")

    # Değer 1 ile 6 arasında olmalı. Odadaki yatak sayısının altına düşmeyi SQL ayrıca engeller.
    def kapasite_guncelle(self):
        oda_id = self.oda.secili("OdaID")
        if oda_id is None:
            return
        try:
            k = self.kapasite.deger()
            if not 1 <= k <= 6:
                raise ui.GirdiHatasi("Oda kapasitesi 1 ile 6 arasında olmalı.")
        except ui.GirdiHatasi as e:
            return ui.hata(e)
        ui.calis(lambda: db.vt.calistir("UPDATE dbo.Odalar SET Kapasite = @k WHERE OdaID = @oda",
                                        {"k": k, "oda": oda_id}), "Kapasite güncellendi.")

    # İki ayrı görünüm kullanıyorum. Birinde her yatak, diğerinde her oda tek satırdır.
    def listele(self):
        p = {"bina": self.bina.deger()}
        self.yatak.doldur(*db.vt.sorgu(
            "SELECT YatakID, BinaAdi, OdaNo, YatakNo, Durum, TarifeAdi, AylikUcret, Ogrenci FROM dbo.vw_YatakDurumu "
            "WHERE (@bina IS NULL OR BinaID = @bina) ORDER BY BinaAdi, OdaNo, YatakNo", p), gizli=("YatakID",))
        self.oda.doldur(*db.vt.sorgu(
            "SELECT OdaID, BinaAdi, OdaNo, Kat, Kapasite, DoluYatak, BosKapasite, DolulukYuzde FROM dbo.vw_OdaDoluluk "
            "WHERE (@bina IS NULL OR BinaID = @bina) ORDER BY BinaAdi, OdaNo", p), gizli=("OdaID",))

    def yenile(self):
        self.bina.yukle_sorgu("SELECT BinaID, BinaAdi FROM dbo.Binalar ORDER BY BinaAdi", bos_satir=True)
        self.listele()
