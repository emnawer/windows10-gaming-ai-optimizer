# Windows 10 Gaming & AI Optimizer

A lightweight pair of PowerShell scripts to tune Windows 10 for dedicated **gaming and local AI workloads**—and cleanly roll back every change to standard Windows defaults.

## Included Scripts

* **`Optimize-Win10-Gaming-AI.ps1`**
  * Creates a System Restore point (`Pre-Gaming-AI-Optimization`) if System Protection is enabled.
  * Switches to **Ultimate Performance** (if available) or **High Performance** power plan.
  * Sets non-essential background/telemetry services to `Disabled` or `Manual` to reduce idle CPU, RAM, and disk I/O contention.
* **`Restore-Win10-Defaults.ps1`**
  * Switches the power plan back to **Balanced** (`381b4222-f694-41f0-9685-ff5bb260df2e`).
  * Restores modified services back to their standard Windows 10 startup types (`Automatic`, `Manual`, or `Disabled` for `RemoteRegistry`).

## Prerequisites

* Windows 10 (64-bit)
* Administrator privileges

> **Note:** Review the service lists in `Optimize-Win10-Gaming-AI.ps1` before running if you use:
> * **Xbox / PC Game Pass / Bluetooth Xbox controllers:** Comment out `XblAuthManager`, `XblGameSave`, and `XboxNetApiSvc`.
> * **Printers:** `Spooler` and `PrintNotify` are set to `Manual` so they can still start on demand.
> * **Windows Search:** `WSearch` is set to `Disabled`; comment it out if you rely on Start menu file indexing.

## Usage

### 1. Run the Optimizer

Open **PowerShell as Administrator**, navigate to this folder, and run:

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\Optimize-Win10-Gaming-AI.ps1