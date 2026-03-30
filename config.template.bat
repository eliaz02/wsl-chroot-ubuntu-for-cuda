@echo off
:: ========================================================
:: CONFIGURATION for WSL Ubuntu Chroot
:: Rename this file to config.bat after applying your settings
:: ========================================================

:: 1. The mount point inside WSL where the chroot will reside
set CHROOT_PATH=/mnt/wsl/PHYSICALDRIVE1p1

:: 2. The physical drive on Windows containing the Ubuntu partition
:: You can find this by running `wmic diskdrive list brief`
set PHYSICAL_DRIVE=\\.\PHYSICALDRIVE1

:: 3. The partition number of the Ubuntu root filesystem on the physical drive
set PARTITION=1
