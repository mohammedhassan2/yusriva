# Releasing Yusriva

The GitHub Actions release workflow publishes only when a maintainer starts it manually from `main`. Set the app version in [pubspec.yaml](../pubspec.yaml) and update [CHANGELOG.md](../CHANGELOG.md) first. Use a larger build number for Android updates. Run the local commands below from `app/`.

## Android signing

The official APK uses the permanent Yusriva release key and the app ID `org.yusriva.yusriva`. Android updates must use the same signing key. Keep a secure backup of the original keystore and its password in separate protected storage. The release workflow reads the repository Actions secrets `YUSRIVA_ANDROID_KEYSTORE_BASE64` and `YUSRIVA_ANDROID_STORE_PASSWORD`. Its certificate check rejects a debug-signed APK.

On the release workstation, `pwsh -File tool/build_android_release.ps1` can use the existing key protected by that Windows account. For another authorized workstation, use the original keystore and provide its path and password through `YUSRIVA_ANDROID_STORE_FILE` and `YUSRIVA_ANDROID_STORE_PASSWORD` for the build process. Windows DPAPI-protected password files can be read only under the account and installation that protected them.

Android development builds use a different certificate. To move from such a build to the official APK, export a backup before uninstalling the development build. Install the official version and restore the backup.

## Windows and the website

`pwsh -File tool/build_windows_release.ps1` creates the Windows x64 installer and portable ZIP with NSIS and the app-local Visual C++ runtime. Provide the compiler path with `-MakeNsis` if it is outside PATH. The installer uses the current user’s Programs directory and keeps project data in the application data folder. The official Windows packages are unsigned.

The workflow runs analysis and tests, builds both platforms, writes SHA-256 checksums, publishes a GitHub Release, then deploys GitHub Pages using that release’s verified asset names, URLs and sizes. The standalone **Publish website** workflow can rebuild the site from the current stable release. [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)

To preview from release metadata, run `node tool/build_site.mjs OWNER/yusriva RELEASE.json` and serve `build/site`. Generate the product captures with the separate `tool/capture_release_previews.dart` entry point and `YUSRIVA_PREVIEW_DIR=site/assets`. It loads a synthetic workspace. `tool/create_social_preview.ps1` composes the sharing image from those captures.

