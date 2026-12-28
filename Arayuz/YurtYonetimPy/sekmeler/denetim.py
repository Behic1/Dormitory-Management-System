"""İşlem geçmişi sekmesi: trigger'ların IslemGecmisi tablosuna yazdığı denetim kayıtları.

Trigger'ların yazdığı işlem geçmişini listeliyorum; kimin neyi ne zaman değiştirdiğini kanıtlamak için.
"""
from tkinter import ttk

import db
import ui


class DenetimSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        ust = ttk.Frame(self)
        ust.pack(fill="x")
        ttk.Label(ust, text="Tablo:").pack(side="left")
        self.tablo_adi = ui.SecimKutusu(ust, 24)
        self.tablo_adi.pack(side="left", padx=6)
        ttk.Button(ust, text="Listele", command=self.listele).pack(side="left")
        self.tablo = ui.Tablo(self, yukseklik=25)
        self.tablo.pack(fill="both", expand=True, pady=(6, 0))

    # Son 300 işlem en yeniden eskiye sıralanır. Kullanıcı adı SQL oturumundan gelir.
    def listele(self):
        self.tablo.doldur(*db.vt.sorgu(
            "SELECT TOP 300 LogID, IslemZamani, TabloAdi, KayitID, IslemTuru, Aciklama, EskiDeger, YeniDeger, KullaniciAdi "
            "FROM dbo.IslemGecmisi WHERE (@t IS NULL OR TabloAdi = @t) ORDER BY LogID DESC",
            {"t": self.tablo_adi.deger()}))

    # DISTINCT aynı tablo adını açılır listede bir kez gösterir.
    def yenile(self):
        self.tablo_adi.yukle_sorgu("SELECT DISTINCT TabloAdi AS Deger, TabloAdi AS Metin FROM dbo.IslemGecmisi ORDER BY Deger", bos_satir=True)
        self.listele()
