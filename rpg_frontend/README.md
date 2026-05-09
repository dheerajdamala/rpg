# Real Life RPG Frontend

Flutter client for the Real Life RPG app.

## Run

```powershell
..\flutter_sdk\bin\flutter.bat pub get
..\flutter_sdk\bin\flutter.bat run --dart-define=API_URL=http://localhost:3000/api
```

For a physical phone, replace `localhost` with your computer's LAN IP.

## Verify

```powershell
..\flutter_sdk\bin\flutter.bat analyze
..\flutter_sdk\bin\flutter.bat test
```

## Required Services

- Backend API: `http://localhost:3000/api`
- AI service: configured behind the backend with `AI_SERVICE_URL`
- Firebase: configured in `lib/firebase_options.dart`
