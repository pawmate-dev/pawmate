{
  description = "Development environment for Pawmate";

  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz";

  outputs =
    { nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
    in
    {
      packages = nixpkgs.lib.genAttrs systems (system: {
        blender = nixpkgs.legacyPackages.${system}.blender;
        templates = nixpkgs.legacyPackages.${system}.godot_4_7-export-templates-bin;
      });
      devShells = nixpkgs.lib.genAttrs systems (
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
            includeCmake = false;
            includeNDK = true;
            ndkVersion = "28.2.13676358";
          };
          sdk = "${android.androidsdk}/libexec/android-sdk";
          hasAndroid = system != "aarch64-linux";
        in
        {
          default = pkgs.mkShell (
            {
              packages = with pkgs; [
                godot_4_7
                go_1_26
                stdenv.cc
                gdtoolkit_4
                shfmt
                shellcheck
                golangci-lint
                python3
                python3Packages.fonttools
                ruff
                just
              ] ++ lib.optionals stdenv.hostPlatform.isLinux [ libsecret ]
                ++ lib.optionals hasAndroid [ jdk17 android.androidsdk ];
            }
            // pkgs.lib.optionalAttrs hasAndroid {
              JAVA_HOME = pkgs.jdk17.home;
              ANDROID_HOME = sdk;
              ANDROID_SDK_ROOT = sdk;
            }
          );
        }
      );
    };
}
