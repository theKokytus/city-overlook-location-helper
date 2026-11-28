# City Overlook Location Helper

Optional Windows helper for [Memedroids – City Overlook on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3844991728). It reads Windows Location Services at sign-in and once per hour. Each run exits after updating the wallpaper's local position file.

## Install for the Steam Workshop wallpaper

1. Subscribe to [Memedroids – City Overlook](https://steamcommunity.com/sharedfiles/filedetails/?id=3844991728) and let Steam download version 4 or later. Use Windows 10 or 11, enable Windows Location Services, and install the wallpaper in an NTFS Steam library.
2. Clone this repository and install the helper from its folder.

```powershell
git clone https://github.com/theKokytus/city-overlook-location-helper.git
cd city-overlook-location-helper
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\City-Overlook-Location.ps1 -Install
```

The installer searches Steam’s main and additional libraries for the subscribed wallpaper. It registers **City Overlook Location Helper** for your Windows account and runs it once. It then refreshes at sign-in and on the hour. Leave **Location** blank in Wallpaper Engine. **Show diagnostics** reports **Windows helper** when a recent position is in use. Live weather has its own opt-in under **Forecast source**.

If you prefer to download the script from GitHub, save and review it before running the same PowerShell command from its folder. Windows may mark the downloaded script as coming from the internet. If you trust the reviewed file, use **Properties → Unblock** on that file only. The command uses process-scoped **RemoteSigned**.

### Choose a different Steam library

If more than one subscription copy is installed, or Steam discovery misses your library, right-click the applied wallpaper in Wallpaper Engine and choose **Open in Explorer**. Pass that folder with `-ProjectDirectory`. The Workshop copy’s path ends in `steamapps\workshop\content\431960\3844991728`. The explicit path also supports the private **City Overlook Live** developer copy. The Workshop editor folder is excluded.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\City-Overlook-Location.ps1 -Install -ProjectDirectory 'D:\SteamLibrary\steamapps\workshop\content\431960\3844991728'
```

The installer builds a small Windows launcher locally. Scheduled runs use it to start the helper without creating a console window. To update an existing installation, run the install command again for the same wallpaper folder.

### Refresh or uninstall

To refresh once without registering a task, omit `-Install`. To remove the installed task and its location file, run the command below. It uses the folder configured at installation, even if you have since unsubscribed.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\City-Overlook-Location.ps1 -Uninstall
```

## If the wallpaper still shows a time-zone estimate

The helper updates the exact downloaded or private wallpaper folder selected during installation. In Wallpaper Engine, right-click the applied wallpaper and choose **Open in Explorer**. The folder must match the install target. The Workshop editor copy is a separate upload project and its folder is intentionally excluded. A successful run of the task only confirms that the configured copy was updated.

After applying the correct copy, give its location reader up to a minute to reload the file. With **Location** blank, **Show diagnostics** should report **Windows helper**.


## Use without the helper

Leave **Location** blank and turn on **Get current location**. If prompted, allow access in Wallpaper Engine's embedded browser. A successful fix applies to the running wallpaper for that session. Turn the checkbox off and on to request again. You can also enter coordinates manually to override automatic location. With no fix, the sky uses a time-zone estimate and live weather stays off.

## Data and privacy

The helper uses the Windows location API and makes no direct network requests. It saves coordinates rounded to two decimal places and the observation time in `city-overlook-location.local.json` in the local *downloaded* wallpaper folder. The file is readable by your Windows account and SYSTEM. The installer rejects the Workshop editor folder. Never include the generated file in an editor import, source control, or an upload.

If Windows denies access or cannot return a usable position, the helper replaces the file with a status record containing no coordinates. The wallpaper ignores fixes older than two hours. Steam can replace the local download during an update. The next helper run recreates its file.

The JSON uses `schema` 1 with `status` of `available`, `unavailable`, or `denied`. An available fix has numeric `latitude`, `longitude`, and `observedAt` in Unix milliseconds.
