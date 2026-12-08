# Keep Flutter wrapper and native app components
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Flutter embedding references optional Play Core deferred components
-dontwarn com.google.android.play.core.**

# Keep custom Android components (Widget Provider & Notification Receivers)
-keep class com.assignmenttracker.assignment_tracker.** { *; }
