"""Yurttan ayrılma sekmesi: konaklama kapanır, yatak boşalır, ayrılma kaydı açılır.

Yurttan ayrılma işlemi; borç ve oda teslimi kontrolleri prosedürde.
"""
import db
import ui


class AyrilisSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        ui.baslik(self, "Yurttan ayrılma işlemi").pack(anchor="w")
        f = ui.Form(self)
        f.pack(anchor="w")
        self.ogr = f.secim("Öğrenci", 40)
        self.neden = f.secim("Ayrılma nedeni", 40)
        self.neden.yukle([("Mezuniyet", "Mezuniyet"), ("Kendi isteği", "KendiIstegi"), ("Disiplin", "Disiplin"),
                          ("Dönem sonu", "DonemSonu"), ("Diğer", "Diger")])
        self.tarih = f.tarih("Ayrılma tarihi")
        self.teslim = f.kutu("Oda teslim edildi")
        self.borclu = f.kutu("Borcu olsa da ayrılmasına izin ver")
        self.acik = f.metin("Açıklama", 42)
        f.dugmeler(("Yurttan ayır (usp_YurttanAyril)", self.ayril, True))

        ui.baslik(self, "Ayrılma kayıtları").pack(anchor="w", pady=(10, 0))
        self.tablo = ui.Tablo(self, yukseklik=12)
        self.tablo.pack(fill="both", expand=True)

    # Oda teslimi ve borç istisnası iki farklı seçimdir. Borç istisnası mevcut borcu silmez.
    def ayril(self):
        ogr = self.ogr.deger()
        if ogr is None:
            return
        try:
            tarih = self.tarih.deger()
        except ui.GirdiHatasi as e:
            return ui.hata(e)
        if not ui.onay("Öğrenci yurttan ayrılsın mı? Konaklama kapanacak ve yatak boşalacak."):
            return
        p = {"OgrenciID": ogr, "AyrilmaNedeni": self.neden.deger(), "PersonelID": ui.Oturum.personel_id,
             "OdaTeslimEdildiMi": self.teslim.deger(), "AyrilmaTarihi": tarih,
             "Aciklama": ui.bos_ise_none(self.acik.get()), "BorcluAyrilabilir": self.borclu.deger()}
        ui.calis(lambda: db.vt.prosedur("usp_YurttanAyril", p, {"AyrilmaID": "INT"}), "Ayrılma işlemi tamamlandı.")

    # Ayrılış formu sadece aktif konaklamaları, alt tablo ise geçmiş ayrılıkları gösterir.
    def yenile(self):
        self.ogr.yukle_sorgu("SELECT OgrenciID, CONCAT(AdSoyad, N' - ', BinaAdi, N' ', OdaNo, N'/', YatakNo) "
                             "FROM dbo.vw_AktifKonaklamalar ORDER BY AdSoyad")
        self.tablo.doldur(*db.vt.sorgu(
            "SELECT a.AyrilmaID, CONCAT(o.Ad, N' ', o.Soyad) AS AdSoyad, a.AyrilmaTarihi, a.AyrilmaNedeni, "
            "a.OdaTeslimEdildiMi, a.Aciklama FROM dbo.AyrilmaKayitlari AS a "
            "INNER JOIN dbo.Konaklamalar AS k ON k.KonaklamaID = a.KonaklamaID "
            "INNER JOIN dbo.Ogrenciler AS o ON o.OgrenciID = k.OgrenciID ORDER BY a.AyrilmaID DESC"))
