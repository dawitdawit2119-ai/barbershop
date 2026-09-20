# Kemekem Barbershop - R8 / ProGuard rules for release builds.

# --- Flutter engine & embedding ---
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**

# Keep the app's own entry points (referenced from AndroidManifest.xml).
-keep class et.kemekem.barbershop.** { *; }

# --- flutter_secure_storage (Android Keystore / Tink) ---
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-dontwarn com.google.crypto.tink.**
-dontwarn com.google.errorprone.annotations.**

# --- app_links (deep links) ---
-keep class com.llfbandit.app_links.** { *; }

# --- mobile_scanner / Google ML Kit barcode scanning ---
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.**
-keep class dev.steenbakker.mobile_scanner.** { *; }

# --- Google Play Core split-install classes referenced by Flutter's deferred components ---
-dontwarn com.google.android.play.core.**

# --- Misc: keep annotation metadata used by reflection-based plugins ---
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-keepattributes SourceFile, LineNumberTable
