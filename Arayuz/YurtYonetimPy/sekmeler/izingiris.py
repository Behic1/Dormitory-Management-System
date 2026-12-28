"""İzin ve giriş-çıkış sekmesi.

İzin talebi ve kapı giriş-çıkış kaydı; gece çıkış kuralını trigger denetliyor.
"""
from tkinter import ttk

import db
import ui


class IzinGirisSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        ust = ttk.Frame(self)
        ust.pack(fill="x")

        sol = ttk.Frame(ust)
        sol.pack(side="left", anchor="n", padx=(0, 30))
        ui.baslik(sol, "İzin").pack(anchor="w")
        i = ui.Form(sol)
        i.pack()
        self.iz_ogr = i.secim("Öğrenci", 34)
        self.iz_tur = i.secim("İzin türü", 34)
        self.iz_tur.yukle([("Günlük", "Gunluk"), ("Hafta sonu", "HaftaSonu"), ("Mazeret", "Mazeret"), ("Sağlık", "Saglik")])
        self.bas = i.tarih_saat("Başlangıç")
        self.bit = i.tarih_saat("Bitiş")
        self.iz_neden = i.metin("Neden", 36)
        i.dugmeler(("İzin talep et", self.izin_olustur, True), ("Seçili izni onayla", lambda: self.karar("Onaylandi")),
                   ("Reddet", lambda: self.karar("Reddedildi")))

        sag = ttk.Frame(ust)
        sag.pack(side="left", anchor="n")
        ui.baslik(sag, "Giriş - çıkış").pack(anchor="w")
        g = ui.Form(sag)
        g.pack()
        self.g_ogr = g.secim("Öğrenci", 34)
        self.g_ogr.bind("<<ComboboxSelected>>", lambda _e: self._izinleri_doldur())
        self.g_tur = g.secim("Hareket", 34)
        self.g_tur.yukle([("Çıkış", "Cikis"), ("Giriş", "Giris")])
        self.g_izin = g.secim("Bağlı izin (gece çıkışı için)", 34)
        self.zaman = g.tarih_saat("Zaman")
        self.acik = g.metin("Açıklama", 36)
        g.dugmeler(("Hareketi kaydet (usp_GirisCikisKaydet)", self.hareket, True))

        alt = ttk.PanedWindow(self, orient="horizontal")
        alt.pack(fill="both", expand=True, pady=(8, 0))
        sol_k = ttk.Frame(alt)
        ui.baslik(sol_k, "İzinler").pack(anchor="w")
        self.izinler = ui.Tablo(sol_k, yukseklik=12)
        self.izinler.pack(fill="both", expand=True)
        sag_k = ttk.Frame(alt)
        ui.baslik(sag_k, "Son 60 giriş-çıkış hareketi").pack(anchor="w")
        self.hareketler = ui.Tablo(sag_k, yukseklik=12)
        self.hareketler.pack(fill="both", expand=True)
        alt.add(sol_k, weight=1)
        alt.add(sag_k, weight=1)

    # Yeni talep beklemede başlar. Aynı zamana gelen izinleri veritabanı denetler.
    def izin_olustur(self):
        ogr = self.iz_ogr.deger()
        if ogr is None:
            return
        try:
            p = {"OgrenciID": ogr, "IzinTuru": self.iz_tur.deger(), "BaslangicTarihi": self.bas.deger(),
                 "BitisTarihi": self.bit.deger(), "Neden": self.iz_neden.get().strip()}
        except ui.GirdiHatasi as e:
            return ui.hata(e)
        ui.calis(lambda: db.vt.prosedur("usp_IzinOlustur", p, {"IzinID": "INT"}), "İzin talebi oluşturuldu (Beklemede).")

    # Talep numarası, karar ve kararı veren personel birlikte gönderilir.
    def karar(self, karar):
        izin_id = self.izinler.secili("IzinID")
        if izin_id is None:
            return ui.bilgi("Önce tablodan bir izin seçin.")
        ui.calis(lambda: db.vt.prosedur("usp_IzinKararVer", {"IzinID": izin_id, "Karar": karar,
                                                            "PersonelID": ui.Oturum.personel_id}),
                 "Karar kaydedildi: " + karar)

    # Gece çıkışında seçilen izin numarası, öğrenci ve saat tetikleyicide eşleştirilir.
    def hareket(self):
        ogr = self.g_ogr.deger()
        if ogr is None:
            return
        try:
            p = {"OgrenciID": ogr, "HareketTuru": self.g_tur.deger(), "PersonelID": ui.Oturum.personel_id,
                 "IzinID": self.g_izin.deger(), "HareketZamani": self.zaman.deger(),
                 "Aciklama": ui.bos_ise_none(self.acik.get())}
        except ui.GirdiHatasi as e:
            return ui.hata(e)
        ui.calis(lambda: db.vt.prosedur("usp_GirisCikisKaydet", p, {"HareketID": "INT"}), "Hareket kaydedildi.")

    # Başka bir öğrencinin izni seçilmesin diye listeyi öğrenciye göre süzüyorum.
    def _izinleri_doldur(self):
        """Seçili öğrencinin ONAYLI izinlerini 'bağlı izin' listesine yükler."""
        self.g_izin.yukle_sorgu(
            "SELECT IzinID, CONCAT(FORMAT(BaslangicTarihi, 'dd.MM HH:mm'), N' - ', FORMAT(BitisTarihi, 'dd.MM HH:mm'), "
            "N' (', IzinTuru, N')') FROM dbo.Izinler WHERE OgrenciID = @o AND Durum = 'Onaylandi' ORDER BY BaslangicTarihi",
            bos_satir=True, parametreler={"o": self.g_ogr.deger()})

    def yenile(self):
        yurtlu = ("SELECT OgrenciID, CONCAT(AdSoyad, N' - ', BinaAdi, N' ', OdaNo) "
                  "FROM dbo.vw_AktifKonaklamalar ORDER BY AdSoyad")
        self.iz_ogr.yukle_sorgu(yurtlu)
        self.g_ogr.yukle_sorgu(yurtlu)
        self._izinleri_doldur()
        self.izinler.doldur(*db.vt.sorgu(
            "SELECT IzinID, AdSoyad, IzinTuru, BaslangicTarihi, BitisTarihi, Durum, Neden, Onaylayan "
            "FROM dbo.vw_IzinListesi ORDER BY IzinID DESC"), gizli=("IzinID",))
        self.hareketler.doldur(*db.vt.sorgu(
            "SELECT TOP 60 g.HareketZamani, CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad, g.HareketTuru, g.IzinID, g.Aciklama "
            "FROM dbo.GirisCikis AS g INNER JOIN dbo.Ogrenciler AS o ON o.OgrenciID = g.OgrenciID "
            "ORDER BY g.HareketZamani DESC, g.HareketID DESC"))
