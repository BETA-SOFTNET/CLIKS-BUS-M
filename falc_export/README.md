# Falc Complete Export (`falc_export`)

This folder is a **complete, self-contained export** of the entire **Falc** financial calculators section (Design, UI, 46 Calculators, ViewModels, Math Engine, EMI Schedule Table, and CSV/PDF/Print Report Export), ready to drop into any Flutter project.

---

## 📁 Folder Contents

1. **`falc_module/`** — Standalone Flutter Package
   - **Main Page & Design** (`lib/src/views/falc_page.dart`):
     - `FalcPage` with header, search bar, 5 category filter chips + All, and responsive calculator card grid.
   - **Calculator Dialog & Result Display** (`lib/src/views/calculator_dialog.dart`):
     - `showFalcCalculator(...)` modal with dynamic form inputs, reset, live calculation, EMI amortization schedule table, and CSV / PDF / Print report actions.
   - **46 Calculators & Math Engine** (`lib/src/calculators/`):
     - `core/` (`calculator_engine.dart`, `calculator_registry.dart`, `calculators_definition.dart`, `calculator_empty_results.dart`, `math_utils.dart`)
     - `loan_debt/` (13 calculators + `emi_schedule_service.dart` + `emi_schedule_table.dart`)
     - `savings_investment/` (13 calculators)
     - `tax_salary/` (9 calculators)
     - `financial_planning/` (5 calculators)
     - `daily_finance/` (7 calculators)
   - **Riverpod State Management** (`lib/src/viewmodels/`):
     - `falcViewModelProvider`, `filteredCalculatorsProvider`, `calculatorFormProvider`
   - **Report Export Service** (`lib/src/services/calculator_report_service.dart`):
     - `CalculatorReportService` (`buildCsv`, `saveCsv`, `buildPdf`, `savePdf`, `printReport`)
   - **Example & Tests** (`example/lib/main.dart`, `test/falc_module_test.dart`)

---

## 🚀 Quick Integration in Your Target Project

Copy `falc_module/` into your target project and add it to `pubspec.yaml`:

```yaml
dependencies:
  falc_module:
    path: ./falc_module
```

Then run `flutter pub get`, wrap your app in `ProviderScope`, and navigate to `const FalcPage()`.
