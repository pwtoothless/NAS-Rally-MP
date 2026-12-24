# Preserve line numbers and source file names for Play Console crash symbolication
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# Kotlinx Serialization
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.SerializationKt
-keep,includedescriptorclasses class com.nasrally.nasrally.**$$serializer { *; }
-keepclassmembers class com.nasrally.nasrally.** {
    *** Companion;
}
-keepclasseswithmembers class com.nasrally.nasrally.** {
    kotlinx.serialization.KSerializer serializer(...);
}

# Supabase & Ktor
-keep class io.github.jan.supabase.** { *; }
-keep class io.ktor.** { *; }
-dontwarn io.ktor.**
-dontwarn kotlinx.atomicfu.**
-dontwarn org.slf4j.**

# Firebase Messaging
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**
