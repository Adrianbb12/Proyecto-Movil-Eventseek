# Conectar EventSeek con Supabase

1. En Supabase, abre **SQL Editor**, pega y ejecuta [setup_auth_profile.sql](setup_auth_profile.sql). El script permite que Supabase Auth cree el perfil y vincula por email las filas de ejemplo existentes.
2. En **Project Settings → API**, copia la Project URL y la clave pública (Publishable key; también puede aparecer como anon key). No uses `service_role` ni una secret key dentro de Flutter.
3. En la terminal de VS Code, entra a la carpeta `eventseek`, ejecuta `flutter pub get` y luego inicia la app así, sustituyendo los valores por los de tu proyecto:

```powershell
flutter run --dart-define=SUPABASE_URL=https://TU-PROYECTO.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
```

La app registra e inicia sesión con Supabase Auth, comprueba que el perfil exista en `usuarios`, conserva la sesión entre aperturas y carga eventos publicados para el mapa y la lista. El script guarda ciudad y preferencia de acceso prioritario en el perfil.
