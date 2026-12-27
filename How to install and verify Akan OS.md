\## Easy Step-by-Step Guide: Download, Verify \& Install Akan OS 1.0



Before starting, make sure you have:

\* A \*\*USB flash drive\*\* (at least \*\*8 GB\*\*) with \*\*no important files\*\* on it (all data on the USB drive will be erased).

\* A computer with \*\*4 GB RAM\*\* (8 GB recommended) and \*\*25 GB of free storage space\*\*.

\* \*Important:\* Back up your personal files before installing any operating system.



\---



\### Step 1: Download Akan OS into Your Downloads Folder

1\. Go to the \[Akan OS Official Website](https://akan-os.pages.dev/) or the \[Internet Archive Release Page](https://archive.org/details/akan-os-1.0-amd64) and click \*\*Direct ISO Download\*\* (or use the \*\*Torrent\*\* option if your internet connection is slow or unstable).

2\. Save the file (`akan-os-1.0-amd64.iso`, 3.95 GB) directly into your \*\*Downloads\*\* folder.

3\. Wait until the download reaches 100% before moving to Step 2.



\---



\### Step 2: Verify Your Download (SHA-256 Check)

Verifying the file proves your download was not damaged by a Wi-Fi drop and is 100% authentic. Your result must match this official code:



> \*\*Official SHA-256 Code:\*\*  

> `5c04c12139b1799c4e418f6212f48de05edceee13106bd9280747006d5d794b1`



\#### 1. Windows (Windows 10 \& 11)

1\. Open \*\*File Explorer\*\* and go to your \*\*Downloads\*\* folder (where `akan-os-1.0-amd64.iso` is saved).

2\. Right-click on an \*\*empty white space\*\* inside the \*\*Downloads\*\* folder and select \*\*Open in Terminal\*\* \*(on Windows 10, hold \*\*Shift + Right-click\*\* on empty space and click \*\*Open PowerShell window here\*\*)\*.

3\. Type or paste this exact command and press \*\*Enter\*\*:

&#x20;  ```powershell

&#x20;  Get-FileHash akan-os-1.0-amd64.iso -Algorithm SHA256

&#x20;  ```

4\. Wait 15–30 seconds until a code appears under \*\*Hash\*\*.

5\. Compare it with the \*\*Official SHA-256 Code\*\* above. \*(Windows shows capital letters—as long as all letters and numbers match, your file is valid.)\*



\#### 2. Linux (Ubuntu, Linux Mint, etc.)

1\. Open your \*\*File Manager\*\* and navigate to your \*\*Downloads\*\* folder.

2\. Right-click on an \*\*empty space\*\* inside the \*\*Downloads\*\* folder and click \*\*Open in Terminal\*\*.

3\. Type or paste this exact command and press \*\*Enter\*\*:

&#x20;  ```bash

&#x20;  sha256sum akan-os-1.0-amd64.iso

&#x20;  ```

4\. Wait 15–30 seconds until a code appears on screen.

5\. Confirm it matches the \*\*Official SHA-256 Code\*\* above.



\#### 3. Mac (macOS)

1\. Open \*\*Finder\*\* and click \*\*Downloads\*\* in the left sidebar.

2\. Right-click on the \*\*Downloads\*\* folder name in the path bar at the bottom \*(if hidden, click \*\*View -> Show Path Bar\*\* in the top menu)\* and select \*\*New Terminal at Folder\*\*.

3\. Type or paste this exact command and press \*\*Enter\*\*:

&#x20;  ```bash

&#x20;  shasum -a 256 akan-os-1.0-amd64.iso

&#x20;  ```

4\. Wait 15–30 seconds until a code appears on screen.

5\. Confirm it matches the \*\*Official SHA-256 Code\*\* above.



\---



\### Step 3: Flash Akan OS onto Your USB Drive (Using balenaEtcher)

balenaEtcher is a free tool that safely writes Akan OS onto your USB flash drive in three clicks.



\#### 1. Windows

1\. Download and install \*\*balenaEtcher for Windows\*\* from \[etcher.balena.io](https://etcher.balena.io/).

2\. Open \*\*balenaEtcher\*\* and plug your empty \*\*8 GB+ USB flash drive\*\* into your PC.

3\. Click \*\*Flash from file\*\*, open your \*\*Downloads\*\* folder, and select `akan-os-1.0-amd64.iso`.

4\. Click \*\*Select target\*\* and tick the box next to your USB flash drive \*(check the drive size carefully so you do not select an external hard drive)\*.

5\. Click \*\*Flash!\*\*, click \*\*Yes\*\* if Windows asks for permission, and wait until it says \*\*Flash Complete!\*\*



\#### 2. Linux

1\. Download \*\*balenaEtcher for Linux (x64 AppImage)\*\* from \[etcher.balena.io](https://etcher.balena.io/) into your \*\*Downloads\*\* folder.

2\. Right-click the downloaded `.AppImage` file -> click \*\*Properties\*\* -> open the \*\*Permissions\*\* tab -> check \*\*Allow executing file as program\*\* -> close the window and double-click the file to launch it.  

&#x20;  \*(Shortcut for Linux Mint users: You can also right-click `akan-os-1.0-amd64.iso` directly in \*\*Downloads\*\* and select \*\*Make Bootable USB Stick\*\*.)\*

3\. Plug in your \*\*8 GB+ USB flash drive\*\*, click \*\*Flash from file\*\*, select `akan-os-1.0-amd64.iso`, click \*\*Select target\*\*, select your USB drive, and click \*\*Flash!\*\*



\#### 3. Mac (macOS)

1\. Download \*\*balenaEtcher for macOS\*\* from \[etcher.balena.io](https://etcher.balena.io/), open the `.dmg` file, and drag \*\*balenaEtcher\*\* into your \*\*Applications\*\* folder (then open it).

2\. Plug your empty \*\*8 GB+ USB flash drive\*\* into your Mac \*(use a USB-C adapter if required)\*.

3\. Click \*\*Flash from file\*\*, go to \*\*Downloads\*\*, and select `akan-os-1.0-amd64.iso`.

4\. Click \*\*Select target\*\* and choose your USB flash drive.

5\. Click \*\*Flash!\*\*, type your Mac password when prompted, and wait until it says \*\*Flash Complete!\*\*



\---



\### Step 4: Boot \& Install Akan OS on Your Computer

1\. \*\*Leave the USB drive plugged in\*\* and \*\*Restart\*\* your computer.

2\. \*\*Open your computer's Boot Menu\*\* immediately as the screen lights up (before your old operating system loads):

&#x20;  \* \*\*Windows PCs \& Laptops:\*\* Tap the Boot Menu key repeatedly right after pressing Power:

&#x20;    \* \*\*Dell / Lenovo:\*\* `F12`

&#x20;    \* \*\*HP:\*\* `F9` or `Esc`

&#x20;    \* \*\*ASUS / Acer:\*\* `F8`, `F12`, or `Esc`

&#x20;  \* \*\*Intel Macs:\*\* Press and hold the \*\*Option (⌥)\*\* key immediately after turning on your Mac until drive icons appear, then click \*\*EFI Boot\*\* (the orange USB icon). \*(Note: Akan OS is built for 64-bit Intel/AMD PCs and Intel Macs; it does not run natively on Apple Silicon M1/M2/M3/M4 Macs.)\*

3\. \*\*Boot into Akan OS:\*\* Select your USB flash drive from the list and press \*\*Enter\*\* on \*\*Start Akan OS\*\*.

4\. \*\*Test the Live Desktop:\*\* Akan OS will boot directly from the USB drive without modifying your hard drive. If a login prompt ever appears, use:

&#x20;  \* \*\*Username:\*\* `live`

&#x20;  \* \*\*Password:\*\* `live`

5\. \*\*Install Permanently:\*\* Double-click the \*\*Install Akan OS\*\* icon on the desktop and follow the guided setup (choose your language, Wi-Fi, timezone, and create your personal username and password).

6\. \*\*Restart \& Remove USB:\*\* Once installation finishes, click \*\*Restart Now\*\*, unplug the USB drive when prompted on screen, and press \*\*Enter\*\*.



