"""Raporlar sekmesi: projenin 14 SQL sorgusu + 2 rapor prosedürü; sonuç CSV'ye aktarılabilir.

Seçilen sorgu veya saklı yordamın sonucu ekranda görüntülenir ve CSV olarak kaydedilebilir.
"""
import csv
from tkinter import filedialog, ttk

import db
import raporlar
import ui


class RaporSekmesi(ui.SekmeTaban):
    # 14 sorgu ve 2 rapor prosedürü tek listede. lambda içindeki varsayılan değer her satırın kendi sorgusunu saklar.
    def __init__(self, ana):
        super().__init__(ana)
        # Her rapor: (başlık, açıklama, çalıştıran fonksiyon)
        self.liste_tanim = []
        for r in raporlar.RAPORLAR:
            self.liste_tanim.append((f"Sorgu {r['no']}: {r['baslik']}", r["aciklama"],
                                     lambda sql=r["sql"]: db.vt.sorgu(sql)))
        self.liste_tanim.append(("SP: Boş yatak listesi", "usp_BosYataklariListele (parametresiz çağrı)",
                                 lambda: db.vt.prosedur_tablo("usp_BosYataklariListele")))
        self.liste_tanim.append(("SP: Öğrenci borç özeti", "usp_OgrenciBorcRaporu (borçlu öğrenciler)",
                                 lambda: db.vt.prosedur_tablo("usp_OgrenciBorcRaporu")))

        import tkinter as tk
        sol = ttk.Frame(self)
        sol.pack(side="left", fill="y", padx=(0, 8))
        self.kutu = tk.Listbox(sol, width=52, height=22, exportselection=False)
        self.kutu.pack(side="left", fill="y")
        for baslik, _a, _f in self.liste_tanim:
            self.kutu.insert("end", baslik)
        self.kutu.bind("<<ListboxSelect>>", lambda _e: self._secildi())
        self.kutu.bind("<Double-Button-1>", lambda _e: self.calistir())

        sag = ttk.Frame(self)
        sag.pack(side="left", fill="both", expand=True)
        dugme = ttk.Frame(sag)
        dugme.pack(fill="x")
        ttk.Button(dugme, text="Çalıştır", style="Vurgu.TButton", command=self.calistir).pack(side="left")
        ttk.Button(dugme, text="CSV'ye aktar", command=self.csv_aktar).pack(side="left", padx=6)
        self.aciklama = tk.Text(sag, height=4, wrap="word", state="disabled", background="#F5F8FC")
        self.aciklama.pack(fill="x", pady=6)
        self.tablo = ui.Tablo(sag, yukseklik=18)
        self.tablo.pack(fill="both", expand=True)

    def _secildi(self):
        sec = self.kutu.curselection()
        if not sec:
            return
        # Farklı bir rapor seçildiğinde eski sonucu göstermiyorum.
        # Böylece yeni raporu çalıştırmadan önce yanlış CSV de kaydedilemez.
        self.tablo.doldur([], [])
        self.aciklama.configure(state="normal")
        self.aciklama.delete("1.0", "end")
        self.aciklama.insert("1.0", self.liste_tanim[sec[0]][1])
        self.aciklama.configure(state="disabled")

    # Seçili raporun işlevini çalıştırıp başlık ve satırları tabloya gönderiyorum.
    def calistir(self):
        sec = self.kutu.curselection()
        if not sec:
            return ui.bilgi("Soldan bir rapor seçin.")
        try:
            self.tablo.doldur(*self.liste_tanim[sec[0]][2]())
        except Exception as e:  # noqa: BLE001
            ui.hata(e)

    # Ekrandaki sonuçları CSV olarak kaydediyorum. Bu işlem veritabanına yeni kayıt yazmaz.
    def csv_aktar(self):
        if not self.tablo.kolonlar:
            return ui.bilgi("Önce bir rapor çalıştırın.")
        yol = filedialog.asksaveasfilename(defaultextension=".csv", filetypes=[("CSV", "*.csv")], initialfile="rapor.csv")
        if not yol:
            return
        # utf-8-sig: dosyanın başına işaret (BOM) koyar; Excel Türkçe karakterleri doğru açar.
        with open(yol, "w", newline="", encoding="utf-8-sig") as f:
            w = csv.writer(f, delimiter=";")
            w.writerow(self.tablo.kolonlar)
            for satir in self.tablo.satirlar:
                w.writerow([ui.bicim(v) for v in satir])
        ui.bilgi("Kaydedildi: " + yol)

    def yenile(self):
        pass   # raporlar elle çalıştırılır
