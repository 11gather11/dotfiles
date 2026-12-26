{
  helpers,
  lib,
  pkgs,
  ...
}:
let
  toolPath = lib.makeBinPath (
    with pkgs;
    [
      oxfmt
      oxlint
      biome
      prettier
    ]
  );
  editorTools = toString (
    helpers.writeNu pkgs "editor-tools" ''
      $env.PATH = ($env.PATH | prepend ("${toolPath}" | split row (char esep)) | append "${lib.getBin pkgs.nodejs_24}/bin")
      ${builtins.readFile ./editor-tools.nu}
    ''
  );
  nu = lib.getExe pkgs.nushell;
  formatArgs = [
    "--no-config-file"
    "--stdin"
    editorTools
    "format"
  ];
  scripts = {
    JavaScript = "javascript";
    JSX = "javascriptreact";
    TypeScript = "typescript";
    TSX = "typescriptreact";
  };
  languages = scripts // {
    JSON = "json";
    JSONC = "jsonc";
    CSS = "css";
    Markdown = "markdown";
  };

  # Zed sends didSave only to servers that explicitly request it. The upstream
  # server advertises didChange alone, so onSaveOnly never runs there.
  diagnosticServer = lib.getExe (
    pkgs.diagnostic-languageserver.overrideAttrs (prev: {
      postPatch = (prev.postPatch or "") + ''
        substituteInPlace src/index.ts \
          --replace-fail 'textDocumentSync: TextDocumentSyncKind.Incremental' \
            'textDocumentSync: { openClose: true, change: TextDocumentSyncKind.Incremental, save: { includeText: false } }' \
          --replace-fail 'documentFormattingProvider: true' 'documentFormattingProvider: false'
      '';
    })
  );
  diagnosticOptions = {
    linters.project = {
      command = editorTools;
      args = [
        "lint"
        "%file"
      ];
      onSaveOnly = true;
      debounce = 100;
      isStdout = true;
      sourceName = "project";
      offsetColumnEnd = 1;
      parseJson = {
        line = "line";
        column = "column";
        security = "severity";
        message = "\${message}";
      };
      securities = {
        error = "error";
        warning = "warning";
        info = "info";
      };
    };
    filetypes = lib.genAttrs (lib.attrValues scripts) (_: "project");
  };

  vscodeClient = "wdomitrz.simple-lsp-client";
in
{
  programs.zed-editor = {
    extensions = [ "oxc" ];
    userSettings = {
      # Zed has no setting for a language server of our own, so the one the oxc
      # extension registers for JS and TS runs diagnostic-languageserver instead.
      lsp.oxlint = {
        binary = {
          path = diagnosticServer;
          arguments = [ "--stdio" ];
        };
        initialization_options = diagnosticOptions;
      };
      languages = lib.mapAttrs (name: _: {
        formatter.external = {
          command = nu;
          arguments = formatArgs ++ [ "{buffer_path}" ];
        };
        format_on_save = "on";
        # Replacing the list drops Zed's default, which turns off
        # typescript-language-server in favour of vtsls.
        language_servers =
          lib.optionals (builtins.hasAttr name scripts) [
            "vtsls"
            "!typescript-language-server"
          ]
          ++ [
            "!eslint"
            "!oxfmt"
            "..."
          ];
      }) languages;
    };
  };

  programs.vscode.profiles.default = {
    extensions = [
      (
        let
          pin = (builtins.fromJSON (builtins.readFile ../../../pins.json)).simple-lsp-client;
        in
        pkgs.vscode-utils.buildVscodeExtension {
          pname = "simple-lsp-client";
          inherit (pin) version;
          vscodeExtPublisher = "wdomitrz";
          vscodeExtName = "simple-lsp-client";
          vscodeExtUniqueId = vscodeClient;
          src = pkgs.fetchurl {
            inherit (pin) url sha256;
          };
        }
      )
    ];
    userSettings = {
      "simpleLspClient.servers".project = {
        cmd = [
          diagnosticServer
          "--stdio"
        ];
        filetypes = lib.attrValues scripts;
        initializationOptions = diagnosticOptions;
        formatting = false;
      };
      "simpleLspClient.formatters".project = {
        cmd = [ nu ] ++ formatArgs ++ [ "\${file}" ];
        filetypes = lib.attrValues languages;
      };
    }
    // lib.genAttrs (map (id: "[${id}]") (lib.attrValues languages)) (_: {
      "editor.defaultFormatter" = vscodeClient;
      "editor.formatOnSave" = true;
    });
  };
}
