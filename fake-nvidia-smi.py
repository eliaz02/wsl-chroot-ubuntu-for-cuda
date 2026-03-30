#!/usr/bin/env python3
import sys
try:
    import pynvml
except ImportError:
    print("Error: pynvml is not installed. Please try: pip install pynvml")
    sys.exit(1)

def print_fake_nvidia_smi():
    try:
        pynvml.nvmlInit()
    except pynvml.NVMLError as err:
        print(f"Failed to initialize NVML: {err}")
        print("Make sure the NVIDIA drivers are functioning and you have access to /dev/dxg.")
        sys.exit(1)

    driver_version = pynvml.nvmlSystemGetDriverVersion()
    try:
        cuda_version = pynvml.nvmlSystemGetCudaDriverVersion()
        cuda_version_str = f"{cuda_version // 1000}.{(cuda_version % 1000) // 10}"
    except Exception:
        cuda_version_str = "N/A"

    device_count = pynvml.nvmlDeviceGetCount()

    print("+-----------------------------------------------------------------------------------------+")
    print(f"| NVIDIA-SMI (Fake/WSL)   Driver Version: {driver_version:<15}  CUDA Version: {cuda_version_str:<10} |")
    print("|-----------------------------------------+------------------------+----------------------+")
    print("| GPU  Name                 Persistence-M | Bus-Id        Disp.A | Volatile Uncorr. ECC |")
    print("| Fan  Temp   Perf          Pwr:Usage/Cap |           Memory-Usage | GPU-Util  Compute M. |")
    print("|                                         |                        |               MIG M. |")
    print("|=========================================+========================+======================|")

    for i in range(device_count):
        handle = pynvml.nvmlDeviceGetHandleByIndex(i)
        
        name = pynvml.nvmlDeviceGetName(handle)
        if isinstance(name, bytes):
            name = name.decode('utf-8')
            
        mem_info = pynvml.nvmlDeviceGetMemoryInfo(handle)
        mem_used = mem_info.used // (1024 ** 2)
        mem_total = mem_info.total // (1024 ** 2)
        
        try:
            util = pynvml.nvmlDeviceGetUtilizationRates(handle)
            gpu_util = f"{util.gpu}%"
        except:
            gpu_util = "N/A"
            
        try:
            temp = pynvml.nvmlDeviceGetTemperature(handle, pynvml.NVML_TEMPERATURE_GPU)
            temp_str = f"{temp}C"
        except:
            temp_str = "N/A"
            
        try:
            power = pynvml.nvmlDeviceGetPowerUsage(handle) // 1000
            power_str = f"{power}W"
        except:
            power_str = "N/A"
            
        print(f"|   {i}  {name[:20]:<20}       Off | 00000000:00:00.0 Off |                  N/A |")
        print(f"| N/A   {temp_str:<4}    P8            {power_str:>4} /  N/A |   {mem_used:>5}MiB / {mem_total:>5}MiB |    {gpu_util:>5}      Default |")
        print("|                                         |                        |                  N/A |")

    print("+-----------------------------------------------------------------------------------------+")
    print("")
    print("+-----------------------------------------------------------------------------------------+")
    print("| Processes:                                                                              |")
    print("|  GPU   GI   CI        PID   Type   Process name                              GPU Memory |")
    print("|        ID   ID                                                               Usage      |")
    print("|=========================================================================================|")
    
    processes = []
    for i in range(device_count):
        handle = pynvml.nvmlDeviceGetHandleByIndex(i)
        try:
            procs = pynvml.nvmlDeviceGetComputeRunningProcesses(handle)
            for p in procs:
                processes.append((i, p))
        except pynvml.NVMLError:
            pass
            
    if not processes:
        print("|  No running processes found                                                             |")
    else:
        for gpu_id, p in processes:
            mem_used = f"{p.usedGpuMemory // (1024**2)}MiB" if p.usedGpuMemory else "N/A"
            print(f"|    {gpu_id}   N/A  N/A     {p.pid:>6}      C   Unknown                                {mem_used:>8} |")
            
    print("+-----------------------------------------------------------------------------------------+")
    pynvml.nvmlShutdown()

if __name__ == '__main__':
    print_fake_nvidia_smi()
