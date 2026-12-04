# Vehicle Log

An iPhone app that logs your drives automatically (a bit like Life360), works out which
vehicle you were in, sorts each trip into a category for you, and turns it all into a
mileage log you can export as a **PDF report** or **CSV spreadsheet** for expenses and taxes.

Built with SwiftUI and SwiftData. Needs **iOS 17 or later** and **Xcode 16 or later**.

---

## What it does

| | |
|---|---|
| **Automatic trips** | Runs in the background. A trip starts when you're going faster than about 15 mph and ends after you've been stopped for 3 minutes. You get a notification after each trip. |
| **Multiple vehicles** | Add each car. The app matches a trip to a car by its **Bluetooth or CarPlay** name; otherwise it uses your **default** vehicle. A vehicle can be set to "always log as Business" (handy for a work truck). |
| **Automatic categories** | Business, Personal, Commute, Medical, Charity. Picked for you by simple rules (below). Swipe a trip right for Business or left for Personal to change it. |
| **Saved places** | Home, Work, clients, your doctor, a charity. Trips to these places are categorized automatically, and the place name becomes the trip's purpose. |
| **Reports** | Pick a period (this year, last month...) and a vehicle. See totals by category, business-use %, and the estimated deduction. Export a PDF or CSV and share it by email, Files, AirDrop or print. |
| **Manual trips** | Tap **+** on the Trips screen to add a trip you forgot. |

### How trips are categorized

The first rule that fits wins:

1. The vehicle is set to **"Always log trips as"** a category → that category.
2. **Home → Work** or **Work → Home** → **Commute** (not deductible).
3. The trip **ends at a saved place** that has a category → that category (e.g. client → Business).
4. The trip **starts at** such a place and doesn't end at Home → that category.
5. The trip starts during your **work hours** (Mon–Fri, 8 AM–6 PM by default) → **Business**.
6. Anything else → **Personal**.

All of this can be changed in **Settings → Automatic categories**.

### US tax rules used

* **IRS standard mileage rates for 2026:** 72.5¢/mile business, 20.5¢/mile medical, 14¢/mile charity
  ([IRS announcement](https://www.irs.gov/newsroom/irs-sets-2026-business-standard-mileage-rate-at-725-cents-per-mile-up-25-cents),
  [IRS rates page](https://www.irs.gov/tax-professionals/standard-mileage-rates)). 2024 and 2025 rates are also built in,
  and each trip uses the rate for its own year. You can type in your own rates in Settings
  (for example your employer's reimbursement rate).
* The IRS expects a log made **at or near the time** of each trip, showing the **date, destination, business
  purpose and miles** for each business trip, plus total miles for the year
  ([IRS Publication 463, chapter 5](https://www.irs.gov/publications/p463)). The PDF report includes all of these,
  your odometer reading on January 1 (if you enter it on the vehicle), a business-use percentage, and a signature line.
* **Commuting is never deductible.** Business trips with no purpose are flagged on the Reports screen.
* The deduction shown is an estimate to help with your records. It is not tax advice.
* The IRS usually announces next year's rates in mid-December. To add them, edit
  `VehicleLog/Models/MileageRates.swift` (one line), or use "Use my own rates" in Settings.

---

## Step 1: Get the code onto your Mac

**Easiest way (using Xcode):**

1. Open **Xcode**.
2. On the welcome window click **Clone Git Repository…** (or use the menu **Integrate → Clone…**).
3. Paste this address and press **Clone**:
   `https://github.com/davemcgibbonpe/vehicle-log.git`
4. Pick a folder (for example **Documents**) and click **Clone**.
5. If it asks which branch, pick the one marked **default**. Xcode opens the project when it's done.

**Or, using Terminal** (Applications → Utilities → Terminal), paste this and press Return:

```bash
cd ~/Documents && git clone https://github.com/davemcgibbonpe/vehicle-log.git && open vehicle-log/VehicleLog.xcodeproj
```

**Or, without git:** on the GitHub page click the green **Code** button → **Download ZIP**, double-click the
ZIP in your Downloads folder, then double-click **VehicleLog.xcodeproj** inside it.

**Getting updates later:** in Xcode use **Integrate → Pull…**, or in Terminal run
`cd ~/Documents/vehicle-log && git pull`.

---

## Step 2: Run it in the Simulator (a pretend iPhone on your Mac)

1. In Xcode, look at the bar at the top of the window. Next to **VehicleLog** there's a device menu.
   Click it and choose any iPhone under **iOS Simulators** (for example "iPhone 16").
   *If the list is empty:* **Xcode → Settings → Components** (or **Platforms**) and download an iOS simulator.
2. Press the **▶ Run** button (or **⌘R**). The first build takes a minute or two.
3. The app opens in the Simulator. Try this:
   * **Settings → Add sample trips** to fill the app with two weeks of pretend drives.
   * Look at the **Trips**, **Vehicles** and **Reports** tabs. Swipe a trip left or right. Export a PDF.
4. **Pretend to drive:**
   * On the **Trips** tab tap **Turn on auto-tracking** and choose **Allow While Using App**.
   * In the Simulator's menu bar choose **Features → Location → Freeway Drive**.
     After a few seconds the card at the top shows **Trip in progress** and the miles go up.
   * To finish, choose **Features → Location → Custom Location…** and press OK (or tap **End trip now**).
     The trip ends 3 minutes after you "stop" and appears in the list.

To stop the app, press the **■ Stop** button in Xcode.

---

## Step 3: Run it on your own iPhone (free, no paid developer account needed)

1. **Add your Apple ID to Xcode:** **Xcode → Settings → Accounts**, click **+**, choose **Apple ID** and sign in.
2. **Pick your team:** in the left sidebar click the blue **VehicleLog** project icon at the top. In the middle,
   under **TARGETS**, click **VehicleLog**, then the **Signing & Capabilities** tab.
   Make sure **Automatically manage signing** is ticked, and set **Team** to **Your Name (Personal Team)**.
3. **If you see a red error about the Bundle Identifier**, change it to something unique, for example
   `com.yourname.VehicleLog`.
4. **Connect your iPhone** to the Mac with a cable. Unlock it and tap **Trust** if asked.
5. **Turn on Developer Mode** on the iPhone: **Settings → Privacy & Security → Developer Mode** → on.
   The iPhone restarts; confirm **Turn On** afterwards. (The option only appears after the iPhone has been
   connected to Xcode once.)
6. In Xcode's device menu at the top, choose **your iPhone**, then press **▶ Run**.
7. The first time, the iPhone may say the developer isn't trusted. On the iPhone go to
   **Settings → General → VPN & Device Management**, tap your Apple ID, then **Trust**. Press ▶ Run again.
8. In the app: add your vehicle, add Home and Work under **Settings → Saved places**, then tap
   **Turn on auto-tracking**. When iOS asks about location choose **Allow While Using App**, and when it later
   asks again choose **Change to Always Allow**. (Or set it any time in iPhone **Settings → Vehicle Log → Location → Always**.)
   Allow notifications too, so you hear about each trip.

**Good to know with a free Apple ID:** the app stops opening after **7 days**. Just connect the iPhone and
press ▶ Run in Xcode again; your trips are kept. A paid Apple Developer account ($99/year) removes this limit
and is needed later for the App Store or TestFlight.

**Teaching it your car:** sit in the car with the iPhone connected to its Bluetooth or CarPlay, play some
audio, then open **Vehicles → your car → "Use the car I'm connected to now"**.

---

## Where things are in the code

```
VehicleLog.xcodeproj        ← double-click this to open the project
VehicleLog-Info.plist       ← permissions text and background-location setting
VehicleLog/
  VehicleLogApp.swift       ← where the app starts
  Models/                   ← the data: Trip, Vehicle, SavedPlace, categories, IRS rates, settings
  Services/
    TripTracker.swift       ← background location + detecting when a drive starts and ends
    CategoryEngine.swift    ← the automatic category rules
    VehicleDetector.swift   ← works out which car you're in (Bluetooth/CarPlay)
    ReportExporter.swift    ← makes the PDF and CSV
    SampleData.swift        ← the pretend trips
  Views/                    ← every screen
```

New Swift files you drop into the `VehicleLog` folder are picked up by Xcode automatically.

## Guesses and known limits (first version)

These are educated guesses that need checking with real drives:

* **Trip start/end thresholds:** starts above ~15 mph, ends after 3 minutes stopped, ignores trips under 0.5 mi.
  The last two can be changed in Settings; the speed is in `TripTracker.swift`.
  A very long red light or drive-through could split a trip in two; raise "End a trip after" if that happens.
* **Battery:** while waiting for a drive the app uses low-power location plus a "geofence" around where you parked.
  Expect a few percent of battery a day. iOS can still delay the start of a trip by a few hundred meters;
  the app back-fills the start from where you were parked.
* **Car detection** reads which audio device the iPhone is playing through. iOS doesn't always report this while the
  app is in the background, in which case the default vehicle is used. Check the vehicle on trips at first.
* **Force-quitting the app** (swiping it away) pauses tracking until iOS wakes it again on the next big move,
  or until you open it.
* **Bicycles, buses and trains** over 15 mph will also be logged as trips; delete or re-categorize them.
* Data stays **on your iPhone only** (no account, no cloud sync yet). Deleting the app deletes your trips,
  so export a CSV now and then as a backup.

Possible next steps: iCloud sync between devices, a home-screen widget, CarPlay auto-start, a yearly summary for
Schedule C / Form 2106, and per-trip tolls and parking.

## Build check

Every push is built on a cloud Mac by GitHub Actions (`.github/workflows/build.yml`), so you can see on GitHub
whether the latest code compiles (green tick ✓ next to the latest commit).
