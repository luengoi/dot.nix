{ lib, pkgs, ... }:

let
  statusline = pkgs.writeShellApplication {
    name = "claude-statusline";
    runtimeInputs = [
      pkgs.git
      pkgs.jq
    ];
    text = ''
      input=$(cat)
      dir=$(jq -r '.workspace.current_dir // .cwd // empty' <<<"$input")

      branch=""
      dirty=""
      if [ -n "$dir" ] && git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        branch=$(git -C "$dir" --no-optional-locks branch --show-current 2>/dev/null || true)
        if [ -z "$branch" ]; then
          branch=$(git -C "$dir" --no-optional-locks rev-parse --short HEAD 2>/dev/null || true)
        fi
        if [ -n "$(git -C "$dir" --no-optional-locks status --porcelain 2>/dev/null || true)" ]; then
          dirty="*"
        fi
      fi

      jq -r --arg branch "$branch" --arg dirty "$dirty" '
        def colored($pct; $text):
          if $pct <= 20 then $text
          else
            (
              if $pct <= 40 then "33"
              elif $pct <= 70 then "38;5;208"
              else "31"
              end
            ) as $color
            | "\u001b[\($color)m\($text)\u001b[0m"
          end;

        def window_size:
          if . == null then ""
          elif . >= 1000000 and . % 1000000 == 0 then " (\(. / 1000000)M)"
          else " (\(. / 1000 | floor)K)"
          end;

        (
          "\u001b[38;2;217;119;87m\ue28c  \(.model.display_name // .model.id // "?")\u001b[0m"
          + (if .effort.level then " (\(.effort.level))" else "" end)
        ) as $model
        | (
            .context_window.used_percentage as $pct
            | if $pct == null then null
              else colored($pct; "\uf15c \($pct | floor)%") + (.context_window.context_window_size | window_size)
              end
          ) as $context
        | (
            [
              (.rate_limits.five_hour.used_percentage as $pct | if $pct == null then empty else colored($pct; "5h:\($pct | floor)%") end),
              (.rate_limits.seven_day.used_percentage as $pct | if $pct == null then empty else colored($pct; "7d:\($pct | floor)%") end)
            ]
            | if length == 0 then null else join(" ") end
          ) as $limits
        | (
            .workspace.current_dir // .cwd
            | if . == null then null
              elif . == $ENV.HOME or startswith($ENV.HOME + "/") then "\uf4d3  ~" + ltrimstr($ENV.HOME)
              else "\uf4d3  \(.)"
              end
          ) as $dir
        | [
            $model,
            (
              (.worktree.name // .workspace.git_worktree) as $worktree
              | if $worktree and $branch != "" then "\uf013 \($worktree) (\($branch)\($dirty))"
                elif $worktree then "\uf013 \($worktree)"
                elif $branch != "" then "\uec6f \($branch)\($dirty)"
                else empty
                end
            ),
            (
              (.cost.total_lines_added // 0) as $added
              | (.cost.total_lines_removed // 0) as $removed
              | if $added == 0 and $removed == 0 then empty
                else "\u001b[32m+\($added)\u001b[0m/\u001b[31m-\($removed)\u001b[0m"
                end
            ),
            $context,
            $limits,
            $dir
          ]
        | map(select(. != null))
        | join(" | ")
      ' <<<"$input"
    '';
  };
in
{
  programs.claude-code = {
    enable = true;
    settings = {
      attribution = {
        commit = "";
        pr = "";
      };
      theme = "dark";
      model = "opus";
      autoMemoryEnabled = false;
      statusLine = {
        type = "command";
        command = lib.getExe statusline;
      };
    };
  };
}
