<p align="center"><img src="docs/icon.png" width="128" alt="FCP Archiver icon"></p>

# FCP Archiver

A small Mac app that copies a whole Final Cut Pro library, with all its media, into one folder you can
keep on another drive. It only copies. It never changes or deletes the original.

**Current version: 1.1.** Made by [Magdy Matbooly](https://github.com/magdy111). Needs macOS 26 for the Liquid Glass look (the app also runs in Simple mode on older macOS). Download size about 3 MB.

**What it looks like (1.1).** These are rendered mockups, not screenshots of the running app: English layout shown (in Arabic the sidebar moves to the right). Liquid Glass is the default on macOS 26: a floating glass sidebar, glass cards and system controls. The real app can differ in small details, and on older macOS it uses the Simple look (solid cards).

![FCP Archiver 1.1 mockup, light](docs/ui-mockup-light.png)
![FCP Archiver 1.1 mockup, dark](docs/ui-mockup-dark.png)

**Easiest install:** open the latest Release on GitHub (Releases page of this repo), download
`FCP-Archiver-<version>.dmg` (the ready app, built automatically by GitHub), open it and drag `FCP Archiver` onto the Applications folder in that window. First launch: right click the app, choose Open, then Open again.
Later versions install over the old one from inside the app (see "Updates" below).

**Build it yourself:** the rest of this README is written for a first time Xcode user. Read section 1,
then follow the steps in order. There is also `STEPS.txt`, a one page version of the same steps in
English and Arabic.

---

## 1. What you need

- A Mac with macOS 13 (Ventura) or newer. Your macOS Tahoe is fine.
- Xcode installed from the App Store. Nothing else. No extra downloads.
- About 2 minutes for the first build.

## 2. Build the app (once)

1. Double click the zip to unzip it. You get a folder called `FCP-Archiver`.
2. Open Xcode one time. Wait until it finishes "Installing components".
   If a window asks you to accept a licence or install extra tools, accept it.
3. Open Terminal (press Cmd+Space, type `Terminal`, press Return).
4. Type `cd` then one space, then drag the `FCP-Archiver` folder from Finder into the Terminal
   window. Press Return. (This just moves Terminal into that folder.)
5. Type this and press Return:

   ```
   bash build.sh
   ```

6. Wait. The first build takes a minute or two. You will see `== 2/7 Compiling`, then more lines.
7. When it ends you will see `== 6/7 Finished` and a Finder window opens showing
   `FCP-Archiver.dmg` on your Desktop.

If you see red error text instead, go to section 7 and send me the last 20 lines.

## 3. Install the app

1. Double click `FCP-Archiver.dmg` on your Desktop.
2. A window opens with `FCP Archiver` on the left and an `Applications` folder on the right.
3. Drag `FCP Archiver` onto `Applications`.
4. Eject the DMG: click the small eject arrow next to its name in the Finder sidebar.
5. Open your Applications folder and double click `FCP Archiver`.

The first time, macOS may say it cannot check the app for malware, because the app is signed locally
and not by Apple. Close that message, then **right click the app and choose Open**, then click Open
again. After that it opens normally.

## 4. Use it

1. The window opens. Drag your Final Cut library (the `.fcpbundle` file) onto the big dashed box,
   or click the box and pick it.
2. Under **Save to**, click **Choose…** and pick the folder or drive where the archive should go.
   Pick an external drive, not the same drive as the library, when you can.
3. Type a note if you want one (for example: `final cut before the last edit`).
4. Click **Check first**. In a few seconds you get the size, the free space on the destination, how
   many files, how many linked media files will be copied inside, and any missing media.
   Nothing is copied at this step.
5. If the check looks good, click **Start copy**. A progress bar runs while it copies, then verifies.
6. At the end the card says **Archive finished**. Use **Report** to read the details and
   **Show in Finder** to open the new folder.

The window has three tabs at the top: **Archive** (the steps above), **Unpack** (restore a packed
`.dmg` archive into a new folder) and **Recent archives**. The gear button (top right) opens the settings: language (EN/AR), appearance (Auto/Light/Dark),
save location, and what to include. `Cmd+,` opens the same settings.

The About page (the info row in the sidebar, or app menu > About FCP Archiver) has three sections:
the app (version, What's new, and a Report a problem button that opens a ready report draft with the
recent error log - the full log is copied so you can paste it, you press send), the developer, and the
licenses (the bundled font and its license). The report draft opens an issue on the project's GitHub page. The usage terms line is a draft marked as such inside the app; confirm or
change it and I will update it.

### Updates and changelog

Settings has an **Updates** card. The app also checks by itself at launch and about once a day, with a
very small request (a switch in the card turns this off). **Check** asks the public GitHub repo
manually. No token or setup is needed. When a newer version exists a red dot shows on the Settings button in the
sidebar, and the card shows the version, the download size and a What's new button first. With "Download
updates automatically" on (the default) the zip downloads by itself; a downloaded update then waits for
**Install now** and never installs on its own, unless "Install automatically after download" is on (the
default is off). The new version installs over the old one. The
**Changelog** sits in the same card (collapsed until you tap it; last two versions, then
"Show all versions"), in the app language, grouped New, Improved, Fixed, each line tagged App,
Extension or System.

### Final Cut panel

The app includes a Final Cut Pro extension panel (Window > Extensions in Final Cut). It shows the
archive progress and follows the app language. Version 0.6 makes the panel richer: a status chip, a
bigger drop zone, Archive, Unpack and Cancel buttons, and recent archives with sizes and Open buttons.
Known issue under investigation: on one Hackintosh
the panel opens blank. Version 0.5 changes the panel's Info.plist to the keys Apple documents for
workflow extensions; this is untested on a Mac. To check the panel, turn on the **UI recorder** in
Settings > Diagnostics, open the panel in Final Cut, stop the recorder and copy or save the text: it
lists whether the panel is registered and running and its lines from the macOS log. Or in Terminal:
`log show --last 3m --info --debug --predicate 'process == "ProjectArchiverPanel" AND eventMessage CONTAINS "panel"' | tail -n 40`.

### Performance and graphics, UI recorder

Settings > Performance and graphics is one choice: **Liquid Glass** (default on macOS 26: system
sidebar, toolbar-style header, glass cards and system controls, with their animations) or **Simple**
(default on older macOS: solid cards, our own buttons and switches, only a short fade). If anything is
slow or blank, choose Simple. Every card and frame uses the same Liquid Glass as the sidebar,
one material at one level. The Finder icon of a packed .dmg can be chosen in Settings (a fixed icon, a project frame,
or a frame with the archive name and date). The font is always the system font and the accent is always Final Cut purple.

The **UI recorder** (Settings > Diagnostics) is off by default and off again every time the app starts.
Start it, reproduce the problem, stop it, then Copy or Save file. It records setting changes (old to
new), tab switches, sheets, window and appearance changes, problems with short codes, and main-thread
stalls, plus a start and stop snapshot of all settings. No file names, library names or full paths.
Nothing is sent anywhere.

Every setting in the Settings window has a small grey line under it explaining what it does,
in the app language.

Settings you can turn on:

- **Custom fonts** - copies `~/Library/Fonts` into the archive. On by default.
- **Motion templates** - copies `~/Movies/Motion Templates` (including paid packs). On by default.
- **Only templates the project uses** - copies just the Motion templates (titles, transitions, effects)
  that the library refers to, instead of the whole folder. On by default. If nothing can be detected it
  copies everything, and `manifest.txt` says so. Built-in Final Cut items are never copied (they ship with Final Cut).
  Plug-ins (FxPlug) cannot be copied; `manifest.txt` lists the ones the project uses so you can install them again.
- **Log** button - shows the last lines of the log with your home folder hidden. "Send error log" opens a ready issue draft on the project's GitHub page with the same log.
  Nothing is sent by the app.
- **Deep check** - also compares file contents, not only sizes. Slower. Off by default.
- **Encrypt the archive** - makes one encrypted `.dmg` instead of a folder. You type a password in
  the main window. Off by default.
- **Open in Final Cut when finished** - off by default, on purpose. Opening an archive in Final Cut
  can make Final Cut write to it, so only turn this on when you really want it.

## 5. What is inside the archive

A folder named `LibraryName_2026-12-01_143012`:

```
Library/            the library itself, with linked media copied inside it as real files
Fonts/              your custom fonts
Motion Templates/   your Motion templates
Documents/          manifest.txt, ARCHIVE_NOTES.txt (video name, date, Final Cut version), report.txt, HOW_TO_RESTORE.txt (English and Arabic), thumbnail.png
```

`Render Files`, `Transcoded Media` and `Analysis Files` are left out on purpose. Final Cut rebuilds
them, and they are usually the biggest part of a library.

`Documents/HOW_TO_RESTORE.txt` is the step by step for putting the archive back on a Mac.

## 6. Safety

- The app only reads the original library. It never moves, renames, changes or deletes anything there.
- It refuses to save inside the library itself.
- It checks free space before copying and refuses when there is not enough.
- It compares sizes after copying (and contents, if deep check is on) and warns you if anything differs.
- Nothing is downloaded, and the app does not use the internet.
- The only extra commands it runs are the ones macOS already has: `bash`, `rsync`, `find`, `stat`,
  `df`, `du`, and `hdiutil` when you turn on encryption.

## 7. If something goes wrong

Read the last red lines in Terminal. The fix is usually one of these.

**`swift: command not found`**
Xcode is installed but not set up yet. Open Xcode once and let it finish. If it still fails, in
Terminal run this once (only needed in this case, and only if Xcode is in `/Applications`):

```
sudo xcode-select -s /Applications/Xcode.app
```

**`xcodebuild requires Xcode, but active developer directory ... is a command line tools instance`**
Only the Command Line Tools are selected. If Xcode is in `/Applications`, run the line above once
and try again. Without full Xcode, "Build and Install.command" offers to build the app alone (the
Final Cut panel is the only part that needs Xcode), or run `bash build.sh --install` yourself.

**`You have not agreed to the Xcode license`**
Open Xcode and accept the licence in its first window, then run `bash build.sh` again.

**`error: unable to find utility "swiftc"`**
Same as above: Xcode has not finished installing. Open Xcode and wait for it to say ready.

**A red compile error inside a `.swift` file**
Copy the last 20 lines of the Terminal text and send them to me. This project was written without a
Mac to compile on, so a small fix may be needed.

**The app opens but the window is empty or it closes at once**
In Terminal run the app by hand and send me the output:

```
"$(pwd)/build/FCP Archiver.app/Contents/MacOS/ProjectArchiver"
```

**"FCP Archiver is damaged" or it will not open**
Right click the app, choose Open, then Open again. Do not remove anything from the app or change
security settings.

## 8. Limits, honestly

- This project was written on a Linux machine. GitHub builds it on a macOS machine for every release,
  but it has **not** been run or tested by me on a real Mac, and it has not been tried on a real Final
  Cut library by me. Problems are possible. Send me the Report and I will fix it.
- The copy engine itself was tested, but on a made-up library on Linux, not on Final Cut on macOS.
- Whole library only, not one project inside it.
- Paid plug-ins (FxPlug) are listed in `manifest.txt` but not copied. Install them again on a new Mac.
- Encryption uses `hdiutil`, which only exists on macOS. It has not been tested here.
- The archive is about the size of the media in the library, plus fonts and templates. The check
  shows the real number before anything is copied.
- From 0.5 the app uses the system font. The Playpen Sans Arabic font file (SIL Open Font License) is
  still inside the app's Resources folder with its licence text, but the app no longer shows it.

---

## عربي (مختصر)

يُنسخ التطبيق مكتبة Final Cut كاملة مع وسائطها في مجلد واحد تحفظه في أي مكان. ينسخ فقط،
ولا يغيّر الأصل ولا يحذفه أبداً.

**البناء مرة واحدة:**
1. فُكّ ضغط الملف، وستجد مجلداً اسمه `FCP-Archiver`.
2. افتح Xcode مرة واحدة وانتظر حتى ينتهي التحميل، ووافق على الرخصة إن طُلب منك ذلك.
3. افتح Terminal، واكتب `cd` واترك مسافة، ثم اسحب مجلد `FCP-Archiver` من Finder إلى نافذة
   Terminal، ثم اضغط Return.
4. اكتب `bash build.sh` واضغط Return. انتظر دقيقة أو دقيقتين.
5. في النهاية ستجد ملف `FCP-Archiver.dmg` على سطح المكتب.

**التثبيت:** افتح ملف DMG، واسحب `FCP Archiver` إلى مجلد Applications.
عند أول تشغيل، إن قال النظام إنه لا يستطيع فتح التطبيق، فانقر بالزر الأيمن على التطبيق واختر Open.

**الاستخدام:** اسحب ملف المكتبة `.fcpbundle` إلى المربع المنقّط، واختر مكان الحفظ، واكتب ملاحظة إن شئت،
ثم اضغط **افحص أولاً** لترى الحجم والمساحة والوسائط الناقصة، ثم **ابدأ النسخ**.

**الأمان:** يقرأ الأصل فقط. لا ينقل ولا يغيّر ولا يحذف. يتأكد من المساحة قبل النسخ، ويقارن
أحجام الملفات بعد النسخ.

**ملاحظة مهمة:** لم يُجرَّب هذا المشروع على جهاز Mac حقيقي ولا على مكتبة Final Cut حقيقية. إذا ظهر خطأ
أحمر في Terminal فأرسل لي آخر 20 سطراً وسأصلحه.

## Pack into one file (.dmg) and Unpack
- Settings has "Pack into one file (.dmg)". It makes an uncompressed read-only .dmg (video barely compresses), verifies it, and only then removes the plain archive folder it just made. Your originals are never touched.
- The Unpack card restores a packed archive into a new folder (read-only mount, copy out, detach). Optional password for encrypted images.
- Nothing here is tested on macOS. Compile errors or hdiutil differences are possible.

## Language
The app language setting (EN/AR) switches the whole UI and the report/log shown in the app. The archive files (manifest, HOW_TO_RESTORE) are not switched.

The Changelog (inside the Updates card in Settings, collapsed until tapped) lists version history in the app language, grouped into New, Improved and Fixed, with each line tagged App, Extension (the Final Cut panel) or System (the engine and install scripts).

## Changelog

Labels: 🟢 New, 🔵 Improved, 🟠 Fixed. Tags: 🟣 App, 🔷 Extension (the Final Cut panel), 🟡 System.

### 1.1
🟢 New:
- 🟡 (System) The download is now also a DMG that installs the app: open `FCP-Archiver-1.1.dmg` and drag FCP Archiver onto the Applications folder in that window. The zip stays for in-app updates.
- 🔷 (Extension) A richer Final Cut panel: header with the app icon and a status chip (Ready or Archiving), a bigger drop zone, glass-style cards, and Last archives as rows with an icon, date and Open button.
- 🔷 (Extension) Two buttons on the panel, Archive library and Unpack DMG. They open the app and its file chooser.
- 🔷 (Extension) A Cancel button on the panel: it stops a running copy or unpack. Files already copied stay in place.
- 🟣 (App) Name your archive before archiving: the name becomes the folder and the .dmg file name. Empty keeps the library name.
- 🟣 (App) A packed .dmg now gets its own Finder icon: a frame from the project (the poster frame, or the first clip) with the archive name and date. The library is only read.
- 🟣 (App) What's new button in the update card: see the new features before you update.
- 🟣 (App) Choose the icon of a packed .dmg: a fixed icon, a project frame, or a frame with the name and date.
- 🟣 (App) About is now its own page in the sidebar, with three sections: the app, the developer and licenses.
🔵 Improved:
- 🟣 (App) Every card and frame uses the same Liquid Glass as the sidebar: one material at one level across the whole window. On macOS 26 this is the system glass; on older macOS a plain frosted material.
- 🔷 (Extension) The panel progress bar is bigger and shows the percent and the time left.
- 🔷 (Extension) Each archive in the panel shows its size next to the date, and a folder button shows it in Finder. The app still posts a notification when archiving finishes.
- 🟣 (App) The archive options (fonts, templates, deep check, pack into .dmg, encrypt) moved from Settings to the Archive tab, so you can change them before each archive.
- 🟣 (App) A clearer progress view in the app: percent, files done, time left and the current step (pre-check, copying, fonts and templates, verifying, report).
- 🟣 (App) All Arabic text in the app, the Final Cut panel, notifications, the changelog, the README and the engine messages is now in Modern Standard Arabic.
- 🟣 (App) New switch animation: the knob springs with a small bounce, and on macOS 26 in Liquid Glass mode it widens and turns into a glass knob while you press it. Older macOS and Simple mode get a plain spring slide.
- 🟣 (App) Faster window: the progress card redraws on its own, so the rest of the window stays still during an archive. The log is read only when it changes, the system-mode check runs less often, and the Final Cut panel skips refreshes while nothing changed or while it is hidden.
- 🟣 (App) Smooth changes: switching the language or the light and dark mode now fades instead of jumping.
- 🟣 (App) Updates no longer install right after they download: a downloaded update waits for Install now. Two new options in Settings: download automatically (on) and install automatically (off).
- 🟣 (App) The app now checks for updates by itself, at launch and at most once a day, with a very small request. A red dot on Settings shows when an update is available. A switch in Settings turns it off.
- 🟡 (System) Faster start for the archive: the used-template scan done by the pre-archive check is reused when the library databases have not changed.
- 🟡 (System) The engine prints how long each step took (pre-check, copy, fonts and templates, verify, report, pack) at the end of the log.
- 🟡 (System) Faster verify: file sizes are compared in one pass instead of one process per file, and Deep check hashes several files at once. The result is the same.
- 🟡 (System) Faster start: the template databases are read once per scan instead of twice.
🟠 Fixed:
- 🔷 (Extension) Removed the leftover test line from the panel (it still said v0.4.4).

### 1.0.1
🟢 New:
- 🟣 (App) A card in Settings for builders: get Apple's Workflow Extension SDK (needed only to build the panel from source), with steps and an install button.

### 1.0
🟢 New:
- 🟣 (App) Liquid Glass look on macOS 26 as the default, built like Apple's apps: floating glass sidebar, glass cards and system controls with their own animations. Simple mode keeps the solid paper look.
- 🟣 (App) UI recorder in Diagnostics: start and stop, then copy or save a log of setting changes (old to new), tab switches, sheets, window changes, problems with short codes and slow moments. Off by default; nothing is sent automatically.
- 🟣 (App) The recorder lists what changed and what stayed the same (language, appearance, graphics mode and the other settings), with a snapshot at start and at stop.
- 🔷 (Extension) The recorder also tracks the Final Cut panel: whether it is registered and running, and its lines from the macOS log.
🔵 Improved:
- 🟣 (App) Performance and graphics is one choice, Liquid Glass or Simple, instead of three switches. Liquid Glass is the default on macOS 26, Simple on older versions.
- 🟣 (App) The app always uses the system font. The font choice was removed.
- 🟣 (App) The accent color is always Final Cut purple. The color choice was removed.
- 🟣 (App) The Settings button at the top of the window was removed. Settings is in the sidebar.
- 🟣 (App) The changelog uses colors: New, Improved and Fixed each have their own color, and so do the App, Extension and System tags.
🟠 Fixed:
- 🔷 (Extension) The Final Cut panel stayed gray because Final Cut did not take our class as the panel. The panel's Info.plist now uses the keys Apple documents for workflow extensions. Not tested on a Mac yet.
- 🟣 (App) In Settings, the switches, choices and buttons now sit at the far edge of each row, lined up.

### 0.4.4
New:
- (App) The tabs are now a sidebar with icons (right side in Arabic), with Settings at the bottom.
- (App) Liquid Glass look for macOS 26, off by default. It is a switch in Settings and falls back to the normal look. Needs a build made with the Xcode 26 SDK.
- (App) Smooth, clear motion between tabs, screens, switches and light/dark changes. Simple graphics reduces it to a short fade.
- (App) A Diagnostics sheet in Settings: checks, remove and re-add the Final Cut panel, and a copyable report. Nothing is sent automatically.
- (App) Choose the app font or the system font, and blue or Final Cut purple, in Settings.
- (App) Performance and graphics switches in Settings: System controls, Simple graphics (default on) and Liquid Glass.
Improved:
- (App) New button look (thin edge, radius 10). The background is the paper grid only, with no colored blur.
- (App) Lighter and quicker: the window no longer redraws every moment while copying, and each window is redrawn as soon as it opens instead of waiting for a click.
Fixed:
- (Extension) Final Cut could not find the panel (gray, Reopen extension); the panel class name now matches what Final Cut looks up. The panel logs a startup line too.
- (App) Auto appearance now switches the whole window the moment macOS changes between light and dark, without touching the window.

### 0.4.3
Improved:
- (App) Unpack has its own tab now: Archive, Unpack and Recent archives sit side by side at the top.
- (App) The Settings sheet now opens and closes with a smooth, light animation.
- (Extension) The Final Cut panel now logs what it does (view in Console, search for panel) and shows a small PANEL OK marker, to help track down the blank panel.
- (App) The changelog now lives inside the Updates card in Settings (collapsed until you tap it), and the Changelog button is gone from the About window.
Fixed:
- (App) Auto appearance now follows the system mode: switching macOS between light and dark updates the app right away.
- (App) Changing the app language is now passed to the Final Cut panel right away.
- (Extension) The panel text now follows the app language live, with no need to reopen it.

### 0.4.2
Improved:
- (App) Settings: About is now a small icon at the top of the window, Updates has its own card in Settings.
Fixed:
- (App) Fixed the updater so it downloads the built app from a release, not the source zip.

### 0.4.1
Fixed:
- (System) Fixed the Xcode project and a compile error so the scripted build, and GitHub's automatic build, work.
- (App) Fixed the size estimate in the plan: it now counts the files that will actually be copied, so it cannot show a negative number when the library shares files between folders.

### 0.4
New:
- (App) Updates from inside the app: check for new versions and see the number, size and what's new before any download.
- (App) A What's New screen appears once after each update, grouped by app, panel and system.
- (App) Update checks run from inside the app, straight from the GitHub repo, no setup needed.
### 0.3
Improved:
- (App) Settings now open inside the app window as a tidy sheet: solid cards and clear switches that always render.
- (App) The changelog is grouped into New, Improved and Fixed, and every line shows if it touches the app, the extension or the system.
- (Extension) When the app opens and the Final Cut panel is missing, it offers to add it, and you can skip.
Fixed:
- (Extension) The Final Cut panel is now built with plain AppKit instead of SwiftUI, so it renders on every Mac.
- (App) The check card now shows a clear summary in your language instead of raw engine codes.
- (App) Status and result lines now follow the app language, even if you switch it after a run.
- (App) Switching between light, dark and system appearance applies right away.

### 0.2
New:
- (App) New glass icon in green, with the Dock icon following light or dark.
- (App) Pack into one file (.dmg), and an Unpack card to restore into a new folder.
- (App) Settings popover, with the Done button pinned while settings scroll.
- (App) Log view with a Send error log button. It opens a ready issue draft on GitHub and you press submit yourself.
- (App) New Changelog button.
- (App) Drop a packed .dmg on the window or the Dock icon: it unpacks and opens the library in Final Cut. A switch in Settings turns auto-open off.
- (Extension) Final Cut panel (Window > Extensions): drag a packed .dmg in and it is unpacked and opened for you. Needs the Xcode setup guide.
- (Extension) First launch offers to add the Final Cut panel, and Settings can redo it.
- (App) Before copying, the app checks that all media is there and warns about missing files.
- (App) Shows the archive size and free space before you start.
- (System) Each archive has a notes file with the video name, date and Final Cut version.
- (App) Drop a library and it starts archiving with your last settings (turn on in Settings).
- (App) A macOS notification when archiving or unpacking finishes.
- (App) Menu bar item: status of the running archive, and the last archive with one-click open.
- (App) When unpacking, you choose which installed Final Cut Pro opens the library, and the app warns if it is older than the one the archive was made with.
- (App) A Recent archives tab: name, date, size, Final Cut version, check result, Show in Finder and Open.
- (System) If a copy is interrupted (drive unplugged, disk full), you can resume it and only the missing files are copied; everything is checked again at the end.
- (Extension) The Final Cut panel: your last 3 archives with one-click Open, drop a library on the panel to archive it, a small progress bar with the time left, and a reminder when no archive was made for a while.
- (App) An About page with the version, the changelog, and a Report a problem button that opens a ready report draft with the recent error log (the full log is copied too), you press send yourself. The Log view has the same button.
Improved:
- (System) Only the templates and plug-ins the project uses are listed in the manifest.
- (App) The app language setting now switches the whole UI and the report shown in the app.
- (App) Look refined: closer to macOS, with paper cards, a faint grid and handwritten headings.
- (App) Frosted glass cards: the grid and colour behind them are softly blurred.
- (System) After copying, every file size is checked against the original and the result is shown.
- (App) The progress bar shows the estimated time remaining.
- (App) Every setting has a short grey line under it explaining what it does.

### 0.1
New:
- (App) First version: archives a whole Final Cut library with all its media, copy-only. Originals are never changed.
- (System) Linked media is copied into the archive. Render, Transcoded and Analysis files are skipped to save space.
- (App) English and Arabic with RTL, light and dark modes.

## Icon
The icon is the green glass timeline with a pill download button. While the app runs, the Dock icon follows the Appearance setting (System, Light or Dark). In Finder and Applications the icon stays the light one. macOS cannot switch a normal app's Finder icon automatically with a free Xcode build. Not tested on macOS.

## Drop a packed .dmg (new in 0.2)
Drag a packed .dmg onto the app window or its Dock icon. It unpacks into "Save to" and opens the library in Final Cut Pro. A Settings switch turns the auto-open off. An encrypted image needs its password typed in the Unpack card first. Final Cut may ask its own questions when it opens the library.

## Final Cut panel (optional)
Extension/SETUP.txt explains how to add the Final Cut Workflow Extension (Window > Extensions) with Xcode, and a plain-text fallback. The app does the work. Not tested on macOS.
What the panel does:
- Drop a packed .dmg on it and the app unpacks it, as before.
- Drop a Final Cut library (.fcpbundle) on it and the app starts archiving it.
- Shows a small progress bar with the time left while an archive runs (it reads the app's status file).
- Lists your last 3 archives with an Open button that opens them in Final Cut through the app.
- Reminds you when the newest archive is 14 days old or more, or when no archive was made yet.
Honest limit: Final Cut does not tell the panel which library is open, so to archive the library you are
working on, drag its .fcpbundle from Finder onto the panel. The reminder and the recent list read the
app's own archive history, not the open library.

## One package: app + Final Cut panel (new in 0.2)
ProjectArchiver.xcodeproj has both targets, with the panel already embedded in the app. Two ways to build:
1. Open ProjectArchiver.xcodeproj in Xcode and press Build (Cmd+B), or
2. Run `bash build_with_panel.sh` in Terminal. It builds, then asks before copying the app to /Applications.
The project signs with "Sign to Run Locally" (no Apple ID needed). If Final Cut does not list the panel, set your Personal Team on both targets (Signing & Capabilities) and build again.
On first launch the app offers "Add the extension". Settings has the same button to redo it. Then restart Final Cut and open Window > Extensions.
If the build fails with  Undefined symbols ... "_ProExtensionMain",  the Workflow Extension SDK is not
installed: the panel links Apple's libProExtension from /Library/Developer/SDKs/WorkflowExtensionSDK.sdk
(Extension/SETUP.txt, Part A, step 2). "Build and Install.command" checks for it and offers to build the
app alone. The older build.sh still builds
the app alone, without the panel. Not tested on macOS: the project file was generated without Xcode, so Xcode may complain. Extension/SETUP.txt has the manual steps as a fallback.

## Upgrading
A new version installs over the old one. The name (FCP Archiver.app) and bundle ID (local.projectarchiver) never change, so macOS treats it as an upgrade and your settings stay. `build.sh --install` and `build_with_panel.sh` use Packaging/install_app.sh: it asks you to quit the app first, moves the old copy to the Trash, and copies the new one in. Dragging the new app over the old one in Applications and choosing Replace does the same. After an upgrade, press "Add it again" in Settings if Final Cut stops showing the panel.

## Before you copy (0.2)
When a library and a Save to folder are chosen, the app runs a read-only check (the same as Check first, nothing is copied). The "Before you copy" card shows the expected archive size, the free space, and any missing media files (first 10 names). If media is missing, Start copy asks "Copy anyway?". If space is not enough it says so in red. Each archive also gets Documents/ARCHIVE_NOTES.txt with the video name, date, Final Cut version and your note. Not tested on macOS, so compile errors are possible.

## Easiest way: double-click "Build and Install.command" (0.2)
In the package folder, double-click `Build and Install.command` (if macOS blocks it, right-click it, choose Open). A Terminal window walks through 4 steps: check Xcode, build (nothing is copied), ask before copying the app over the old version in /Applications (the old one goes to the Trash, settings stay), then ask before registering the Final Cut panel. It prints clear messages, and the build log is saved as build-log.txt. If the file does not run on double-click, run `bash "Build and Install.command"`. Not tested on macOS, so compile errors are possible.

## Opening an unpacked library in the right Final Cut (0.2)
After unpacking, the app reads the Final Cut Pro version from Documents/ARCHIVE_NOTES.txt (or manifest.txt) and compares it with the Final Cut apps installed in Applications. The "Open with" picker in the unpack card (and in the Final Cut panel) lets you choose one; Automatic uses Final Cut Pro, or the newest installed. Same or newer version: it opens directly. Older: it warns that a library saved by a newer Final Cut cannot be opened by an older one, and offers a newer installed version, or "Open anyway". If none is new enough it explains File > Export XML from a newer Final Cut. No Final Cut found: it says so and where the library is. The app does not convert libraries and never edits them; opening a library in Final Cut itself can update that copy to the Final Cut version, and that cannot be undone.

## Resume an interrupted archive (0.2)
If a copy stops (drive unplugged, disk full), the script keeps the partial archive folder and exits with a message. The app then shows "An archive was interrupted" with Resume. Resume reuses the same folder: rsync skips files already copied (same size and date), copies the rest, and the normal size check at the end covers every file. Leftover temp files of the file that was being copied are cleaned inside the archive folder only. The original library is never touched. "Forget it" only removes the reminder, it does not delete the partial folder. Not tested on macOS.

## License
MIT - see [LICENSE](LICENSE). The bundled Playpen Sans Arabic font keeps its own license
(SIL OFL 1.1, the full text is in Resources/OFL-PlaypenSansArabic.txt).
