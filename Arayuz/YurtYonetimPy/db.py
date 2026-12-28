"""SQL Server bağlantısını ve ortak sorgu işlemlerini burada topladım.
Sekmelerden gelen değerleri pyodbc parametreleriyle gönderiyorum.
İşlem reddedilirse SQL Server hata numarasını ve mesajını arayüze iletiyorum.
"""
import json
import os
import re
from pathlib import Path

VARSAYILAN_BAGLANTI = (
    "DRIVER={ODBC Driver 18 for SQL Server};SERVER=localhost\\SQLEXPRESS;"
    "DATABASE=YurtYonetimDB;Trusted_Connection=yes;TrustServerCertificate=yes"
)


class VeritabaniHatasi(Exception):
    """SQL Server'dan gelen hatayı sadeleştirilmiş hâliyle taşır (numara + Türkçe mesaj)."""

    def __init__(self, mesaj, numara=None):
        super().__init__(mesaj)
        self.mesaj = mesaj
        self.numara = numara


# Ayar önceliği ortam değişkeni, JSON dosyası ve varsayılan bağlantı şeklindedir.
def baglanti_cumlesi():
    """Bağlantı cümlesi: önce YURT_DB_CONNECTION ortam değişkeni, sonra ayarlar.json, yoksa varsayılan."""
    env = os.environ.get("YURT_DB_CONNECTION", "").strip()
    if env:
        return env
    yol = Path(__file__).resolve().parent / "ayarlar.json"
    if yol.exists():
        try:
            ayar = json.loads(yol.read_text(encoding="utf-8"))
            if ayar.get("baglanti"):
                return ayar["baglanti"]
        except (OSError, ValueError):
            pass
    return VARSAYILAN_BAGLANTI


# Hata mesajını ve numarasını ayırıyorum. Örneğin 51035 fazla ödeme demektir.
def _hata_cevir(e):
    """pyodbc hatasından SQL Server'ın mesajını ve hata numarasını ayıklar."""
    ham = str(e.args[1]) if len(e.args) > 1 else str(e)
    # Örnek ham metin: "[42000] [Microsoft][ODBC Driver 18 for SQL Server][SQL Server]Mesaj. (51014) (SQLExecDirectW)"
    m = re.search(r"\[SQL Server\](.*?)\s*\((\d+)\)(?:\s*\(SQL\w+\))*\s*$", ham, re.S)
    if m:
        return VeritabaniHatasi(m.group(1).strip(), int(m.group(2)))
    m = re.search(r"\[SQL Server\](.*)$", ham, re.S)
    if m:
        return VeritabaniHatasi(re.sub(r"\s*\(SQL\w+\)\s*$", "", m.group(1)).strip())
    return VeritabaniHatasi(ham)


# Aynı ad iki kez geçiyorsa iki soru işareti ve iki değer gerekir. Değer sırası bu yüzden önemlidir.
def _adlandirilmis(sql, parametreler):
    """
    "@ad" biçimindeki adlı parametreleri pyodbc'nin istediği "?" işaretine çevirir.
    Örnek: "WHERE Id = @id OR Ad = @ad"  ->  "WHERE Id = ? OR Ad = ?", [id_degeri, ad_degeri]
    """
    degerler = []

    def yerine(m):
        degerler.append(parametreler[m.group(1)])
        return "?"

    return re.sub(r"@(\w+)", yerine, sql), degerler


class Veritabani:
    """Tek bir SQL Server bağlantısını yönetir ve 5 temel işlem sunar."""

    def __init__(self, cumle=None):
        self.cumle = cumle or baglanti_cumlesi()
        self._baglanti = None

    # ---- bağlantı ---------------------------------------------------------------------
    # İlk sorguda bağlantıyı kuruyorum. Açık bağlantı varsa onu tekrar kullanıyorum.
    def _baglan(self):
        if self._baglanti is None:
            try:
                import pyodbc
            except ImportError as e:
                raise VeritabaniHatasi("pyodbc kütüphanesi yüklü değil. Komut: pip install pyodbc") from e
            try:
                # autocommit=True: her komut kendi işlemidir. Transaction'ları zaten
                # stored procedure'ler kendi içinde yönetiyor.
                self._baglanti = pyodbc.connect(self.cumle, autocommit=True, timeout=10)
            except pyodbc.Error as e:
                raise _hata_cevir(e) from e
        return self._baglanti

    def kapat(self):
        if self._baglanti is not None:
            try:
                self._baglanti.close()
            finally:
                self._baglanti = None

    # Bağlantı koparsa tek tekrar var. Yazma sırasında yanıt kaybolursa ilk işlemin tamamlanıp tamamlanmadığı belirsiz kalabilir.
    def _yurut(self, sql, degerler=()):
        """Komutu çalıştırıp imleci verir. Bağlantı koptuysa bir kez yeniden bağlanıp dener."""
        self._baglan()          # pyodbc yoksa burada anlaşılır bir hata verilir
        import pyodbc
        for deneme in (1, 2):
            try:
                imlec = self._baglan().cursor()
                imlec.execute(sql, list(degerler))
                return imlec
            except pyodbc.Error as e:
                kod = str(e.args[0]) if e.args else ""
                if deneme == 1 and kod.startswith("08"):     # 08xxx = bağlantı sorunu
                    self.kapat()
                    continue
                raise _hata_cevir(e) from e

    @staticmethod
    # İlk sonucu veren tabloyu bulup sütun adlarını satırlarla birlikte döndürüyorum.
    def _sonuc_oku(imlec):
        """İlk sonuç tablosunu (kolon adları, satırlar) okur."""
        while imlec.description is None:
            if not imlec.nextset():
                return [], []
        kolonlar = [d[0] for d in imlec.description]
        return kolonlar, [tuple(s) for s in imlec.fetchall()]

    # ---- düz SQL ----------------------------------------------------------------------
    # Ekranda birden fazla satır göstermek için sorgu, tek bir sayı okumak için skaler kullanıyorum.
    def sorgu(self, sql, parametreler=None):
        """SELECT çalıştırır. Dönüş: (kolon adları listesi, satırlar listesi)."""
        degerler = ()
        if parametreler:
            sql, degerler = _adlandirilmis(sql, parametreler)
        return self._sonuc_oku(self._yurut("SET NOCOUNT ON;\n" + sql, degerler))

    def skaler(self, sql, parametreler=None):
        """Tek bir değer döndüren sorgu (COUNT, SUM ...)."""
        _, satirlar = self.sorgu(sql, parametreler)
        return satirlar[0][0] if satirlar else None

    # Yatak ekleme gibi doğrudan SQL işlemleri bu yoldan gider. Tetikleyiciler yine çalışır.
    def calistir(self, sql, parametreler=None):
        """INSERT/UPDATE/DELETE çalıştırır; etkilenen satır sayısını verir."""
        degerler = ()
        if parametreler:
            sql, degerler = _adlandirilmis(sql, parametreler)
        imlec = self._yurut(sql, degerler)
        return max(imlec.rowcount, 0)

    # ---- stored procedure -------------------------------------------------------------
    def prosedur(self, ad, girdi, cikti=None):
        """
        Stored procedure çağırır. girdi: {"ParametreAdi": değer}.
        cikti: OUTPUT parametreleri ve SQL tipleri, örn. {"YeniOgrenciID": "INT"}.
        Dönüş: OUTPUT değerlerini içeren sözlük.
        """
        cikti = cikti or {}
        # Örneğin ödeme için SQL tarafında makbuz ve bakiye değişkenleri hazırlıyorum.
        bildirim = "".join(f"DECLARE @o_{k} {tip}; " for k, tip in cikti.items())
        # Soru işareti kullanıcı değerinin yeridir. OUTPUT ile dönecek alanlar ayrı değişkenlere bağlanır.
        argumanlar = [f"@{k}=?" for k in girdi] + [f"@{k}=@o_{k} OUTPUT" for k in cikti]
        sql = f"SET NOCOUNT ON; {bildirim}EXEC dbo.{ad} {', '.join(argumanlar)};"
        # EXEC tamamlanınca dönen değişkenleri tek satırda okuyabilmek için SELECT ekliyorum.
        if cikti:
            sql += " SELECT " + ", ".join(f"@o_{k} AS {k}" for k in cikti) + ";"
        imlec = self._yurut(sql, list(girdi.values()))
        sonuc = {}
        if cikti:
            kolonlar, satirlar = self._sonuc_oku(imlec)
            if satirlar:
                # Sütun başlıklarını değerlerle eşleştiriyorum. Ekran sonucu örneğin KalanBorc adıyla okuyor.
                sonuc = dict(zip(kolonlar, satirlar[0]))
        else:
            try:
                while imlec.nextset():      # THROW gecikmeli gelirse burada yakalanır
                    pass
            except Exception as e:           # noqa: BLE001
                import pyodbc
                if isinstance(e, pyodbc.Error):
                    raise _hata_cevir(e) from e
        return sonuc

    # Liste döndüren prosedürlerde tek bir OUTPUT değeri yerine bütün sonuç tablosunu okuyorum.
    def prosedur_tablo(self, ad, girdi=None):
        """Sonuç tablosu döndüren (rapor) prosedürü çağırır. Dönüş: (kolonlar, satırlar)."""
        girdi = girdi or {}
        arg = ", ".join(f"@{k}=?" for k in girdi)
        sql = f"SET NOCOUNT ON; EXEC dbo.{ad} {arg};"
        return self._sonuc_oku(self._yurut(sql, list(girdi.values())))


# Uygulama boyunca kullanılan tek nesne. Test sırasında sahte bir nesneyle değiştirilebilir.
vt = Veritabani()
