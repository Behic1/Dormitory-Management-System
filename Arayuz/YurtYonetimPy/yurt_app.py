"""
yurt_app.py - Yurt Yönetim Sistemi masaüstü arayüzü (Python + Tkinter).

ÇALIŞTIRMA:   python yurt_app.py
GEREKEN:      pip install pyodbc   (+ "ODBC Driver 18 for SQL Server" sürücüsü)

Kayıt işlemlerinin çoğunda prosedür, bazı işlemlerde parametreli SQL kullanıyorum. Hata olursa
veritabanının Türkçe hata mesajı kullanıcıya gösterilir (bkz. ui.hata).
"""
import tkinter as tk
from tkinter import messagebox, ttk

import db
import ui
from sekmeler.ayrilis import AyrilisSekmesi
from sekmeler.denetim import DenetimSekmesi
from sekmeler.izingiris import IzinGirisSekmesi
from sekmeler.odayatak import OdaYatakSekmesi
from sekmeler.odeme import OdemeSekmesi
from sekmeler.ogrenci import OgrenciSekmesi
from sekmeler.ozet import OzetSekmesi
from sekmeler.personel import PersonelSekmesi
from sekmeler.rapor import RaporSekmesi
from sekmeler.yerlestirme import YerlestirmeSekmesi


class Uygulama(tk.Tk):
    # Ana pencere burada oluşturulur. Her sekme aynı veritabanı bağlantısını kullanır.
    def __init__(self):
        super().__init__()
        self.title("Yurt Yönetim Sistemi")
        self.geometry("1280x800")
        ui.stilleri_kur(self)

        # ---- üst çubuk: başlık + "işlemi yapan personel" ----
        ust = tk.Frame(self, bg=ui.ANA, height=44)
        ust.pack(fill="x")
        tk.Label(ust, text="YURT YÖNETİM SİSTEMİ", bg=ui.ANA, fg="white", font=("Segoe UI", 13, "bold")).pack(side="left", padx=12, pady=8)
        self.personel = ui.SecimKutusu(ust, 28)
        self.personel.pack(side="right", padx=12)
        self.personel.bind("<<ComboboxSelected>>", lambda _e: self._personel_secildi())
        tk.Label(ust, text="İşlemi yapan personel:", bg=ui.ANA, fg="white").pack(side="right")

        # ---- sekmeler ----
        self.defter = ttk.Notebook(self)
        self.defter.pack(fill="both", expand=True, padx=6, pady=6)
        for baslik, sinif in (("Özet", OzetSekmesi), ("Öğrenciler", OgrenciSekmesi), ("Oda ve yatak", OdaYatakSekmesi),
                              ("Yerleştirme / oda değiştirme", YerlestirmeSekmesi), ("Borç ve ödeme", OdemeSekmesi),
                              ("İzin / giriş-çıkış", IzinGirisSekmesi), ("Personel", PersonelSekmesi),
                              ("Yurttan ayrılma", AyrilisSekmesi), ("Raporlar", RaporSekmesi),
                              ("İşlem geçmişi", DenetimSekmesi)):
            self.defter.add(sinif(self.defter), text=baslik)

        self.tumunu_yenile()

    # Seçilen personel işlem kaydına gider. Bu seçim kullanıcı doğrulaması yapmaz.
    def _personel_secildi(self):
        ui.Oturum.personel_id = self.personel.deger()
        ui.Oturum.personel_adi = self.personel.get()

    def tumunu_yenile(self):
        try:
            self.personel.yukle_sorgu("SELECT PersonelID, CONCAT(Ad, N' ', Soyad) FROM dbo.Personeller "
                                      "WHERE AktifMi = 1 ORDER BY PersonelID")
            self._personel_secildi()
        except Exception as e:  # noqa: BLE001
            ui.hata(e)
        ui.degisti()


# SELECT 1 sunucuya erişimi sınar. Bütün tabloların kurulduğunu tek başına göstermez.
def baglanti_dene():
    """Pencereyi açmadan önce veritabanına bağlanılabildiğini denetler; değilse ne yapılacağını söyler."""
    try:
        db.vt.skaler("SELECT 1")
        return True
    except Exception as e:  # noqa: BLE001
        mesaj = e.mesaj if isinstance(e, db.VeritabaniHatasi) else str(e)
        messagebox.showerror(
            "Yurt Yönetim Sistemi - Bağlantı hatası",
            "Veritabanına bağlanılamadı.\n\n" + mesaj +
            "\n\nKontrol edin:\n"
            " 1) SQL Server çalışıyor mu? (Hizmetler > SQL Server (SQLEXPRESS))\n"
            " 2) 01, 02, 03, 05, 06 ve 09 çalıştırıldı mı? (YurtYonetimDB var mı?)\n"
            " 3) ayarlar.json içindeki sunucu adı doğru mu?\n"
            " 4) ODBC Driver 18 for SQL Server kurulu mu?\n\n"
            "Bağlantı ayarları için ayarlar.json dosyasını kontrol edin.")
        return False


if __name__ == "__main__":
    kok = tk.Tk()
    kok.withdraw()                 # bağlantı denemesi sırasında boş pencere görünmesin
    tamam = baglanti_dene()
    kok.destroy()
    if tamam:
        Uygulama().mainloop()
