# WSL Ubuntu Chroot with CUDA Support

This repository provides scripts to mount a physical Ubuntu SSD from Windows into WSL2 inside a chroot environment containing the core systems necessary to run native Linux graphical applications, CUDA workloads, and more, seamlessly inside your WSL instance.

This setup is specialized to pass-through the GPU securely while mitigating known WSL2 `nvidia-smi` mount-namespace crashes (`MountEnum: No such file or directory`) utilizing a custom python dashboard.

## Overview of Scripts

- `launch-ubuntu.bat`: The core launch script that mounts the drive, dynamically sets up core namespace mounts, and handles NVIDIA library hooks.
- `fake-nvidia-smi.py`: A drop-in python replacement for `nvidia-smi` bypassing the exe stub crash bug. It replicates standard output using `pynvml` directly via `/dev/dxg`.
- `config.template.bat`: The configuration template you must rename to `config.bat` to manage your host-specific variables.

## Getting Started

### 1. Requirements
*   Windows 11 with WSL2
*   A dedicated physical drive containing an Ubuntu ext4 partition
*   NVIDIA GPU with drivers installed on the Windows Host

### 2. Configuration Setup

Copy the `config.template.bat` file and rename it to `config.bat`.

```cmd
copy config.template.bat config.bat
```

Edit `config.bat` to match your physical drive and mount properties:

```bat
@echo off
:: The mount point inside WSL where the chroot will reside
set CHROOT_PATH=/mnt/wsl/PHYSICALDRIVE1p1

:: The physical drive on Windows containing the Ubuntu partition
:: You can find this by running `wmic diskdrive list brief` in an admin powershell
set PHYSICAL_DRIVE=\\.\PHYSICALDRIVE1

:: The partition number of the Ubuntu root filesystem on the physical drive
set PARTITION=1
```

### 3. Launching the Environment

Run `launch-ubuntu.bat` as an **Administrator**.
This script will mount the external drive to your WSL instance, initialize essential system mounts (`/dev`, `/sys`, `/proc`, `/run`), and drop you into a dedicated bash shell managing the chroot session lifecycle.

> [!WARNING]
> Keep the command prompt window executing the batch script **open**. Closing this window will immediately sever bindings and terminate background services.

### 4. GPU Monitoring (Optional)

Due to a known `wsl2`/`nvidia-smi.exe` crash related to non-standard WSL mount namespaces, standard `nvidia-smi` queries might fail.

We bundle a highly accurate replacement powered by Python's NvML wrapper. Inside your chroot environments shell, initialize the dependencies:
```bash
pip install pynvml
```
Then execute:
```bash
python3 /path/to/fake-nvidia-smi.py
```
This script yields identical table metrics to native smi queries entirely bypassing exe mount requirements.
