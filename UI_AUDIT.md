# SYNCO UI Polish Audit

| Screen / Component | File | Issue | Severity | Status / Fix |
| :--- | :--- | :--- | :--- | :--- |
| Design Tokens | `lib/core/theme/app_colors.dart` | `softLavender` (`#F0EBF8`), `lightLavenderBg` (`#F3EEFA`), and `waterColor` (`#4A8FE7`) sat outside the palette; missing spacing/radii/shadow/status tokens. | High | **Fixed**: Remapped tokens to palette equivalents (`babyPink`, `paleGreenCard`, `darkGreen`), added `AppSpacing`, `AppRadii`, `AppShadows`, and status colors (`success`, `warning`, `error`). |
| Shared UI Kit | `lib/core/widgets/synco_ui.dart` | `SyncoStateView` used `softLavender` circle; missing shared `SyncoSectionHeader`, `SyncoStatusBadge`, and `showSyncoSnackBar`. | High | **Fixed**: Switched `SyncoStateView` to `AppColors.babyPink` / `accentPink` and added `SyncoSectionHeader`, `SyncoStatusBadge`, and `showSyncoSnackBar`. |
| Home Cycle Card | `lib/features/home/widgets/period_cycle_overview_card.dart` | Showed `"In 1 Days"` and `"In 0 Days"` instead of `"In 1 day"` / `"Today"`. | High | **Fixed**: Updated display-layer pluralization (`Due today`, `Today`, `In 1 day`, `In N days`). |
| Health Tracker Meta | `lib/features/health/widgets/tracker_meta.dart` | `wellness` tracker used `Color(0xFF7C5CBF)` outside palette. | Medium | **Fixed**: Replaced with `AppColors.accentOlive`. |
| Reminder Form Sheet | `lib/features/home/widgets/reminder_form_sheet.dart` | `Sleep` category used `Color(0xFF7C5CBF)` outside palette. | Medium | **Fixed**: Replaced with `AppColors.accentOlive`. |
| Home Dashboard | `lib/features/home/home_dashboard_screen.dart` | Section gaps used `22 px` instead of `24 px` (8-pt scale). | Low | **Fixed**: Updated to `AppSpacing.xl` (`24 px`). |
| Doctor Appointments & Consult Session | `lib/features/doctor_dashboard/screens/doctor_appointments_screen.dart`, `consultation_session_screen.dart` | Referenced `AppColors.deepPurple` token name. | Low | **Skipped**: `AppColors.deepPurple` already resolves to `Color(0xFF3F5E0E)` (`darkGreen`), so rendered UI is already on-palette. |
| Profile & Edit Profile | `lib/features/home/user_profile_screen.dart`, `edit_profile_screen.dart` | Redesigned in prior pass. | Low | **Verified**: Consistent with palette, 8-pt spacing, and `d MMM y` formatting. |

## Needs Your Decision
- **Legacy token aliases**: `AppColors.softPurple`, `AppColors.deepPurple`, and `AppColors.softLavender` are kept as aliases pointing to SYNCO's pink/green palette so existing screens don't break. Let me know if you want a follow-up refactor to rename those legacy identifiers everywhere.

## Files Changed
- `lib/core/theme/app_colors.dart`
- `lib/core/widgets/synco_ui.dart`
- `lib/features/home/widgets/period_cycle_overview_card.dart`
- `lib/features/home/home_dashboard_screen.dart`
- `lib/features/health/widgets/tracker_meta.dart`
- `lib/features/home/widgets/reminder_form_sheet.dart`
- `test/ui_design_system_test.dart`
- `UI_AUDIT.md`

## Not Tested in Sandbox
- `flutter analyze`, `flutter test`, and live device/emulator visual checks at `360 px` / `412 px` widths could not run inside this sandbox because `flutter`/`dart` CLI commands hang accessing the global Flutter cache lockfile outside the workspace.
