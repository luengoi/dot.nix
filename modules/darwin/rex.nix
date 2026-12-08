{
  homebrew = {
    enable = true;
    # Also links the bundled CLI to $HOMEBREW_PREFIX/bin/rex.
    casks = [ "rex-app" ];
  };

  # `rex skill setup` can't write the Claude Code hook itself because
  # home-manager owns ~/.claude/settings.json, so declare it here.
  # Matches what `rex skill setup --agent claude` writes.
  home-manager.sharedModules = [
    {
      programs.claude-code.settings.hooks.SessionStart = [
        {
          hooks = [
            {
              type = "command";
              command = "/bin/sh -c 'rex __internal session-start --agent claude 2>/dev/null || true'";
              timeout = 5;
            }
          ];
        }
      ];
    }
  ];
}
