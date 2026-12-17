# PriyoDeal Partner

Merchant ERP Flutter app for PriyoDeal partners: POS sale, inventory,
purchase, cash book, dena-pawna (party ledger), online store modules,
staff roles, outlets and reports.

## Auth (EN + BN)

Login, Register (name / mobile / email / password / confirm) and
Forget Password screens with an EN | বাংলা language switcher.
English is the default; the chosen language is saved on the device.
All auth labels, buttons, validation and error messages are available
in both languages. Logout and language switch are also in the Profile tab.

Auth is currently local/mock (SharedPreferences session, no backend):
register saves the account on-device, duplicate email/mobile is blocked,
login accepts email or mobile number, and forget-password resets after
verifying the matching email + mobile number. Replace
`lib/services/auth_service.dart` storage calls with the real API when
the backend is ready.

## Getting Started

```bash
flutter pub get
flutter run
flutter test
```

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/).
