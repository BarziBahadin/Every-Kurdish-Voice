# sherpa-onnx calls into Kotlin config classes from JNI by field name: keep them as they are.
-keep class com.k2fsa.sherpa.onnx.** { *; }
# kotlinx.serialization (core module)
-keepattributes *Annotation*, InnerClasses
-keepclassmembers class org.everykurdishvoice.core.** { *** Companion; kotlinx.serialization.KSerializer serializer(...); }
