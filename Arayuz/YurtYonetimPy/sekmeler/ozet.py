"""Özet sekmesi: yurdun anlık durumunu gösteren kartlar, oda doluluğu ve son işlemler.

Yurdun anlık fotoğrafı: ilk açılışta durumu hızlıca görebilmek için kartlar ve doluluk tablosu koydum.
"""
from tkinter import ttk

import db
import ui


class OzetSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        self.kartlar = ttk.Frame(self)
        self.kartlar.pack(fill="x", pady=(0, 6))
        ui.baslik(self, "Oda doluluk durumu (vw_OdaDoluluk)").pack(anchor="w")
        self.doluluk = ui.Tablo(self, yukseklik=9)
        self.doluluk.pack(fill="both", expand=True)
        ui.baslik(self, "Son 15 işlem kaydı (IslemGecmisi - trigger'lar yazar)").pack(anchor="w", pady=(8, 0))
        self.son = ui.Tablo(self, yukseklik=8)
        self.son.pack(fill="both", expand=True)

    def _kart(self, baslik, deger):
        k = ttk.Frame(self.kartlar, style="Kart.TFrame", padding=10)
        ttk.Label(k, text=str(deger), style="KartDeger.TLabel").pack(anchor="w")
        ttk.Label(k, text=baslik, style="KartYazi.TLabel").pack(anchor="w")
        k.pack(side="left", padx=(0, 8))

    # Aktif öğrenci ile yurtta kalan öğrenci farklıdır. Birincisi kayıt durumunu, ikincisi açık konaklamayı sayar.
    def yenile(self):
        for c in self.kartlar.winfo_children():
            c.destroy()
        s = db.vt.skaler
        self._kart("Aktif öğrenci", s("SELECT COUNT(*) FROM dbo.Ogrenciler WHERE AktifMi = 1"))
        self._kart("Yurtta kalan", s("SELECT COUNT(*) FROM dbo.Konaklamalar WHERE CikisTarihi IS NULL"))
        self._kart("Boş yatak", s("SELECT COUNT(*) FROM dbo.Yataklar WHERE Durum = 'Bos'"))
        kalan = s("SELECT ISNULL(SUM(Kalan), 0) FROM dbo.vw_BorcDurumu") or 0
        self._kart("Toplam kalan borç (TL)", f"{kalan:,.0f}".replace(",", "."))
        self._kart("Bekleyen izin", s("SELECT COUNT(*) FROM dbo.Izinler WHERE Durum = 'Beklemede'"))
        self.doluluk.doldur(*db.vt.sorgu(
            "SELECT BinaAdi, OdaNo, Kat, Kapasite, DoluYatak, BosKapasite, DolulukYuzde "
            "FROM dbo.vw_OdaDoluluk WHERE AktifMi = 1 ORDER BY BinaAdi, OdaNo"))
        self.son.doldur(*db.vt.sorgu(
            "SELECT TOP 15 IslemZamani, TabloAdi, KayitID, IslemTuru, Aciklama, KullaniciAdi "
            "FROM dbo.IslemGecmisi ORDER BY LogID DESC"))
