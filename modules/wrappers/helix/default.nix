{
  lib,
  inputs,
  self,
  ...
}: {
  flake.wrappers.helix = {
    pkgs,
    wlib,
    ...
  }: let
    helixPlugins =
      inputs.helix-plugins.legacyPackages.${pkgs.stdenv.hostPlatform.system}.helixPlugins;

    alejandra = lib.getExe pkgs.alejandra;
    eslint = "${pkgs.eslint}/bin/eslint";
    prettier = lib.getExe pkgs.prettier;

    usePrettier = lang: {
      command = prettier;
      args = ["--parser" lang];
    };
  in {
    imports = [
      wlib.wrapperModules.helix
      self.modules.wrapper.helixsteel
    ];

    package = pkgs.steelix;

    helixPlugins = with helixPlugins; [
      grove-hx
      oil-hx
    ];
    initScm = ./init.scm;
    helixScm = ./helix.scm;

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
