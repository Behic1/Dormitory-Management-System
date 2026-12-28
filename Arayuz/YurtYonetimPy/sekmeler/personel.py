"""Personel sekmesi: personel kaydı, görev atama, pasifleştirme.

Personel ve görev atama ekranı (çoktan çoğa ilişkiyi test etmek için).
"""
from tkinter import ttk

import db
import ui


class PersonelSekmesi(ui.SekmeTaban):
    def __init__(self, ana):
        super().__init__(ana)
        ust = ttk.Frame(self)
        ust.pack(fill="x")

        sol = ttk.Frame(ust)
        sol.pack(side="left", anchor="n", padx=(0, 30))
        ui.baslik(sol, "Yeni personel").pack(anchor="w")
        e = ui.Form(sol)
        e.pack()
        self.tc = e.metin("T.C. kimlik no")
        self.ad = e.metin("Ad")
        self.soyad = e.metin("Soyad")
        self.tel = e.metin("Telefon")
        self.eposta = e.metin("E-posta")
        e.dugmeler(("Personel ekle (usp_PersonelEkle)", self.ekle, True))

        sag = ttk.Frame(ust)
        sag.pack(side="left", anchor="n")
        ui.baslik(sag, "Görev atama").pack(anchor="w")
        g = ui.Form(sag)
        g.pack()
        self.personel = g.secim("Personel", 30)
        self.gorev = g.secim("Görev", 30)
        self.bina = g.secim("Bina", 30)
        self.vardiya = g.secim("Vardiya", 30)
        self.vardiya.yukle([("Gündüz", "Gunduz"), ("Akşam", "Aksam"), ("Gece", "Gece")])
        g.dugmeler(("Görev ata (usp_PersonelGorevAta)", self.gorev_ata, True), ("Personeli pasifleştir", self.pasifle))

        ui.baslik(self, "Personel ve görevleri (vw_PersonelGorevleri)").pack(anchor="w", pady=(10, 0))
        self.tablo = ui.Tablo(self, yukseklik=14)
        self.tablo.pack(fill="both", expand=True)

    # Personeli tanımladıktan sonra aynı kişiye birden fazla görev atayabilirim.
    def ekle(self):
        p = {"TCKimlikNo": self.tc.get().strip(), "Ad": self.ad.get().strip(), "Soyad": self.soyad.get().strip(),
             "Telefon": ui.bos_ise_none(self.tel.get()), "Eposta": ui.bos_ise_none(self.eposta.get())}
        r = ui.calis(lambda: db.vt.prosedur("usp_PersonelEkle", p, {"PersonelID": "INT"}))
        if r is not None:
            ui.bilgi(f"Personel eklendi. ID: {r.get('PersonelID')}")

    # Personel, görev, bina ve vardiya kimliklerini tek atamada birleştiriyorum.
    def gorev_ata(self):
        p = {"PersonelID": self.personel.deger(), "GorevID": self.gorev.deger(),
             "BinaID": self.bina.deger(), "Vardiya": self.vardiya.deger()}
        ui.calis(lambda: db.vt.prosedur("usp_PersonelGorevAta", p), "Görev atandı.")

    # Personel pasifleşirken açık görevlerin de kapanması gerekiyor.
    def pasifle(self):
        pid = self.personel.deger()
        if pid is not None and ui.onay("Personel pasifleştirilsin ve açık görevleri bitirilsin mi?"):
            ui.calis(lambda: db.vt.prosedur("usp_PersonelPasifle", {"PersonelID": pid}), "Personel pasifleştirildi.")

    def yenile(self):
        self.personel.yukle_sorgu("SELECT PersonelID, CONCAT(Ad, N' ', Soyad) FROM dbo.Personeller WHERE AktifMi = 1 ORDER BY Ad")
        self.gorev.yukle_sorgu("SELECT GorevID, GorevAdi FROM dbo.Gorevler ORDER BY GorevAdi")
        self.bina.yukle_sorgu("SELECT BinaID, BinaAdi FROM dbo.Binalar WHERE AktifMi = 1 ORDER BY BinaAdi")
        self.tablo.doldur(*db.vt.sorgu(
            "SELECT PersonelID, Personel, AktifMi, GorevAdi, BinaAdi, Vardiya, BaslangicTarihi, BitisTarihi, Telefon "
            "FROM dbo.vw_PersonelGorevleri ORDER BY PersonelID, BaslangicTarihi"))
