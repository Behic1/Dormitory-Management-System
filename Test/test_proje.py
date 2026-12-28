"""SQL Server veya masaüstü açmadan çalıştırılabilen proje kontrolleri."""
import csv
import os
import re
import sys
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Arayuz' / 'YurtYonetimPy'))
import db
import raporlar
import ui
from sekmeler.rapor import RaporSekmesi


class ProjeTesti(unittest.TestCase):
    def test_baglanti_onceligi(self):
        with patch.dict(os.environ, {'YURT_DB_CONNECTION': 'SERVER=test'}):
            self.assertEqual(db.baglanti_cumlesi(), 'SERVER=test')

    def test_tekrarlanan_parametre(self):
        sql, args = db._adlandirilmis('SELECT @a, @b, @a', {'b': 2, 'a': "O'Neil"})
        self.assertEqual(sql, 'SELECT ?, ?, ?')
        self.assertEqual(args, ["O'Neil", 2, "O'Neil"])

    def test_prosedur_ciktilari(self):
        vt = db.Veritabani('SERVER=test')
        cursor = Mock(description=[('OdemeID',), ('KalanBorc',)])
        cursor.fetchall.return_value = [(45, 1200)]
        with patch.object(vt, '_yurut', return_value=cursor) as run:
            result = vt.prosedur('usp_OdemeAl', {
                'BorcID': 14, 'Tutar': 1200, 'OdemeYontemi': 'Nakit', 'PersonelID': 6
            }, {'OdemeID': 'INT', 'KalanBorc': 'DECIMAL(10,2)'})
        sql, args = run.call_args.args
        self.assertIn('@KalanBorc=@o_KalanBorc OUTPUT', sql)
        self.assertEqual(args, [14, 1200, 'Nakit', 6])
        self.assertEqual(result, {'OdemeID': 45, 'KalanBorc': 1200})

    def test_sql_hata_kodu(self):
        err = db._hata_cevir(Exception('42000', '[SQL Server]Yatak dolu. (51014) (SQLExecDirectW)'))
        self.assertEqual(err.numara, 51014)

    def test_test_listesi(self):
        source = (ROOT / 'SQL/08_Testler.sql').read_text(encoding='utf-8')
        ids = re.findall(r'^-- (T\d{2}) ', source, re.M)
        with (ROOT / 'Test/Beklenen_Sonuclar.csv').open(encoding='utf-8-sig', newline='') as f:
            rows = list(csv.DictReader(f, delimiter=';'))
        self.assertEqual(ids, [f'T{i:02}' for i in range(1, 100)])
        self.assertEqual(ids, [r['TestNo'] for r in rows])

    def test_rapor_tarihleri(self):
        reports = {r['no']: r['sql'] for r in raporlar.RAPORLAR}
        self.assertEqual(sorted(reports), list(range(1, 15)))
        self.assertIn('SYSDATETIME()', reports[8])
        self.assertIn('GETDATE()', reports[13])

    def test_rapor_gecisi(self):
        # Tk penceresi yerine sütun sırasını kaydeden bir nesne kullanılıyor.
        table = object.__new__(ui.Tablo)
        tree = table.agac = Mock()
        tree.get_children.return_value = ()
        tree.__setitem__ = Mock()
        table.doldur(['BinaAdi'], [('A Blok',)])
        tree.__setitem__.reset_mock()
        table.doldur(['EskiYer', 'YeniYer'], [('B102', 'B201')])
        steps = [call.args for call in tree.__setitem__.call_args_list]
        self.assertEqual(steps[0], ('displaycolumns', '#all'))
        self.assertEqual(steps[-1], ('displaycolumns', ['EskiYer', 'YeniYer']))
        view = object.__new__(RaporSekmesi)
        view.tablo, view.kutu, view.aciklama = table, Mock(), Mock()
        view.kutu.curselection.return_value = (0,)
        view.liste_tanim = [('Rapor', 'Yeni seçim', None)]
        view._secildi()
        self.assertEqual((table.kolonlar, table.satirlar), ([], []))


if __name__ == '__main__':
    unittest.main()
