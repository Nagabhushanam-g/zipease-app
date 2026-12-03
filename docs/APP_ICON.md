# ZipEase Android launcher icon

The bundled app icon is `platform/android/zipease_icon.png` — a blue icon featuring a yellow zip folder, zipper and up/down arrows.

`tool/bootstrap_android.sh` is run after `flutter create` in GitHub Actions. It places this same branded PNG into Android's launcher-icon resources for all mipmap densities before the APK is built. This prevents Flutter's default icon from returning when the Android directory is regenerated.

The Android package name remains `com.zipease.zipease`. The launch icon is cosmetic: replacing it does not require changes to the permanent signing key, Firebase, storage or the APK package ID. The app continues to use an incremented version code so updates can install over existing releases.

For a later store listing, create a high-resolution 512 × 512 store icon from the same artwork; the Play Store listing asset is distinct from the packaged Android launcher icon.
