#!/usr/bin/env python3
"""
rapor_uret.py
-------------
SQL/04_Sorgular.sql dosyasındaki 14 sorguyu okuyup arayüzün "Raporlar" sekmesinin
kullandığı Python dosyasını (Arayuz/YurtYonetimPy/raporlar.py) üretir.

Sorguların kaynağı 04_Sorgular.sql dosyasıdır. Arayüzde 8 ve 13 numaralı
raporlar örnek tarihin yerine SQL Server'ın güncel tarihini kullanır.
"""
import re
from pathlib import Path

KOK = Path(__file__).resolve().parent.parent
kaynak = (KOK / "SQL" / "04_Sorgular.sql").read_text(encoding="utf-8")
# Her sorguyu başlığından ayırıyorum. 8 ve 13 numaralı raporlarda arayüz güncel tarihi kullanır.

parcalar = re.split(r"^-- ##SORGU (\d+) \| (.+)$", kaynak, flags=re.M)
# parcalar: [önsöz, no, başlık, gövde, no, başlık, gövde, ...]
sorgular = []
for i in range(1, len(parcalar), 3):
    no, baslik, govde = int(parcalar[i]), parcalar[i + 1].strip(), parcalar[i + 2]
    govde = re.sub(r"^GO\s*$", "", govde, flags=re.M)             # GO, SSMS komutudur; Python'dan gönderilemez
    m = re.search(r"/\*(.*?)\*/", govde, flags=re.S)               # açıklama bloğu
    aciklama = re.sub(r"\s+", " ", m.group(1)).strip() if m else ""
    # NOT satırı Python dosyasına yorum olarak gider, ekrandaki rapor açıklamasına eklenmez.
    aciklama, _, not_metni = aciklama.partition(" NOT: ")
    govde = re.sub(r"/\*.*?\*/", "", govde, count=1, flags=re.S)   # açıklamayı SQL'den çıkar
    govde = govde.replace("'2026-12-20T18:00:00'", "SYSDATETIME()")
    govde = govde.replace("'20261220'", "CAST(GETDATE() AS DATE)")
    govde = "\n".join(l.rstrip() for l in govde.strip().splitlines())
    assert '"""' not in govde and "\\" not in govde
    sorgular.append((no, baslik, aciklama, govde, not_metni))

assert len(sorgular) == 14, len(sorgular)
c = ['# Araclar/rapor_uret.py tarafından SQL/04_Sorgular.sql dosyasından ÜRETİLMİŞTİR. Elle değiştirmeyin.',
     '"""Raporlar sekmesinde listelenen 14 SQL sorgusu.\n\nBu dosya 04_Sorgular.sql\'den araç ile üretiliyor; böylece rapordaki sorgularla arayüzdeki rapor sekmesi hiç ayrışmıyor.\n"""', '', 'RAPORLAR = [']
for no, baslik, acik, sql, not_metni in sorgular:
    if not_metni:
        c.append("    # " + not_metni)
    c.append("    {")
    c.append(f'        "no": {no},')
    c.append(f'        "baslik": {baslik!r},')
    c.append(f'        "aciklama": {acik!r},')
    c.append('        "sql": """')
    c.append(sql)
    c.append('""",')
    c.append("    },")
c += [']', '']
hedef = KOK / "Arayuz" / "YurtYonetimPy" / "raporlar.py"
hedef.write_text("\n".join(c), encoding="utf-8")
print(len(sorgular), "sorgu yazıldı ->", hedef)
