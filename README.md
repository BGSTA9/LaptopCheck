# Laptop Check

A menu-driven health check for a second-hand Windows 10/11 laptop. No USB stick needed.

## Run

1. Get the owner's permission and plug in the charger.
2. Right-click Start and open **Terminal (Admin)** or **PowerShell (Admin)**.
3. Paste this:

```powershell
irm https://raw.githubusercontent.com/BGSTA9/LaptopCheck/main/LaptopCheck.ps1 | iex
```

The repository must be public. This command runs whatever is in the script, so only use it with a repository you control.

## Menu

| Option | What it does |
|---|---|
| 1 | Reports specs, SSD, battery, device problems and crash history |
| 2 | Installs CrystalDiskInfo, OCCT and Cinebench R23 with winget |
| 3 | Opens a live GPU monitor (NVIDIA only) and lists the stress tests to run |
| 4 | Shows errors and hardware warnings logged in the last 2 hours |
| 5 | Opens the Windows RAM test, which restarts the laptop |
| 6 | Shows the RAM test result |
| 7 | Uninstalls the tools it added and deletes `C:\LaptopCheck` |

The stress tests in OCCT and Cinebench must be started by hand.

Reports are saved in `C:\LaptopCheck`. Copy what you need before using option 7. Reports contain the laptop's serial number, so do not commit them to this repository.
