{
  lib,
  inputs,
  ...
}: {
  flake.wrappers.helix = {
    config,
    pkgs,
    wlib,
    ...
  }: let
    helixPlugins = inputs.helix-plugins.legacyPackages.${pkgs.stdenv.hostPlatform.system}.helixPlugins;
    pluginUtils = import "${inputs.helix-plugins}/modules/utils.nix" {inherit lib pkgs;};

    plugins = with helixPlugins; [
      grove-hx
      oil-hx
    ];

    allPlugins = pluginUtils.flattenPlugins plugins;
    nativeLibDrv = pluginUtils.mergeNativeLibs (pluginUtils.getNativePlugins allPlugins);

    # Steel looks for plugins under $STEEL_HOME/cogs and native libs under
    # $STEEL_HOME/native. Helix also writes generated helix/*.scm modules into
    # $STEEL_HOME at startup, so the directory must be writable at runtime.
    steelHome = pkgs.symlinkJoin {
      name = "helix-steel-home";
      paths =
        [
          (pkgs.linkFarm "helix-plugin-cogs" (
            map (drv: {
              name = "cogs/${drv.passthru.cogName}";
              path = drv;
            })
            allPlugins
          ))
        ]
        ++ lib.optional (nativeLibDrv != null) (
          pkgs.linkFarm "helix-plugin-native" [
            {
              name = "native";
              path = nativeLibDrv;
            }
          ]
        );
    };

    alejandra = lib.getExe pkgs.alejandra;

    eslint = "${pkgs.eslint}/bin/eslint";
    prettier = lib.getExe pkgs.prettier;

    usePrettier = lang: {
      command = prettier;
      args = ["--parser" lang];
    };
  in {
    imports = [wlib.wrapperModules.helix];
    package = pkgs.steelix;

    runtimePkgs = with pkgs; [
      # html, css, json, eslint
      vscode-langservers-extracted
      typescript-language-server

      # c
      clang-tools

      # go
      delve
      gopls
      golangci-lint
      golangci-lint-langserver

      # nix
      nixd

      # rust
      rust-analyzer
      rustfmt

      # steel (helix)
      steel-language-server

      # toml
      taplo
      tombi
    ];

    buildCommand.addSteelScripts = ''
      mkdir -p "${config.generatedConfig.placeholder}/helix"
      cp ${./helix.scm} "${config.generatedConfig.placeholder}/helix/helix.scm"
      cp ${./init.scm} "${config.generatedConfig.placeholder}/helix/init.scm"
    '';

    # Copy the read-only store copy of the plugins into a writable cache dir on
    # first launch (and whenever the plugin set changes), then point Steel at it.
    # The copy is needed because Helix writes its generated helix/*.scm modules
    # into $STEEL_HOME/cogs at startup, which a store path cannot allow.
    runShell = lib.optional (allPlugins != []) ''
      export STEEL_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}/helix-steel"
      if [ ! -f "$STEEL_HOME/.nix-store-path" ] || [ "$(cat "$STEEL_HOME/.nix-store-path" 2>/dev/null)" != "${steelHome}" ]; then
        rm -rf "$STEEL_HOME"
        mkdir -p "$STEEL_HOME"
        cp -RL --no-preserve=mode "${steelHome}/." "$STEEL_HOME/"
        chmod -R u+w "$STEEL_HOME"
        echo "${steelHome}" > "$STEEL_HOME/.nix-store-path"
      fi
    '';

    settings = {
      theme = "github_dark";

      editor = {
        color-modes = true;
        line-number = "relative";
        preview-completion-insert = false;
        rulers = [
          80
          100
        ];
        trim-final-newlines = true;
        trim-trailing-whitespace = true;

        cursor-shape = {
          insert = "bar";
        };

        indent-guides = {
          render = true;
          character = "▏";
          skip-levels = 1;
        };

        inline-diagnostics = {
          cursor-line = "warning";
          other-lines = "error";
        };

        lsp = {display-progress-messages = true;};

        soft-wrap = {enable = true;};
      };

      keys.insert = {
        "C-space" = "completion";
      };

      keys.normal = {
        space.space = "file_picker";
        space.e = ":grove-focus!";
        space.E = ":grove-visibility-toggle!";
        space.o = ":oil";
      };
    };

    languages = {
      language-server = {
        gopls.config.gofumpt = true;

        steel-language-server.command = "steel-language-server";

        typescript-language-server = {
          config.preferences.importModuleSpecifierPreference = "non-relative";
        };

        eslint = {
          command = eslint;
          args = ["--stdin"];
        };
      };

      language = [
        {
          name = "nix";
          language-servers = ["nixd"];
          formatter.command = alejandra;
        }
        {
          name = "typescript";
          language-servers = ["typescript-language-server" "eslint"];
          formatter = usePrettier "typescript";
        }
        {
          name = "tsx";
          language-servers = ["typescript-language-server" "eslint"];
          formatter = usePrettier "typescript";
        }
        {
          name = "css";
          formatter = usePrettier "css";
        }
        {
          name = "scss";
          formatter = usePrettier "scss";
        }
        {
          name = "scheme";
          language-servers = ["steel-language-server"];
        }
      ];
    };
  };
}
