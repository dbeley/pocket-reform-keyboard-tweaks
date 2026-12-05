{
  description = "Patches for MNT's Pocket Reform keyboard firmware";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    {
      self,
      nixpkgs,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      eachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      # Everything build.sh needs. picotool is here for convenience only: it is
      # useless without root, so flashing still goes through
      # `sudo nix shell nixpkgs#picotool -c picotool load …`.
      deps =
        pkgs: with pkgs; [
          cmake
          gnumake
          gcc-arm-embedded # arm-none-eabi-gcc, the cross compiler
          gcc # host cc/c++ for the SDK's picotool sub-build
          python3 # the SDK's cmake/build scripts, and firmware_packager.py
          gcab # .cab packaging step
          git # build.sh fetches upstream and the SDK
          pkg-config
          libusb1 # picotool
          picotool
        ];

      # build.sh clones at build time, so it has to run in a shell rather than
      # in a derivation; this wrapper gives `nix run` the same PATH.
      buildApp =
        pkgs:
        pkgs.writeShellApplication {
          name = "pocket-hid-build";
          runtimeInputs = deps pkgs;
          text = ''
            # Deliberately the checkout's own build.sh, not the store copy:
            # build.sh derives its root from $0 and needs to write build/ next
            # to the patches, which a store path cannot do.
            if [ ! -f ./build.sh ]; then
              echo "run this from the pocket-reform-keyboard-tweaks checkout" >&2
              exit 1
            fi
            exec ${pkgs.bash}/bin/bash ./build.sh "$@"
          '';
        };
    in
    {
      devShells = eachSystem (
        pkgs:
        let
          build = buildApp pkgs;
        in
        {
          default = pkgs.mkShellNoCC {
            packages = deps pkgs;

            shellHook = ''
              # mkShell exports these for the host toolchain; they have no
              # business in a bare-metal cross build (host -I/-L paths, host
              # libs), so drop them before running build.sh.
              unset NIX_CFLAGS_COMPILE NIX_CXXFLAGS_COMPILE NIX_LDFLAGS \
                    CMAKE_INCLUDE_PATH CMAKE_LIBRARY_PATH CMAKE_PREFIX_PATH \
                    CMAKE_FRAMEWORK_PATH

              # Note that nixpkgs' pico-sdk is not usable: it ships empty stub
              # directories for its submodules, so lib/tinyusb/src/tusb.h does
              # not exist. build.sh clones the release with submodules instead.
              echo "pocket-reform-keyboard-tweaks: run ./build.sh, then flash with"
              echo "  sudo -v && sleep 20 && sudo nix shell nixpkgs#picotool -c \\"
              echo "    picotool load -x -v build/pocket-hid.uf2"
            '';
          };
        }
      );

      apps = eachSystem (pkgs: {
        default = {
          type = "app";
          program = "${buildApp pkgs}/bin/pocket-hid-build";
        };
      });
    };
}
