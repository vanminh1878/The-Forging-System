# Extra R8 rules of the release build (the Flutter Gradle plugin picks this file up).

# ML Kit (QR check-in) creates its component registrars by reflection. Since AGP 9, keeping a class
# no longer keeps its no-argument constructor, so the rule shipped with the libraries is not enough:
# without this the camera fails to open in release builds only.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
}
