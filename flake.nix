{
  description = "Development environment for Pawmate";

  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz";

  outputs =
    { nixpkgs, ... }:
    {
      devShells = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ] (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config = {
              allowUnfree = true;
              android_sdk.accept_license = true;
            };
          };
          android = pkgs.androidenv.composeAndroidPackages {
            platformVersions = [ "35" "36" ];
            buildToolsVersions = [ "36.0.0" ];
            includeNDK = true;
            ndkVersions = [ "28.2.13676358" ];
            cmakeVersions = [ "3.22.1" ];
          };
          sdk = "${android.androidsdk}/libexec/android-sdk";
          hasAndroid = system != "aarch64-linux";
        in
        {
          default = pkgs.mkShell (
            {
              packages = with pkgs; [
                # Flutter 3.50 requires newer Gradle and Android plugins.
                flutter347
                go_1_26
              ] ++ lib.optionals hasAndroid [ jdk17 android.androidsdk ];
            }
            // pkgs.lib.optionalAttrs hasAndroid {
              JAVA_HOME = pkgs.jdk17.home;
              ANDROID_HOME = sdk;
              ANDROID_SDK_ROOT = sdk;
              GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${sdk}/build-tools/36.0.0/aapt2";
            }
          );
        }
      );
    };
}
