{
  pkgs,
  lib,
  config,
  helpers,
  ...
}:
let
  mergeConfig = helpers.mergeConfig pkgs;
  userdata = "${config.home.homeDirectory}/.t3/userdata";
  profileBin = "${config.home.profileDirectory}/bin";
  # Where the t3-pstack installer keeps the copies T3's agents load.
  t3PstackData = "${config.home.homeDirectory}/.local/share/t3-pstack";

  settings = {
    defaultModelSelection = {
      instanceId = "claudeAgent";
      model = "claude-opus-5-6";
      options = [
        {
          id = "effort";
          value = "medium";
        }
      ];
    };
    # When Claude's limit runs out, the thread carries on with Gemini, at the
    # model and level gemini-review-run reviews with.
    fallbackModelSelection = {
      instanceId = "antigravity";
      model = "gemini-4-neon";
      options = [
        {
          id = "thought_level";
          value = "high";
        }
      ];
    };
    # One step below T3 Code's default of full-access: each provider's own
    # review approves routine actions and still asks before risky ones, as
    # Claude Code's auto mode and codex.nix's auto_review do outside T3 Code.
    # The cost is that a child an agent delegates to its own worktree skips
    # the setup scripts below, which only run for a full-access asker; the
    # t3-delegate skill has the child link the local files itself.
    defaultRuntimeMode = "auto";

    idleCompaction = "beforeCacheExpires";
    compactIdleThreads = true;
    threadGroupsEnabled = true;
    sidebarAutoSettleOnMerge = false;

    addProjectBaseDirectory = "${config.home.homeDirectory}/ghq";
    ghqCloneLayout = true;

    # Worktrees always land in ~/.t3/worktrees/<repo>/<branch>; T3 Code has no
    # per-repository location setting.
    defaultThreadEnvMode = "worktree";
    branchNamingMode = "semantic";
    branchNamePrefix = "11gather11";
    removeAgentCreditsOnMerge = true;
    defaultAutoPull = true;
    reviewGuidesEnabled = true;

    # `storageCleanup` is the global policy the settings UI edits; a top-level
    # `worktreeCleanup` would override it wholesale, so it is cleared to keep a
    # single source of truth.
    storageCleanup = {
      worktreeKeepWhen = "uncommitted-changes";
      worktreeAfterDays = 2;
      worktreeSettledAfterDays = 1;
      worktreeOnMerge = true;
      worktreeOnDelete = true;
      worktreeUnchanged = true;
      browserArtifactsAfterDays = 30;
      logsAfterDays = 30;
    };
    worktreeCleanup = null;

    # T3 Code runs only the first script with runOnWorktreeCreate, so all of a
    # new worktree's preparation is one script (home-darwin/worktree-setup.nix).
    # With projectSettingsFolded it applies to every project.
    defaultProjectScripts = [
      {
        id = "worktree-setup";
        name = "Worktree setup";
        command = ''worktree-setup "$T3CODE_WORKTREE_PATH" "$T3CODE_PROJECT_ROOT"'';
        icon = "configure";
        runOnWorktreeCreate = true;
        async = false;
      }
    ];
    projectSettingsFolded = true;

    # The agents' versions come from Nix, so upstream update notices are noise.
    enableProviderUpdateChecks = false;

    enableDeviceSupport = true;
    enableAgentDeviceAccess = true;

    defaultTheme = "catppuccin";

    # Labs betas; linking needs `linkedEnvironmentsEnabled` on at both ends.
    guestSharingEnabled = true;
    linkedEnvironmentsEnabled = true;

    # The profile's binaries rather than a PATH lookup, which a self-updating
    # install elsewhere could shadow. T3 Code rejects the whole settings.json
    # when an instance lacks `driver`, and can persist the resolved binary path
    # as the label, so both are pinned.
    providerInstances = {
      claudeAgent = {
        driver = "claudeAgent";
        enabled = true;
        displayName = "Claude";
        usageAccess = "allowed";
        config = {
          binaryPath = "${profileBin}/claude";
          homePath = config.home.sessionVariables.CLAUDE_CONFIG_DIR;
        };
        # t3-pstack loads only in the agents T3 starts; the copy is laid out by
        # agent-skills.nix's install step.
        environment = [
          {
            name = "CLAUDE_CODE_PLUGIN_DIRS";
            value = "${t3PstackData}/plugin";
          }
        ];
      };
      codex = {
        driver = "codex";
        enabled = true;
        displayName = "Codex";
        usageAccess = "allowed";
        config = {
          binaryPath = "${profileBin}/codex";
          homePath = "${config.home.homeDirectory}/.codex";
          # Installed disabled, so it loads only here.
          launchArgs = "-c plugins.t3-pstack@t3-pstack.enabled=true";
        };
      };
      # Its limits come from `agy usage` run on the instance's sign-in, which
      # T3 Code opens only with usage access allowed; without it Limits stays
      # empty. Gemini's allowance is shared with kirinuki, so delegation needs
      # to see it.
      antigravity = {
        driver = "antigravity";
        enabled = true;
        displayName = "Antigravity";
        usageAccess = "allowed";
        # agy 1.5.23+ keeps a Google sign-in in the shared macOS Keychain
        # whenever it is unlocked, ignoring the variables T3 Code sets, so the
        # instance has no sign-in file and Limits reports it signed out. This
        # is the variable agy now reads; drop it once T3 Code sets it itself
        # (pingdotgg/t3code#41973, #49713).
        environment = [
          {
            name = "AGY_CLI_FORCE_FILE_TOKEN_STORAGE";
            value = "1";
          }
        ];
        config.binaryPath = "${profileBin}/agy";
      };
      # Grok Build runs through the Cursor SDK and needs no CLI; T3 Code still
      # names its driver `cursor`.
      cursor = {
        driver = "cursor";
        enabled = true;
        displayName = "Grok Build";
        usageAccess = "allowed";
      };
    };
  };

  # Desktop-only preferences live apart from the server settings.
  fontFamily = "PlemolJP Console NF";
  clientSettings = {
    confirmQuit = "direct";
    notificationMode = "notifications-and-sound";
    inAppNotificationsEnabled = true;
    sidebarWorkingShelfEnabled = true;
    boringSidebarEnabled = true;
    boringSidebarMultilineRows = true;
    threadPopoutWindowsEnabled = true;
    language = "ja";
    panelAnimationDurationMs = 0;
    mathRenderingEnabled = true;
    openThreadsAtLastUserMessage = false;
    sidebarThreadGroupTint = true;
    usageLimitsShowUsed = false;
    fontSizeInterface = 13;
    fontSizePrompt = 12;
    fontSizeCode = 12;
    fontSizeTerminal = 12;
    # An empty family is T3 Code's own default.
    fontFamilySans = "";
    fontFamilyComposer = fontFamily;
    fontFamilyCode = "";
    fontFamilyTerminal = fontFamily;
  };

  # The iPad and iPhone come in through T3 Connect, with Tailscale Serve kept as
  # a fallback route: it gives the Mac an HTTPS address on the tailnet and
  # proxies it to loopback, so the server never listens on the LAN.
  # darwin-system/t3code.nix blocks the port there too. Serve stays off 443
  # because the macOS Tailscale app then holds 443 on every interface, which
  # local dev proxies need.
  desktopSettings = {
    serverExposureMode = "local-only";
    tailscaleServeEnabled = true;
    tailscaleServePort = 10443;
  };

  # Only the bindings that differ from T3 Code's defaults. A user rule for a
  # command replaces every default for that command, and T3 Code backfills the
  # defaults of all other commands on startup. It has no unbind syntax, so
  # `when = "false"` disables a command: mod+enter alone sends, or steers while
  # a turn runs.
  keybindings =
    map
      (command: {
        key = "mod+alt+enter";
        inherit command;
        when = "false";
      })
      [
        "composer.sendBackground"
        "composer.sendAndNewThread"
      ];

  json = name: value: (pkgs.formats.json { }).generate "t3code-${name}" value;

  # Leave the account choice to T3 Code once configured. Declaring it in
  # settings would make merge-config overwrite edits on every switch.
  bootstrapOnePassword = helpers.writeNu pkgs "t3code-bootstrap-one-password" ''
    def unconfigured [target: path] {
        let settings = open --raw $target | from json --strict
        let providers = $settings.secretProviders? | default {}
        if "1password" in $providers or ($providers | values | any {|p| $p.kind? == "one_password" }) {
            return null
        }
        $settings
    }

    def main [target: path, op: path = "/usr/local/bin/op"]: nothing -> nothing {
        if (unconfigured $target) == null or not ($op | path exists) { return }

        let accounts = try {
            let result = ^$op account list --format=json | complete
            if $result.exit_code == 0 { $result.stdout | from json --strict }
        } catch { null }
        let account = match $accounts {
            [{account_uuid: $id}] if ($id | describe) == "string" and $id =~ '^[A-Za-z0-9]{26}$' => $id
            _ => { return }
        }

        let settings = unconfigured $target
        if $settings == null { return }
        let provider = {kind: one_password, label: "1Password", config: {account: $account}}
        let tmp = mktemp --tmpdir-path ($target | path dirname) "settings.json.XXXXXX"
        $settings | upsert secretProviders."1password" $provider | to json --indent 2 | save --force $tmp
        mv --force $tmp $target
    }
  '';

  # "Publish agent activity", without which T3 Connect delivers no push
  # notifications. T3 Code has no settings key for it and keeps it among its
  # secrets, compared byte for byte, so no trailing newline.
  publishAgentActivity = pkgs.writeText "t3code-publish-agent-activity" "true";

  # keybindings.json is a list, which merge-config would replace whole. The
  # existing rules for each declared command go and the declared ones join
  # the rest, as a user rule shadows that command's defaults in T3 Code.
  mergeKeybindings = pkgs.writeShellApplication {
    name = "t3code-merge-keybindings";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      target="$1"
      declared="$2"
      if [ ! -f "$target" ]; then
        jq . "$declared" > "$target"
        exit 0
      fi
      tmp="$(mktemp "$target.XXXXXX")"
      jq -s '(.[1] | map(.command)) as $d | [.[0][] | select(.command as $c | $d | index($c) | not)] + .[1]' \
        "$target" "$declared" > "$tmp"
      mv "$tmp" "$target"
    '';
  };
in
{
  home = {
    # Relay client for T3 Connect tunnels; declared here so T3 Code finds it on
    # PATH instead of downloading its own binary.
    packages = [ pkgs.cloudflared ];

    # T3 Code's own switches for its usage events and relay traces, beside the
    # managed policy in darwin-system/t3code.nix. The policy already turns both
    # off for the server and the desktop app; these keep them off for a server
    # or `t3` CLI started outside the app, which reads only its environment.
    # session-variables.nix also publishes them to launchd, where the app,
    # started from the Dock, picks them up.
    sessionVariables = {
      T3CODE_TELEMETRY_ENABLED = "false";
      T3CODE_OTEL_SDK_DISABLED = "true";
      DO_NOT_TRACK = "1";
    };

    # Merged rather than linked: the app rewrites these files itself (window
    # bounds, and the same keys from its settings UI), which would replace a
    # store symlink and break the next switch. Read when the app starts.
    activation.writeT3codeSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      $DRY_RUN_CMD ${mergeConfig} ${lib.escapeShellArg "${userdata}/settings.json"} ${json "settings.json" settings}
      $DRY_RUN_CMD ${bootstrapOnePassword} ${lib.escapeShellArg "${userdata}/settings.json"}
      $DRY_RUN_CMD ${mergeConfig} ${lib.escapeShellArg "${userdata}/client-settings.json"} ${json "client-settings.json" clientSettings}
      $DRY_RUN_CMD ${mergeConfig} ${lib.escapeShellArg "${userdata}/desktop-settings.json"} ${json "desktop-settings.json" desktopSettings}
      $DRY_RUN_CMD ${lib.getExe mergeKeybindings} ${lib.escapeShellArg "${userdata}/keybindings.json"} ${json "keybindings.json" keybindings}
      $DRY_RUN_CMD install -d -m 700 ${lib.escapeShellArg "${userdata}/secrets"}
      $DRY_RUN_CMD install -m 600 ${publishAgentActivity} ${lib.escapeShellArg "${userdata}/secrets/cloud-publish-agent-activity.bin.tmp"}
      $DRY_RUN_CMD mv -f ${lib.escapeShellArg "${userdata}/secrets/cloud-publish-agent-activity.bin.tmp"} ${lib.escapeShellArg "${userdata}/secrets/cloud-publish-agent-activity.bin"}
      $DRY_RUN_CMD mkdir -p ${lib.escapeShellArg "${userdata}/themes"}
      $DRY_RUN_CMD install -m 644 ${./t3code-catppuccin.json} ${lib.escapeShellArg "${userdata}/themes/catppuccin.json.tmp"}
      $DRY_RUN_CMD mv -f ${lib.escapeShellArg "${userdata}/themes/catppuccin.json.tmp"} ${lib.escapeShellArg "${userdata}/themes/catppuccin.json"}
    '';
  };
}
