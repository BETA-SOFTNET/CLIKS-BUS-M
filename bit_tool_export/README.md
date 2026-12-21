# Bit Tool Complete Export (`bit_tool_export`)

This folder is a **complete, self-contained export** of the entire **Bit Tool** suite (Design, UI, Icons, State Management, APIs, Calculator, Assets, Tests, and Documentation) ready to copy into another Flutter project.

---

## 📁 Folder Contents

1. **`bit_tool_module/`** — Full Bit Tool UI & API Suite
   - **Right Utility Rail & Slide-out Panels** (`lib/src/ui/bit_tool_right_utility_rail.dart`):
     - Beta Apps Directory (Favorites & Recent, Public vs Business workspace filtering)
     - Calculator (`BetaCalculator` / `BitToolCalculator` with tape, GST presets, Discount, Compare Mode, Archives)
     - Calendar & Reminders (Monthly grid, Event/Note/Reminder modal, completion toggles)
     - Notes (Pinned notes, 8 color swatches, modal editor)
     - Contacts & CRM (Search, Add Contact modal, pagination)
     - Weather (Hero card, city quick-switch pills, 24-hour & 7-day forecast)
     - Virtual Keyboard (ABC, 123 & Symbols, Emojis)
     - Quick Note & Drawer toggles
   - **Sidebar / Mobile Utility Rail** (`lib/src/ui/sidebar_utility_rail.dart`):
     - Compact utility rail for sidebars & mobile split-screen/main-view integration
   - **Custom Bit Tool Icon** (`lib/src/ui/bit_tool_icon.dart`):
     - `BitToolIconWidget` & `BitToolIconPainter` vector icon
   - **Riverpod State & Providers** (`lib/src/providers/bit_tool_providers.dart`):
     - `bitToolActiveAccountProvider`, `bitToolTokenProvider`, `bitToolNavigationCallbackProvider`
     - `bitToolContactsProvider`, `bitToolNotesProvider`, `bitToolCalendarProvider`, `bitToolCalculatorProvider`, `bitToolWeatherProvider`, `bitToolCurrencyRateProvider`, `bitToolConnectionProvider`
   - **API Client & 8 Service Modules** (`lib/src/api/`):
     - `UserProfile`, `Contacts`, `Notes`, `Calendar`, `Calculator`, `Notifications`, `Weather`, `Currency`
   - **Bundled Assets** (`assets/images/`):
     - `bit_tool_logo.png`, `beta_logo.png`, `bnx_mail_logo.png`, `cliks_business_img.png`, `cliks_logo.png`, `icon.png`, `icon2_image.png`
   - **Example & Tests** (`example/`, `test/`)

2. **`bit_tool_calculator_module/`** — Standalone Multi-Mode Calculator Package (Offline/No-API)
   - `BitToolCalculatorModule` widget (`lib/bit_tool_calculator_module.dart`)
   - Standard, Scientific, GST, Discount, Currency Converter, Price Compare, Programmer, Date Calculator, BMI Calculator, Unit Converter, Calculation Logs, and Cross-App History

3. **`bit_tool_api_module/`** — Standalone API-Only Package
   - Pure Dart/Flutter API client, facade (`BitToolApiModule`), registry (`BitToolApiRegistry`), 8 modules, `endpoints_catalog.json`, and tests

4. **`docs/`** — All Bit Tool Documentation & API References
   - `Bit tool all APi's .md`
   - `right_side_bit_tool_api_documentation.md`
   - `API_DOCUMENTATION.md`
   - `API_QUICK_REFERENCE.md`
   - `endpoints_catalog.json`

---

## 🚀 Quick Integration in Your Target Project

Copy the packages you need (`bit_tool_module`, `bit_tool_calculator_module`, and/or `bit_tool_api_module`) into your target project and add path dependencies in `pubspec.yaml`:

```yaml
dependencies:
  bit_tool_module:
    path: ./bit_tool_module
  # Optional standalone multi-mode calculator:
  bit_tool_calculator_module:
    path: ./bit_tool_calculator_module
```

Then run `flutter pub get` and wrap your app in `ProviderScope` (from `flutter_riverpod`). See `bit_tool_module/README.md` and `bit_tool_module/example/lib/main.dart` for full host wiring (`bitToolActiveAccountProvider`, `bitToolTokenProvider`, `BitToolRightUtilityRail`, `SidebarUtilityRail`, `BitToolIconWidget`).
