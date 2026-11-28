# City Overlook Location Helper

Optional Windows helper for [Memedroids – City Overlook on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3844991728). It reads Windows Location Services at sign-in and once per hour. Each run exits after updating the wallpaper's local position file.

## Install

1. Subscribe to the Workshop item. In Wallpaper Engine, right-click the installed wallpaper and select **Open in Explorer**. Copy the path from the Explorer address bar. For this item the path ends in `steamapps\workshop\content\431960\3844991728`.
2. Clone this repository. Run the command below from its folder in Windows PowerShell, with the copied path. The Steam library must be on NTFS to protect the generated file. A private **City Overlook Live** copy in Wallpaper Engine's `myprojects` directory works too.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\City-Overlook-Location.ps1 -Install -ProjectDirectory 'C:\Path\To\steamapps\workshop\content\431960\3844991728'
```

The installer registers the **City Overlook Location Helper** task for your Windows account and runs it once. Leave **Location** blank. **Show diagnostics** reports **Windows helper** when a recent position is in use. Live weather has its own opt-in under **Forecast source**.

Run the same command without `-Install` to refresh once. Replace `-Install` with `-Uninstall` to remove the task and its local data. The helper runs as your signed-in user. The process-scoped `RemoteSigned` setting leaves Windows execution policy settings alone.

## If the wallpaper still shows a time-zone estimate

The helper updates the exact downloaded or private wallpaper folder selected during installation. In Wallpaper Engine, right-click the applied wallpaper and choose **Open in Explorer**. The folder must match the install target. The Workshop editor copy is a separate upload project and its folder is intentionally excluded. A successful run of the task only confirms that the configured copy was updated.

After applying the correct copy, give its location reader up to a minute to reload the file. With **Location** blank, **Show diagnostics** should report **Windows helper**.


## Use without the helper

Leave **Location** blank and turn on **Get current location**. If prompted, allow access in Wallpaper Engine's embedded browser. A successful fix applies to the running wallpaper for that session. Turn the checkbox off and on to request again. You can also enter coordinates manually to override automatic location. With no fix, the sky uses a time-zone estimate and live weather stays off.

## Data and privacy

The helper uses the Windows location API and makes no direct network requests. It saves coordinates rounded to two decimal places and the observation time in `city-overlook-location.local.json` in the local *downloaded* wallpaper folder. The file is readable by your Windows account and SYSTEM. The installer rejects the Workshop editor folder. Never include the generated file in an editor import, source control, or an upload.

If Windows denies access or cannot return a usable position, the helper replaces the file with a status record containing no coordinates. The wallpaper ignores fixes older than two hours. Steam can replace the local download during an update. The next helper run recreates its file.

The JSON uses `schema` 1 with `status` of `available`, `unavailable`, or `denied`. An available fix has numeric `latitude`, `longitude`, and `observedAt` in Unix milliseconds.
