# flutter_local_notifications stores scheduled reminders with Gson so they can
# be restored after a reboot. Keep the generic type info R8 would strip.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class com.dexterous.** { *; }
