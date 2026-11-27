# 🏏 Cricket Tournament Player Registration & Kit Portal

A complete, production-ready Flutter application designed for cricket tournament organizers, clubs, and leagues to manage player registrations, live kit/jersey customization, tournament branding, squad rosters, and an **IPL-Style Player Auction Portal with Spinning Wheel and Team Purse Budget Engine**.

---

## 🌟 Complete Feature Highlights

### 1. 🎡 Auction Spinning Wheel with Live Dynamic Pool (ലേല ചക്രം)
* **Real-Time Player Pool Synchronization**: Whenever a new player is registered in the registration form, they are **instantly available in the wheel pool**.
* **Mathematically Precise Pointer Landing**: Physics-based deceleration animation where the top needle pointer lands with 100% mathematical precision on the selected player slice.
* **Role Filtering**: Spin for **All Roles**, **Batters**, **Bowlers**, **All-Rounders**, **Wicket Keepers**, or **Fielders**.
* **Automatic Pool Pruning**: As soon as a player is marked **SOLD** or **UNSOLD**, they are immediately removed from the active wheel pool.
* **Last Spun Tracker**: Shows the last selected player name and category badge right above the spin button.

---

### 2. 💰 Team Purse, Budget, Balance & Maximum Bid Engine (Official IPL Rule)
* **Dynamic Team Financials**:
  * **Total Purse**: Configurable purse budget per team (default: ₹1,00,000 / 10,000 pts).
  * **Spent So Far**: Cumulative total of winning bids for bought players.
  * **Available Balance**: Remaining purse balance (`Total Purse - Total Spent`).
  * **Slots Remaining**: Remaining squad slots to fill (`Required Squad - Bought Count`).
* **Official Maximum Bid Allowed Calculation**:
  $$\text{Max Bid Allowed} = \text{Balance} - ((\text{Slots Remaining} - 1) \times \text{Min Base Price})$$
  * Guarantees that a team cannot overspend and always reserves enough purse to buy their remaining squad requirements at base price.
* **Real-Time Bidding Safeguards**:
  * Warns and blocks bids that exceed the team's Maximum Bid Allowed.
  * Blocks bids if a team has already filled all squad slots.
* **Teams & Squads Dashboard Sheet**:
  * Tap the wallet icon (`👛`) in the Auction Wheel AppBar to view all participating teams, their remaining balance, max bid allowed, and full drafted player lists.
  * Re-enter unsold players back into the auction pool for Round 2.
  * Add custom teams with custom purse and squad targets.
  * Share complete team bidding reports directly to WhatsApp.

---

### 3. 📄 Download Roster as PDF and Excel (`.csv`)
* **Download Official PDF**:
  * Multi-page, vector-sharp document with tournament header, logo, venue, schedule dates, and tabular player register with sequential **`SL NO. #01`**, **`Player Name`**, **`Role`**, **`Jersey #`**, **`Kit Size`**, **`Hometown`**, and **`Phone Number`**.
  * Contains the **Kit Production Order breakdown table** at the bottom for jersey manufacturers.
* **Download Excel / CSV**:
  * Standard `.csv` spreadsheet ready for Microsoft Excel, Google Sheets, or Numbers.
* **Copy WhatsApp Summary**:
  * Pre-formatted WhatsApp text with emojis for instant sharing with committee members and kit manufacturers.

---

### 4. 🔢 Sequential Serial Number (Sl No.) in Roster
* Every registered player receives a chronological **`SL NO. #01`**, **`SL NO. #02`** badge.
* Direct 1-click **Edit** (blue pencil) and **Delete** (red trash) buttons on each card.
* Search directly by Serial Number (e.g. `#1`), name, place, club, or jersey number.

---

### 5. 👕 Live 3D-Styled Cricket Jersey Kit Preview
* Live custom-clipped jersey with collar, stripes, role emblem, player name, and sport number updating dynamically as you type.

---

### 6. 🏆 Tournament Details & Branding Management
* Upload custom **Tournament Logo**, edit **Tournament Name**, set **Venue / Ground**, and pick **Start & End Dates** using calendar pickers.
* Dynamic banner across the app with live branding.

---

### 🪪 7. Digital Player Accreditation ID Pass
* Official tournament pass with lanyard notch, tournament header, player photo, **Sl No. badge**, and security barcode strip.

---

## 🚀 How to Run in Chrome

```bash
cd cricket_registration
flutter run -d chrome --web-port=8080
```
Then open: **`http://localhost:8080`** in Google Chrome!
