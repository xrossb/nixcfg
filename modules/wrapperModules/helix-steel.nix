{
  lib,
  inputs,
  ...
}: {
  flake.modules.wrapper.helixsteel = {
    config,
    pkgs,
    ...
  }: let
    pluginUtils = import "${inputs.helix-plugins}/modules/utils.nix" {inherit lib pkgs;};

    allPlugins = pluginUtils.flattenPlugins config.helixPlugins;
    nativePlugins = pluginUtils.mergeNativeLibs (pluginUtils.getNativePlugins allPlugins);

    pluginPaths = pkgs.linkFarm "steel-cogs" (
      map (drv: {
        name = "cogs/${drv.passthru.cogName}";
        path = drv;
      })
      allPlugins
    );
    nativePaths = lib.optional (nativePlugins != null) (pkgs.linkFarm "steel-native"
      {
        name = "native";
        path = nativePlugins;
      });

    steelHome = pkgs.symlinkJoin {
      name = "steel-home";
      paths = [
        pluginPaths
        nativePaths
      ];
    };
  in {
    options = {
      helixPlugins = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [];
        description = "Helix Steel plugin packages (cogs) to install.";
      };

      initScm = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "init.scm to install into the generated Helix config.";
      };

      helixScm = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "helix.scm to install into the generated Helix config.";
      };

      steelCache = lib.mkOption {
        type = lib.types.str;
        default = "steel";
        description = "Name of the writable Steel cache directory under XDG_CACHE_HOME.";
      };
    };

    config = {
      # Install Steel config files into the generated Helix config.
      buildCommand.addSteelConfig = ''
        mkdir -p "${config.generatedConfig.placeholder}/helix"
        ${lib.optionalString (config.helixScm != null) "cp ${config.helixScm} \"${config.generatedConfig.placeholder}/helix/helix.scm\""}
        ${lib.optionalString (config.initScm != null) "cp ${config.initScm} \"${config.generatedConfig.placeholder}/helix/init.scm\""}
      '';

      runShell = [
        ''
          export STEEL_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}/${config.steelCache}"
          if [ ! -f "$STEEL_HOME/.nix-store-seed" ] || [ "$(cat "$STEEL_HOME/.nix-store-seed" 2>/dev/null)" != "${steelHome}" ]; then
            rm -rf "$STEEL_HOME"
            mkdir -p "$STEEL_HOME"
            cp -RL --no-preserve=mode "${steelHome}/." "$STEEL_HOME/"
            chmod -R u+w "$STEEL_HOME"
            echo "${steelHome}" > "$STEEL_HOME/.nix-store-seed"
          fi
        ''
      ];
    };
  };
}
