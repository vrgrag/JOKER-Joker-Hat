# Flutter engine / embedding and generated plugin registrant must never be
# stripped or renamed — they are invoked via reflection/JNI from the engine.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# WebView JavaScript bridge classes used by webview_flutter.
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# The Flutter engine has optional hooks for Play Store "deferred components"
# (dynamic feature delivery via the Play Core library). This app doesn't use
# that feature and never bundles the Play Core dependency, so R8 can't
# resolve those classes — safe to ignore.
-dontwarn com.google.android.play.core.**
