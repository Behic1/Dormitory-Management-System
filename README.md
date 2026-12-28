# Dormitory Management System

[**Türkçe**](README.tr.md) · [Setup](#run-on-windows) · [ER diagram](Diyagram/ER_Diyagrami.png) · [Test results](Test/Test_Sonuclari.md)

![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-28557B)
![SQL Server](https://img.shields.io/badge/SQL%20Server-T--SQL-953B35)
![Desktop](https://img.shields.io/badge/Desktop-Tkinter-007669)
![Database tests](https://img.shields.io/badge/SQL%20tests-99%20cases-465367)

A Windows desktop app for student housing. Assign a bed, move a student between rooms, collect an installment or review leave requests. The interface and sample records are in Turkish.

I built this university project to explore how SQL Server can keep occupancy and payments consistent across several tables. The Python client uses Tkinter and pyodbc. The database handles the rules that must also apply when a record changes outside the app.

[![Bed availability by building and room, with occupancy totals below](Rapor/Ekran/U02b_odayatak.png)](Rapor/Ekran/U02b_odayatak.png)

*Room C102 has four unoccupied places. One bed is under maintenance, so only three students can move in.*

## Three cases worth trying

| Case | What to look for | Implementation |
|---|---|---|
| Two students request the same bed | Two filtered unique indexes enforce one current stay per bed and per student. Closed stays remain in the history. | [Tables and indexes](SQL/02_Tablolar.sql) |
| A student moves to an occupied bed | The move fails. Rolling back restores the previous stay and bed status. | [Transaction demo, scenario 2](SQL/07_Transactions.sql) |
| A student pays in installments | A payment trigger recalculates the balance status after inserts, updates and deletions. Report 4 totals payments per debt before joining so the original charge is counted once. | [Triggers](SQL/06_Triggers.sql) · [Queries](SQL/04_Sorgular.sql) |

The app also records staff assignments, gate entries and exits, checkouts and an audit trail. Its reporting tab runs 14 queries and two reporting procedures, with CSV export.

| Room transfers | Charges and payments |
|:---:|:---:|
| [![Room transfers](Rapor/Ekran/U03_yerlestirme.png)](Rapor/Ekran/U03_yerlestirme.png) | [![Installments](Rapor/Ekran/U04_odeme.png)](Rapor/Ekran/U04_odeme.png) |
| [Leave and gate activity](Rapor/Ekran/U05_izin.png) | [Occupied bed warning](Rapor/Ekran/U08_hata.png) |

## Run on Windows

Use Python 3.10+ with Tkinter, Microsoft SQL Server, SSMS and Microsoft ODBC Driver 18 for SQL Server. The batch installer also needs the `sqlcmd` command. Run the commands below in PowerShell from the repository root.

> [!WARNING]
> Use a disposable SQL Server instance. The installer recreates the project tables in `YurtYonetimDB` and deletes their existing data. Skip installation if you already have a working database. The Python connection settings do not change the installer's target.

1. **Create the demo database once.** The default instance is `.\SQLEXPRESS` with Windows authentication. Check the server name before pressing `E` to confirm or `H` to cancel. With a different instance, pass its name as the first argument. Without sqlcmd, use the [manual SSMS sequence](KURULUM.md).

   ```powershell
   .\SQL\Kurulum.bat
   ```

2. **Verify the seed data before editing it.** In SSMS run [Kurulum_Kontrol.sql](SQL/Kurulum_Kontrol.sql) and check for six `TAMAM` rows. Run [08_Testler.sql](SQL/08_Testler.sql) in full before using the app or running the transaction demo.

3. **Start the client.** The default connection uses `localhost\SQLEXPRESS`. For another server, copy [ayarlar.example.json](Arayuz/YurtYonetimPy/ayarlar.example.json) to `ayarlar.json` in the same folder and edit `SERVER`. The environment variable `YURT_DB_CONNECTION` overrides the JSON file.

   ```powershell
   py -m venv .venv
   .\.venv\Scripts\python.exe -m pip install -r .\Arayuz\YurtYonetimPy\requirements.txt
   .\.venv\Scripts\python.exe .\Arayuz\YurtYonetimPy\yurt_app.py
   ```

4. **Explore without changing records.** Open **Raporlar**, select a query and click **Çalıştır**. Try queries 7, 10 and 13 to compare room capacity, move history and overdue payments. Queries 8 and 13 use server time in the app and a fixed date of 20 December 2026 in the SQL examples.

## Verification

| Check | Scope | Recorded result |
|---|---|---|
| [SQL Server suite](Test/Test_Plani.md) | 29 valid operations and 70 expected rejections on the original seed | [99 passed, 0 failed](Rapor/Ekran/E03_test_ozet.png) |
| [Python unit tests](Test/test_proje.py) | Parameters, output values, errors, report changes and test inventory | 7 passed using local test doubles and file checks |

Run the Python tests from the root with `py -m unittest discover -s Test -v`. They need Tkinter installed but do not open a window or connect to SQL Server. The [desktop smoke test](Araclar/arayuz_duman_testi.py) uses a simulated database and requires a graphical session.

The SQL tests depend on the initial records. For example, assigning a student first can change the number of available beds. [07_Transactions.sql](SQL/07_Transactions.sql) commits two moves and adds history even though the student returns to the original bed.

## Database reference

[18 tables and 23 relationships](Diyagram/ER_Diyagrami.png) · [Mermaid source](Diyagram/ER_Diyagrami.mmd) · [Data dictionary](Rapor/Tablo_Sozlugu.md) · [20 procedures](SQL/05_StoredProcedures.sql) · [12 triggers](SQL/06_Triggers.sql) · [7 views](SQL/09_Goruntuler.sql)

The example data includes names, identity numbers and phone numbers for testing. Use sample records only. Selecting a staff member records the operator and does not authenticate them. The default connection trusts the local server certificate. Keep the demo local and keep connection files and exported data out of Git.
