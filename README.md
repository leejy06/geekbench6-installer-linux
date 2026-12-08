# geekbench6-installer-linux
One-click Geekbench 6 installer for Ubuntu and Debian x86_64 systems.

## Installation

Download the script.

```bash
curl -fL "https://raw.githubusercontent.com/leejy06/geekbench6-installer-linux/main/install-geekbench6.sh" -o install-geekbench6.sh
```

Run the installer to choose a release. Press Enter at the version prompt to use **6.7.1**.

```bash
sudo bash install-geekbench6.sh
```

To choose a release directly, pass its version number.

```bash
sudo bash install-geekbench6.sh 6.6.0
```

The installer includes SHA-256 checksums for **6.7.2**, **6.7.1**, **6.7.0**, **6.6.0**, and **6.5.0**. For a new install of an unlisted Geekbench 6 release, provide a trusted SHA-256 checksum for the official Linux x86_64 archive.

Each version is installed under `/opt/geekbench6/<version>`. The `geekbench6` command runs the selected release.

## Disclaimer

This project is an unofficial, community-created installation script designed for ease of use.

I do not own Geekbench or any associated trademarks, software, binaries,
logos, or other intellectual property. Geekbench is proprietary software
developed and owned by Primate Labs Inc.

This repository does not contain or redistribute Geekbench binaries. The
installer downloads Geekbench directly from the official Primate Labs CDN.

This project is not affiliated with, sponsored by, approved by, or endorsed
by Primate Labs Inc. Users are responsible for reviewing and complying with
the official Geekbench End User License Agreement before installing or using
Geekbench:

https://www.primatelabs.com/legal/eula-v6.html

Any license included in this repository applies only to the original installer
script and documentation—not to Geekbench itself.

For any inquiries please send a mail to mail@leejy.xyz. 
