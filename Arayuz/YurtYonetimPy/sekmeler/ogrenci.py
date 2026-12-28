"""Öğrenci sekmesi: kayıt, güncelleme, pasifleştirme. Silme denemesi doğrudan DELETE ile tetikleyiciyi sınar.

Öğrenci kaydı sekmesi; ekleme, güncelleme ve pasifleştirme prosedürlerini çağırıyor.
"""
from tkinter import ttk

import db
import ui


class OgrenciSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        self.secili_id = None

        # ---- üst çubuk: arama ----
        ust = ttk.Frame(self)
        ust.pack(fill="x")
        ttk.Label(ust, text="Ara (ad, soyad, no):").pack(side="left")
        self.ara = ttk.Entry(ust, width=24)
        self.ara.pack(side="left", padx=6)
        self.ara.bind("<Return>", lambda _e: self.yenile())
        self.sadece_aktif = ui.Kutu(ust, "Yalnızca aktifler", True)
        self.sadece_aktif.pack(side="left", padx=6)
        ttk.Button(ust, text="Listele", command=self.yenile).pack(side="left")

        # ---- sağ: form ----
        sag = ttk.Frame(self)
        sag.pack(side="right", fill="y", padx=(8, 0))
        ui.baslik(sag, "Öğrenci formu").pack(anchor="w")
        f = ui.Form(sag)
        f.pack(fill="x")
        self.no = f.metin("Öğrenci no")
        self.tc = f.metin("T.C. kimlik no (11 hane)")
        self.ad = f.metin("Ad")
        self.soyad = f.metin("Soyad")
        self.cins = f.secim("Cinsiyet")
        self.cins.yukle([("Kadın", "K"), ("Erkek", "E")])
        self.dogum = f.tarih("Doğum tarihi")
        self.tel = f.metin("Telefon")
        self.eposta = f.metin("E-posta")
        self.bolum = f.secim("Bölüm")
        self.sinif = f.sayi("Sınıf (0-6)", 0, 6, 1)
        self.veli = f.metin("Veli ad soyad")
        self.veli_tel = f.metin("Veli telefon")
        f.dugmeler(("Yeni kaydet", self.ekle, True), ("Güncelle", self.guncelle), ("Pasifleştir", self.pasifle))
        f.dugmeler(("Aktifleştir", self.aktifle), ("DELETE dene", self.sil_dene), ("Temizle", self.temizle))

        # ---- sol: liste ----
        self.tablo = ui.Tablo(self, yukseklik=18, secince=self.forma_yukle)
        self.tablo.pack(side="left", fill="both", expand=True, pady=(6, 0))

    # ---- formdan değer okuma ----
    # Ekleme ve güncelleme ortak alanları aynı yerden okur. Sınıf sınırı SQL'deki aralıkla aynıdır.
    def _ortak(self):
        """Ekle ve Güncelle için ortak parametreler."""
        sinif = self.sinif.deger()
        if not 0 <= sinif <= 6:
            raise ui.GirdiHatasi("Sınıf 0 ile 6 arasında olmalı.")
        return {
            "Ad": self.ad.get().strip(), "Soyad": self.soyad.get().strip(),
            "Telefon": ui.bos_ise_none(self.tel.get()), "Eposta": ui.bos_ise_none(self.eposta.get()),
            "BolumID": self.bolum.deger(), "Sinif": sinif,
            "VeliAdSoyad": ui.bos_ise_none(self.veli.get()), "VeliTelefon": ui.bos_ise_none(self.veli_tel.get()),
        }

    # Kimlik ve öğrenci numarası yeni kayıtla gönderilir. OUTPUT oluşan öğrenci kimliğini geri verir.
    def ekle(self):
        try:
            p = self._ortak()
            p.update({"OgrenciNo": self.no.get().strip(), "TCKimlikNo": self.tc.get().strip(),
                      "Cinsiyet": self.cins.deger(), "DogumTarihi": self.dogum.deger()})
        except ui.GirdiHatasi as e:
            return ui.hata(e)
        r = ui.calis(lambda: db.vt.prosedur("usp_OgrenciEkle", p, {"YeniOgrenciID": "INT"}))
        if r is not None:
            ui.bilgi(f"Öğrenci eklendi. ID: {r.get('YeniOgrenciID')}")

    # Adı değişse bile seçtiğim kayda OgrenciID üzerinden ulaşırım.
    def guncelle(self):
        if self.secili_id is None:
            return ui.bilgi("Önce listeden bir öğrenci seçin.")
        try:
            p = self._ortak()
        except ui.GirdiHatasi as e:
            return ui.hata(e)
        p = {"OgrenciID": self.secili_id, **p}
        ui.calis(lambda: db.vt.prosedur("usp_OgrenciGuncelle", p), "Öğrenci güncellendi.")

    # Pasifleştirme geçmiş konaklama ve ödeme kayıtlarını korur.
    def pasifle(self):
        if self.secili_id is not None and ui.onay("Seçili öğrenci pasifleştirilsin mi?"):
            ui.calis(lambda: db.vt.prosedur("usp_OgrenciPasifle", {"OgrenciID": self.secili_id}), "Öğrenci pasifleştirildi.")

    def aktifle(self):
        if self.secili_id is not None:
            ui.calis(lambda: db.vt.prosedur("usp_OgrenciAktifle", {"OgrenciID": self.secili_id}), "Öğrenci aktifleştirildi.")

    # Bu düğme prosedürü atlar. Silmeyi INSTEAD OF DELETE tetikleyicisi karşılar.
    def sil_dene(self):
        """Doğrudan DELETE gönderir: INSTEAD OF DELETE trigger'ının fiziksel silmeyi nasıl engellediğini gösterir."""
        if self.secili_id is None:
            return
        if ui.onay("DELETE komutu gönderilecek. Trigger kaydı silmek yerine pasifleştirir "
                   "(yurtta kalıyorsa reddeder). Devam?"):
            ui.calis(lambda: db.vt.calistir("DELETE FROM dbo.Ogrenciler WHERE OgrenciID = @id", {"id": self.secili_id}),
                     "DELETE işlendi (kayıt pasifleştirildi).")

    def temizle(self):
        self.secili_id = None
        for e in (self.no, self.tc, self.ad, self.soyad, self.tel, self.eposta, self.veli, self.veli_tel):
            ui.yaz(e, "")

    # Seçili satırdaki bilgileri düzenleme formuna aktarıyorum. Sıfır sınıf değeri de geçerlidir.
    def forma_yukle(self):
        r = self.tablo.secili_satir()
        if r is None:
            return
        self.secili_id = r["OgrenciID"]
        for kutu, kolon in ((self.no, "OgrenciNo"), (self.tc, "TCKimlikNo"), (self.ad, "Ad"), (self.soyad, "Soyad"),
                            (self.tel, "Telefon"), (self.eposta, "Eposta"), (self.veli, "VeliAdSoyad"),
                            (self.veli_tel, "VeliTelefon")):
            ui.yaz(kutu, r.get(kolon))
        self.cins.sec(r.get("Cinsiyet"))
        self.bolum.sec(r.get("BolumID"))
        if r.get("DogumTarihi"):
            self.dogum.yaz(r["DogumTarihi"])
        if r.get("Sinif") is not None:
            self.sinif.set(r["Sinif"])

    # Arama metnini parametreyle iletiyorum. Yüzde işaretleri metnin bir bölümünü aramamı sağlar.
    def yenile(self):
        self.bolum.yukle_sorgu(
            "SELECT b.BolumID, CONCAT(u.UniversiteAdi, N' - ', b.BolumAdi) FROM dbo.Bolumler AS b "
            "INNER JOIN dbo.Universiteler AS u ON u.UniversiteID = b.UniversiteID ORDER BY 2")
        kolonlar, satirlar = db.vt.sorgu(
            "SELECT * FROM dbo.vw_OgrenciListesi WHERE (@aktif = 0 OR AktifMi = 1) "
            "AND (CONCAT(Ad, N' ', Soyad) LIKE @ara OR OgrenciNo LIKE @ara) ORDER BY OgrenciID",
            {"aktif": 1 if self.sadece_aktif.deger() else 0, "ara": "%" + self.ara.get().strip() + "%"})
        self.tablo.doldur(kolonlar, satirlar, gizli=("BolumID", "AktifMi"))
