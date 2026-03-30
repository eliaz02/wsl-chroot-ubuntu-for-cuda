@echo off
setlocal enabledelayedexpansion

:: 1. ADMINISTRATOR CHECK
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo ========================================================
    echo ERROR: Administrative permissions required!
    echo Please right-click this .bat file and select "Run as administrator".
    echo ========================================================
    pause
    exit /b 1
)

:: 2. LOAD CONFIGURATION
if not exist "%~dp0config.bat" (
    echo ========================================================
    echo ERROR: config.bat not found in the same directory!
    echo Please create it based on config.template.bat.
    echo ========================================================
    pause
    exit /b 1
)
call "%~dp0config.bat"

if "%CHROOT_PATH%"=="" (
    echo ERROR: CHROOT_PATH is not set in config.bat.
    pause
    exit /b 1
)

echo [1/5] Mounting Physical Ubuntu SSD...
wsl --mount %PHYSICAL_DRIVE% --partition %PARTITION% --type ext4 >nul 2>&1

echo [2/5] Binding Core Directories...
wsl -u root -- bash -c "mountpoint -q %CHROOT_PATH%/dev || (umount -l %CHROOT_PATH%/dev/pts %CHROOT_PATH%/dev/shm %CHROOT_PATH%/dev/dxg 2>/dev/null; mount --rbind /dev %CHROOT_PATH%/dev)"
wsl -u root -- bash -c "mountpoint -q %CHROOT_PATH%/run || mount --rbind /run %CHROOT_PATH%/run"
wsl -u root -- bash -c "mountpoint -q %CHROOT_PATH%/proc || (umount -l %CHROOT_PATH%/proc/sys/fs/binfmt_misc 2>/dev/null; mount --rbind /proc %CHROOT_PATH%/proc)"
wsl -u root -- bash -c "mountpoint -q %CHROOT_PATH%/sys || mount --rbind /sys %CHROOT_PATH%/sys"

:: FIX PTY: mount a fresh devpts inside the chroot
wsl -u root -- bash -c "mkdir -p %CHROOT_PATH%/dev/pts && mountpoint -q %CHROOT_PATH%/dev/pts || mount -t devpts devpts %CHROOT_PATH%/dev/pts -o newinstance,ptmxmode=0666,mode=0620"
wsl -u root -- bash -c "ln -sf /dev/pts/ptmx %CHROOT_PATH%/dev/ptmx 2>/dev/null; true"

:: Shared memory
wsl -u root -- bash -c "mkdir -p %CHROOT_PATH%/dev/shm && mountpoint -q %CHROOT_PATH%/dev/shm || mount -t tmpfs tmpfs %CHROOT_PATH%/dev/shm"

:: TUN adapter for Tailscale
wsl -u root -- bash -c "mkdir -p %CHROOT_PATH%/dev/net && mknod %CHROOT_PATH%/dev/net/tun c 10 200 2>/dev/null; true"

echo [3/5] Binding WSL GPU drivers and NVIDIA devices...
wsl -u root -- bash -c "touch %CHROOT_PATH%/init && mountpoint -q %CHROOT_PATH%/init || mount --bind /init %CHROOT_PATH%/init"
wsl -u root -- bash -c "mkdir -p %CHROOT_PATH%/usr/lib/wsl/lib %CHROOT_PATH%/usr/lib/wsl/drivers"
wsl -u root -- bash -c "mountpoint -q %CHROOT_PATH%/usr/lib/wsl/lib || mount --bind /usr/lib/wsl/lib %CHROOT_PATH%/usr/lib/wsl/lib"
wsl -u root -- bash -c "mountpoint -q %CHROOT_PATH%/usr/lib/wsl/drivers || mount --bind /usr/lib/wsl/drivers %CHROOT_PATH%/usr/lib/wsl/drivers"

:: FIX DXG: mkdir and mount in a single bash call so the directory exists before mounting
wsl -u root -- bash -c "if [ -e /dev/dxg ]; then mkdir -p %CHROOT_PATH%/dev && touch %CHROOT_PATH%/dev/dxg && mountpoint -q %CHROOT_PATH%/dev/dxg || mount --bind /dev/dxg %CHROOT_PATH%/dev/dxg; else echo '[INFO] /dev/dxg not present on host, skipping'; fi"

:: FIX INTEROP: bind binfmt_misc so .exe files work inside the chroot
wsl -u root -- bash -c "mkdir -p %CHROOT_PATH%/proc/sys/fs/binfmt_misc && mountpoint -q %CHROOT_PATH%/proc/sys/fs/binfmt_misc || mount --bind /proc/sys/fs/binfmt_misc %CHROOT_PATH%/proc/sys/fs/binfmt_misc"

:: Bind /mnt/c so Windows paths resolve inside the chroot
wsl -u root -- bash -c "mkdir -p %CHROOT_PATH%/mnt/c && mountpoint -q %CHROOT_PATH%/mnt/c || mount --bind /mnt/c %CHROOT_PATH%/mnt/c"

echo [4/5] Cleaning up scripts and hardening NVIDIA wrapper...
wsl -u root -- bash -c "rm -f %CHROOT_PATH%/etc/profile.d/wsl-gpu.sh"

:: Restore original nvidia-smi if we backed it up previously
wsl -u root -- bash -c "if [ -f %CHROOT_PATH%/usr/bin/nvidia-smi.bak ]; then mv %CHROOT_PATH%/usr/bin/nvidia-smi.bak %CHROOT_PATH%/usr/bin/nvidia-smi; fi"

:: Wrapper calls nvidia-smi.exe via Windows interop (NOT the wsl/lib stub which loops)
wsl -u root -- bash -c "printf '#!/bin/bash\n/mnt/c/Windows/System32/nvidia-smi.exe \"\$@\"\n' > %CHROOT_PATH%/usr/local/bin/nvidia-smi && chmod +x %CHROOT_PATH%/usr/local/bin/nvidia-smi"

:: Prioritize WSL libs for CUDA runtime
wsl -u root -- bash -c "echo '/usr/lib/wsl/lib' > %CHROOT_PATH%/etc/ld.so.conf.d/000-wsl.conf"

:: Fix glibc linker symlink
wsl -u root -- bash -c "mkdir -p %CHROOT_PATH%/lib64 && ln -sf /usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 %CHROOT_PATH%/lib64/ld-linux-x86-64.so.2"

echo [5/5] Creating native Linux startup script...
wsl -u root -- bash -c "echo '#!/bin/bash' > %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'export PATH=/usr/lib/wsl/lib:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'ldconfig' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'rm -rf /home/*/.vscode-server' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'pkill tailscaled 2>/dev/null' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'pkill sshd 2>/dev/null' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'rm -f /var/run/tailscale/tailscaled.pid' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'mkdir -p /run/sshd /var/run/tailscale' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'grep -q \"^PermitTTY\" /etc/ssh/sshd_config && sed -i \"s/^PermitTTY.*/PermitTTY yes/\" /etc/ssh/sshd_config || echo \"PermitTTY yes\" >> /etc/ssh/sshd_config' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'grep -q \"^UsePAM\" /etc/ssh/sshd_config && sed -i \"s/^UsePAM.*/UsePAM yes/\" /etc/ssh/sshd_config || echo \"UsePAM yes\" >> /etc/ssh/sshd_config' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo '/usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 /usr/sbin/tailscaled > /var/log/tailscaled.log 2>&1 &' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'sleep 2' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo '/usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 /usr/bin/tailscale up --ssh=false' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo '/usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 /usr/sbin/sshd' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "echo 'sleep infinity' >> %CHROOT_PATH%/root/boot_services.sh"
wsl -u root -- bash -c "chmod +x %CHROOT_PATH%/root/boot_services.sh"

echo ========================================================
echo CRITICAL: Leave this window OPEN to maintain the chroot!
echo ========================================================
wsl -u root -- bash -c "chroot %CHROOT_PATH% /usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 /bin/bash /root/boot_services.sh"

pause
