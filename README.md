# AD_BulkDelete

A PowerShell tool that bulk deletes Active Directory computer objects (along with associated Bitlocker objects) listed from a CSV file. Before any deletion occurs, the script checks that every computer is active Active Directory (to preserve bitlocker records for inactive computers). The script then shows you exactly what will be removed and asks for confirmation, before recording actions to a timestamped log.

```
╔══════════════════════════════════════════════════════════════╗
║                                                              ║
║    ____          _  _     ____         _        _            ║
║   | __ )  _   _ | || | __|  _ \   ___ | |  ___ | |_   ___    ║
║   |  _ \ | | | || || |/ /| | | | / _ \| | / _ \| __| / _ \   ║
║   | |_) || |_| || ||   < | |_| ||  __/| ||  __/| |_ |  __/   ║
║   |____/  \__,_||_||_|\_\|____/  \___||_| \___| \__| \___|   ║
║                                                              ║
╠══════════════════════════════════════════════════════════════╣
║                Bulk AD Computer Deletion Tool                ║
╚══════════════════════════════════════════════════════════════╝
```
<br />

## Workflow

AD_BulkDelete reads computer names from a simple one-column CSV file called "computers.csv" that is in the same directory as the script. Before processing, it cleans the input by trimming whitespace, skipping blank rows and removing duplicates. It then checks that each computer exists in Active Directory before asking for Yes/No confirmation. The preview shows the Name, Enabled status, Last Logon Date, operating system and Distinguished Name of every object that will be deleted. After preview confirmation, the script deletes each computer recursively  which also removes child objects such as BitLocker recovery information. Every action is written to a timestamped log file that is created in the same directory that the script is in.
<br />

```mermaid
flowchart LR
    A[AD_BulkDelete reads the csv file] --> B[AD check]
    B --> C[Yes/No deletion preview] --> D[Computers and their child objects are deleted]
```
<br />

```
Unique computer names in CSV: 3
Found: PC-001234 (CN=PC-001234,OU=Computers,DC=domain,DC=com)
Found: PC-005678 (CN=PC-005678,OU=Computers,DC=domain,DC=com)
WARNING: Not found / lookup failed: LAPTOP-ABC123 - Cannot find an object with identity...

The following 2 computer(s) will be DELETED from Active Directory:

Name       Enabled LastLogonDate        OperatingSystem      DistinguishedName
----       ------- -------------        ---------------      -----------------
PC-001234  False   6/14/2026 8:02:11 AM Windows 11 Pro       CN=PC-001234,OU=...
PC-005678  False   5/02/2026 3:45:50 PM Windows 10 Enterprise CN=PC-005678,OU=...

Confirm deletion
Delete these 2 computer object(s)? This cannot be undone without the AD Recycle Bin.
[Y] Yes  [N] No  [?] Help (default is "N"):
```
<br />

> [!WARNING]
> This script permanently deletes AD objects and associated child records. If the **Recycle Bin** is not enabled in your domain, the deleted objects cannot be easily restored.

## Usage

Before running the script, the attached CSV file called "computers.csv" must also be in the same directory as the script.  The CSV must have a **`Name`** column that contains the short computer hostname (not FQDN) per row for all computers that are to be deleted. 
<br />

<img width="156" height="323" alt="image" src="https://github.com/user-attachments/assets/412923a9-ebc8-42b7-9bab-55f20310a635" />
<br />
<br />

AD_BulkDelete has two parameters that can be used if either the default CSV or logging parameters need to be changed. The default parameters are set to the same directory as the script.

| Parameter  | Default                                    | Description                                   |
| ---------- | ------------------------------------------ | --------------------------------------------- |
| `-CsvPath` | `.\computers.csv`                          | Path to the CSV file of computer names        |
| `-LogPath` | `.\Remove-ADComputers_yyyyMMdd_HHmmss.log` | Path to the log file (timestamped by default) |
<br />

```powershell
.\BulkDelete.ps1 -CsvPath "C:\Temp\StaleComputers.csv" -LogPath "C:\Logs\BulkDelete.log"
```
<br />

> [!NOTE]
> Make sure to execute this scrapt with an account that has Active Directory permissions to delete computers.

## Logging

Default logging is saved in the same directory that the script is executed in with the name `Remove-ADComputers_yyyyMMdd_HHmmss.log`. Each log line uses this format: `yyyy-MM-dd HH:mm:ss [LEVEL] Message`.
<br />

| Level     | Meaning                                   | Console Color    |
| --------- | ----------------------------------------- | ---------------- |
| `INFO`    | General progress                          | Default          |
| `WARN`    | Computer not found, or the user cancelled | Yellow (warning) |
| `ERROR`   | CSV problem or failed deletion            | Red              |
| `SUCCESS` | Computer removed                          | Green            |
<br />

```
2026-12-08 09:41:02 [INFO] ===== BulkDelete started by DOMAIN\jdoe on ADMIN-PC01 =====
2026-12-08 09:41:02 [INFO] CSV: .\computers.csv
2026-12-08 09:41:02 [INFO] Unique computer names in CSV: 3
2026-12-08 09:41:05 [INFO] User confirmed deletion of 2 object(s).
2026-12-08 09:41:06 [SUCCESS] Removed: PC-001234
2026-12-08 09:41:06 [SUCCESS] Removed: PC-005678
2026-12-08 09:41:06 [INFO] Summary: Removed=2 Failed=0 NotFound=1
2026-12-08 09:41:06 [INFO] ===== Run finished =====
```
<br />

## Exit Codes

| Code | Meaning                                                              |
| ---- | -------------------------------------------------------------------- |
| `0`  | Run completed, no matching computers were found or the user chose No |
| `1`  | CSV not found, empty or missing the `Name` column                    |
<br />

> [!NOTE]
> Individual deletion failures are logged but do **not** change the exit code. Check the summary line in the log for `Failed=` counts.

---

><h3>Requirements</h3>
>
>- Windows PowerShell 5.1 or higher
>- Active Directory permissions and access
>- Rights to delete computer objects, plus their child objects, in the target OUs
>- Interactive session (this is not intended for unattended deployments)
>- Use short hostnames only (like `PC-001234`) as FQDNs in the CSV will fail and be skipped
>- AD_BulkDelete.ps1 uses whichever the default DC the AD module picks
