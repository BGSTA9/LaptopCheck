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

## Check by hand

The script cannot test these.

- **Screen:** look for dead pixels, bright patches or flicker on plain white and plain black images.
- **Keyboard and touchpad:** press every key, and try clicking and scrolling.
- **Ports:** try every USB port, HDMI, the headphone jack and the charging port. Wiggle the charger plug gently to see if charging cuts out.
- **Wireless, camera and sound:** connect to Wi-Fi and Bluetooth, then test the webcam, microphone and speakers.
- **Body:** look for a loose hinge, liquid marks, missing screws, or a bulging base or touchpad. Bulging can mean a swollen battery, so do not buy it.
- **Battery in use:** unplug the charger for 10-15 minutes and watch for sudden drops or a shutdown.

## Check ownership before paying

- **Serial number:** the one in the report should match the sticker on the laptop. Look it up on the manufacturer's warranty page too.
- **BIOS:** make sure it opens without a password.
- **Accounts:** have the seller sign out and reset Windows, then go through setup far enough to see that it does not ask for a company or school login.
