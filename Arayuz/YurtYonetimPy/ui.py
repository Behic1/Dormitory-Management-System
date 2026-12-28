"""Tablo, seçim kutusu, tarih girişi ve hata mesajlarını burada tanımladım.
Böylece her sekmede aynı kodu tekrar yazmam gerekmiyor.
"""
import tkinter as tk
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from tkinter import messagebox, simpledialog, ttk

import db

ANA = "#1F4E79"       # koyu mavi (başlıklar)
ACIK = "#DEEAF6"      # açık mavi (seçili satır, kartlar)
RENKLER = {            # "Durum" sütunundaki değere göre satır rengi
    "Odenmedi": "#FBE4E4", "Kismi": "#FFF2CC", "Odendi": "#E2F0D9",
    "Dolu": "#FFF2CC", "Bos": "#E2F0D9", "Bakimda": "#FBE4E4",
    "Beklemede": "#FFF2CC", "Onaylandi": "#E2F0D9", "Reddedildi": "#FBE4E4", "Iptal": "#EDEDED",
}


class Oturum:
    """İşlemi yapan personel (üst çubuktaki kutudan seçilir). Ödeme, izin onayı vb. bu kişi adına kaydedilir."""
    personel_id = None
    personel_adi = ""


class GirdiHatasi(Exception):
    """Kullanıcının forma yanlış biçimde girdiği bir değer (ör. bozuk tarih)."""


# ---- mesaj kutuları -------------------------------------------------------------------
def bilgi(mesaj):
    messagebox.showinfo("Yurt Yönetim Sistemi", mesaj)


def onay(mesaj):
    return messagebox.askyesno("Onay", mesaj)


# Prosedürden gelen numarayı kullanıcıya gösteriyorum. Form hatalarını ayrı ele alıyorum.
def hata(e):
    """
    Hata gösterimi. Veritabanı hatalarında (prosedür/trigger THROW'ları dahil) veritabanının
    kendi Türkçe mesajı ve hata numarası gösterilir; böylece kullanıcı işlemin NEDEN
    reddedildiğini görür.
    """
    if isinstance(e, db.VeritabaniHatasi):
        ek = f" (hata {e.numara})" if e.numara else ""
        metin = f"İşlem reddedildi{ek}:\n\n{e.mesaj}"
    elif isinstance(e, GirdiHatasi):
        metin = str(e)
    else:
        metin = "Beklenmeyen hata:\n\n" + str(e)
    messagebox.showwarning("Yurt Yönetim Sistemi", metin)


def sor(baslik, soru):
    """Tek satır metin soran pencere. İptal edilirse None döner."""
    return simpledialog.askstring(baslik, soru)


# ---- veri değişti bildirimi ------------------------------------------------------------
_dinleyiciler = []


# Örneğin ödeme alındığında hem borç listesi hem özet kartları yeniden okunur.
def degisti():
    """Bir ekleme/güncelleme/silme olunca TÜM sekmeleri yeniler (hata olursa yalnızca ilkini gösterir)."""
    ilk_hata = None
    for yenile in list(_dinleyiciler):
        try:
            yenile()
        except Exception as e:  # noqa: BLE001
            ilk_hata = ilk_hata or e
    if ilk_hata is not None:
        hata(ilk_hata)


# İşlem başarılı olursa ekranları yeniliyorum. Hata varsa mesajı gösterip başarı akışını durduruyorum.
def calis(islem, basari=None):
    """
    Bir işlemi güvenli çalıştırır. Hata olursa mesaj kutusu gösterir ve None döner.
    Başarılıysa (varsa) başarı mesajını gösterir, tüm sekmeleri yeniler, işlemin sonucunu döner.
    İşlemin sonucu None olmamalı (prosedür çağrıları sözlük, calistir sayı döndürür).
    """
    try:
        sonuc = islem()
    except Exception as e:  # noqa: BLE001
        hata(e)
        return None
    if basari:
        bilgi(basari)
    degisti()
    return sonuc


# ---- değer dönüştürme -----------------------------------------------------------------
def bos_ise_none(metin):
    metin = (metin or "").strip()
    return metin or None


# Para tutarını Decimal olarak okuyorum. Virgülle yazılan tutarı da kabul ediyorum.
def ondalik(metin, alan="Tutar"):
    """'1250,50' veya '1250.50' -> Decimal. Geçersizse anlaşılır hata verir."""
    try:
        return Decimal((metin or "").strip().replace(",", "."))
    except InvalidOperation as e:
        raise GirdiHatasi(f"{alan} sayı olmalı (örn. 1250,50).") from e


def bicim(deger):
    """Tabloda gösterilecek metin: tarih gg.aa.yyyy, ondalık sayı 2 haneli, None boş."""
    if deger is None:
        return ""
    if isinstance(deger, datetime):
        return deger.strftime("%d.%m.%Y %H:%M")
    if isinstance(deger, date):
        return deger.strftime("%d.%m.%Y")
    if isinstance(deger, Decimal):
        return f"{deger:.2f}"
    if isinstance(deger, bool):
        return "Evet" if deger else "Hayır"
    return str(deger)


# ---- tablo ----------------------------------------------------------------------------
class Tablo(ttk.Frame):
    """Kaydırma çubuklu, renkli satırlı salt-okunur tablo (Treeview)."""

    def __init__(self, ana, yukseklik=8, secince=None):
        super().__init__(ana)
        self.kolonlar, self.satirlar = [], []
        self.agac = ttk.Treeview(self, show="headings", height=yukseklik, selectmode="browse")
        dikey = ttk.Scrollbar(self, orient="vertical", command=self.agac.yview)
        yatay = ttk.Scrollbar(self, orient="horizontal", command=self.agac.xview)
        self.agac.configure(yscrollcommand=dikey.set, xscrollcommand=yatay.set)
        self.agac.grid(row=0, column=0, sticky="nsew")
        dikey.grid(row=0, column=1, sticky="ns")
        yatay.grid(row=1, column=0, sticky="ew")
        self.rowconfigure(0, weight=1)
        self.columnconfigure(0, weight=1)
        for ad, renk in RENKLER.items():
            self.agac.tag_configure(ad, background=renk)
        self.agac.tag_configure("cift", background="#F5F8FC")
        if secince:
            self.agac.bind("<<TreeviewSelect>>", lambda _e: secince())

    # Görünen metinle gerçek satırı ayırıyorum. Arka planda kimlik numaraları korunur.
    def doldur(self, kolonlar, satirlar, gizli=()):
        """Tabloyu yeniden çizer. gizli: ekranda gösterilmeyecek ama okunabilecek kolonlar (ör. ID'ler)."""
        self.kolonlar, self.satirlar = list(kolonlar), list(satirlar)
        self.agac.delete(*self.agac.get_children())
        # Rapor değişince eski başlıklar yeni sorguda bulunmayabilir.
        # Önce sabit sütun listesini kaldırıyorum, sonra yeni başlıkları tanımlıyorum.
        self.agac["displaycolumns"] = "#all"
        self.agac["columns"] = self.kolonlar
        gorunen = [k for k in self.kolonlar if k not in gizli]
        self.agac["displaycolumns"] = gorunen
        for i, k in enumerate(self.kolonlar):
            en_uzun = max([len(k)] + [len(bicim(s[i])) for s in self.satirlar[:200]])
            self.agac.heading(k, text=k)
            self.agac.column(k, width=min(max(en_uzun * 8 + 20, 60), 340), stretch=False)
        durum_idx = next((i for i, k in enumerate(self.kolonlar) if k in ("Durum", "YurtDurumu")), None)
        for n, satir in enumerate(self.satirlar):
            etiket = ()
            if durum_idx is not None and satir[durum_idx] in RENKLER:
                etiket = (satir[durum_idx],)
            elif n % 2:
                etiket = ("cift",)
            self.agac.insert("", "end", iid=str(n), values=[bicim(v) for v in satir], tags=etiket)

    def secili_satir(self):
        """Seçili satırı {kolon: ham değer} sözlüğü olarak verir; seçili yoksa None."""
        secim = self.agac.selection()
        if not secim:
            return None
        return dict(zip(self.kolonlar, self.satirlar[int(secim[0])]))

    def secili(self, kolon):
        satir = self.secili_satir()
        return None if satir is None else satir.get(kolon)


# ---- giriş kutuları -------------------------------------------------------------------
class SecimKutusu(ttk.Combobox):
    """Görünen yazı ile gerçek değeri (ID) ayıran açılır liste. Kullanıcı 'Ayşe Yılmaz' görür, biz 1 alırız."""

    def __init__(self, ana, genislik=32):
        super().__init__(ana, state="readonly", width=genislik)
        self._degerler = []

    # Kullanıcı adı görür. Kod açılır listedeki seçimi ilgili kayıt numarasına çevirir.
    def yukle(self, satirlar, bos_satir=False):
        """satirlar: [(görünen, değer), ...]. Önceki seçim varsa korunmaya çalışılır."""
        onceki = self.deger()
        liste = [("(tümü / seçilmedi)", None)] if bos_satir else []
        liste += [(str(g), d) for g, d in satirlar]
        self._degerler = [d for _, d in liste]
        self["values"] = [g for g, _ in liste]
        if not liste:
            self.set("")
        else:
            self.current(self._degerler.index(onceki) if onceki in self._degerler else 0)

    def yukle_sorgu(self, sql, bos_satir=False, parametreler=None):
        """SQL'in ilk sütunu = değer, ikinci sütunu = görünen yazı olmalı."""
        _, satirlar = db.vt.sorgu(sql, parametreler)
        self.yukle([(s[1], s[0]) for s in satirlar], bos_satir)

    def deger(self):
        i = self.current()
        return self._degerler[i] if 0 <= i < len(self._degerler) else None

    def sec(self, deger):
        if deger in self._degerler:
            self.current(self._degerler.index(deger))


class TarihGiris(ttk.Entry):
    """gg.aa.yyyy biçiminde tarih girişi. deger() -> datetime.date"""
    BICIM, ORNEK = "%d.%m.%Y", "gg.aa.yyyy"

    def __init__(self, ana, baslangic=None, genislik=14):
        super().__init__(ana, width=genislik)
        self.yaz(baslangic or date.today())

    def yaz(self, tarih):
        self.delete(0, "end")
        self.insert(0, tarih.strftime(self.BICIM) if tarih else "")

    # Tarihi SQL Server'a göndermeden önce gün, ay ve yıl biçimini kontrol ediyorum.
    def _oku(self):
        try:
            return datetime.strptime(self.get().strip(), self.BICIM)
        except ValueError as e:
            raise GirdiHatasi(f"Tarih '{self.ORNEK}' biçiminde olmalı (örn. {datetime.now().strftime(self.BICIM)}).") from e

    def deger(self):
        return self._oku().date()


class TarihSaatGiris(TarihGiris):
    """gg.aa.yyyy ss:dd biçiminde tarih+saat. deger() -> datetime.datetime"""
    BICIM, ORNEK = "%d.%m.%Y %H:%M", "gg.aa.yyyy ss:dd"

    def __init__(self, ana, baslangic=None, genislik=18):
        super().__init__(ana, baslangic or datetime.now().replace(second=0, microsecond=0), genislik)

    def deger(self):
        return self._oku()


class SayiGiris(ttk.Spinbox):
    """Aralığı sınırlı sayı kutusu. deger() -> int"""

    def __init__(self, ana, en_az, en_cok, baslangic=None, genislik=8):
        super().__init__(ana, from_=en_az, to=en_cok, width=genislik)
        self.set(en_az if baslangic is None else baslangic)

    def deger(self):
        try:
            return int(self.get())
        except ValueError as e:
            raise GirdiHatasi("Bu alan tam sayı olmalı.") from e


class Kutu(ttk.Checkbutton):
    """İşaret kutusu: deger() -> True/False"""

    def __init__(self, ana, metin, varsayilan=False):
        self._var = tk.BooleanVar(value=varsayilan)
        super().__init__(ana, text=metin, variable=self._var)

    def deger(self):
        return bool(self._var.get())


def yaz(giris, metin):
    """Bir Entry'nin içeriğini değiştirir (None -> boş)."""
    giris.delete(0, "end")
    giris.insert(0, "" if metin is None else str(metin))


# ---- form düzeni ----------------------------------------------------------------------
class Form(ttk.Frame):
    """'Etiket + kutu' satırlarını alt alta dizen form. (Elle piksel hesabı yok; ızgara düzeni kullanılır.)"""

    def __init__(self, ana):
        super().__init__(ana, padding=6)
        self._satir = 0
        self.columnconfigure(1, weight=1)

    def _ekle(self, etiket, parca):
        ttk.Label(self, text=etiket).grid(row=self._satir, column=0, sticky="w", padx=(0, 8), pady=3)
        parca.grid(row=self._satir, column=1, sticky="ew", pady=3)
        self._satir += 1
        return parca

    def metin(self, etiket, genislik=30):
        return self._ekle(etiket, ttk.Entry(self, width=genislik))

    def secim(self, etiket, genislik=30):
        return self._ekle(etiket, SecimKutusu(self, genislik))

    def tarih(self, etiket, baslangic=None):
        return self._ekle(etiket, TarihGiris(self, baslangic))

    def tarih_saat(self, etiket, baslangic=None):
        return self._ekle(etiket, TarihSaatGiris(self, baslangic))

    def sayi(self, etiket, en_az, en_cok, baslangic=None):
        return self._ekle(etiket, SayiGiris(self, en_az, en_cok, baslangic))

    def kutu(self, metin, varsayilan=False):
        k = Kutu(self, metin, varsayilan)
        k.grid(row=self._satir, column=1, sticky="w", pady=3)
        self._satir += 1
        return k

    def dugmeler(self, *tanimlar):
        """tanimlar: (yazı, komut) veya (yazı, komut, True=vurgulu). İki sütunu kaplayan düğme sırası."""
        cerceve = ttk.Frame(self)
        for t in tanimlar:
            ttk.Button(cerceve, text=t[0], command=t[1],
                       style="Vurgu.TButton" if len(t) > 2 and t[2] else "TButton").pack(side="left", padx=(0, 6), pady=4)
        cerceve.grid(row=self._satir, column=0, columnspan=2, sticky="w", pady=(6, 0))
        self._satir += 1
        return cerceve


def baslik(ana, metin):
    return ttk.Label(ana, text=metin, style="Baslik.TLabel")


def stilleri_kur(kok):
    """Pencerenin genel görünümü (renkler, yazı tipleri)."""
    s = ttk.Style(kok)
    try:
        s.theme_use("clam")
    except tk.TclError:
        pass
    s.configure("Baslik.TLabel", font=("Segoe UI", 11, "bold"), foreground=ANA)
    s.configure("Treeview.Heading", background=ANA, foreground="white", font=("Segoe UI", 9, "bold"))
    s.map("Treeview", background=[("selected", ACIK)], foreground=[("selected", "black")])
    s.configure("Vurgu.TButton", background=ANA, foreground="white")
    s.map("Vurgu.TButton", background=[("active", "#2E75B6")])
    s.configure("Kart.TFrame", background=ACIK)
    s.configure("KartDeger.TLabel", background=ACIK, foreground=ANA, font=("Segoe UI", 18, "bold"))
    s.configure("KartYazi.TLabel", background=ACIK)


class SekmeTaban(ttk.Frame):
    """Tüm sekmelerin atası: veri değişince yenile() otomatik çağrılır."""

    # Her sekme kendi yenileme işlevini ortak listeye kaydeder.
    def __init__(self, ana):
        super().__init__(ana, padding=4)
        _dinleyiciler.append(self.yenile)

    def yenile(self):
        """Alt sınıflar tablolarını/kutularını veritabanından yeniden yükler."""
        raise NotImplementedError
