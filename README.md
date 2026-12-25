# dotfiles

zsh, Vim, tmux, Starship and Claude Code configuration, managed with [chezmoi](https://www.chezmoi.io/).

## Installation

```sh
sh -c "$(curl -fsLS get.chezmoi.io/lb)" -- init --apply gmasse
```

Requirements:

- `zsh`, `vim`, `tmux`
- `jq`: `chezmoi apply` fails without it, since it merges the Claude Code settings
- a terminal with true colour and a [Nerd Font](https://www.nerdfonts.com/), for the theme and the prompt, status line and airline symbols

## Everyday commands

```sh
chezmoi diff        # preview what apply would change
chezmoi update      # pull this repository and apply
chezmoi apply -R    # also download the externals again now
```

## Claude Code

### Instructions: `~/.claude/CLAUDE.md`

Two files, one managed and one owned by each machine:

- `~/.claude/conventions.md` holds the shared conventions. chezmoi rewrites it on every apply, so edit
  [`dot_claude/conventions.md`](dot_claude/conventions.md) in this repository, not the deployed copy.
- `~/.claude/CLAUDE.md` comes from [`dot_claude/create_CLAUDE.md`](dot_claude/create_CLAUDE.md). The
  `create_` prefix makes chezmoi write it only when it is missing, so after that the file belongs to the
  machine. Its initial content is a Claude Code import of the conventions:

  ```markdown
  @~/.claude/conventions.md
  ```

Then, on each machine:

| Need | Edit `~/.claude/CLAUDE.md` to |
|---|---|
| The shared conventions only | keep it as created |
| Extra rules for this machine | keep the import, add the rules below it |
| A managed policy (such as `/etc/claude-code/CLAUDE.md`) already brings the conventions | replace the import with a comment, so they are not loaded twice |

Never leave the file empty or whitespace-only: chezmoi treats it as missing, removes it, and creates it
again with the import.

A machine whose `~/.claude/CLAUDE.md` predates this setup keeps it untouched: replace its content once.

### Settings: `~/.claude/settings.json`

[`dot_claude/modify_settings.json.tmpl`](dot_claude/modify_settings.json.tmpl) merges
[`claude-managed.json`](claude-managed.json) into the existing file with `jq '. * $managed'`:

- Keys absent from `claude-managed.json` are kept, so settings changed in Claude Code itself (model,
  plugins…) survive an apply.
- Managed keys win on every apply. Change them in `claude-managed.json`, not with `/config`.
- Arrays are replaced, not merged. A local entry in `permissions.allow` or `permissions.deny` is dropped
  on the next apply. Add shared rules to `claude-managed.json`, project rules to the project's
  `.claude/settings.local.json`.
- The merge never deletes. Removing a key from `claude-managed.json` leaves it on every machine where it
  was applied; delete it there by hand.
- `attribution` with empty strings turns off the `Co-Authored-By` trailer and the PR attribution line.

`claude-managed.json` is listed in [`.chezmoiignore`](.chezmoiignore): the script reads it from the source
directory and chezmoi never copies it to `$HOME`. Any other repository-only file at the root needs the same
entry.

### Status line: `~/.claude/statusline.sh`

`claude-managed.json` points `statusLine` at [`dot_claude/statusline.sh`](dot_claude/statusline.sh): the
folder relative to the project, the branch and its state, the lines Claude added and removed this session,
the model with fast mode and effort, and the context used.

```text
edgevision/src    dev ✓    +247 -89    Fable 5.1 ⚡ (high)    █████░░░░░ 47.2 %
```

- Branch state: `✓` clean, `●` staged, `!` modified, `?` untracked, `✗` conflicted, `⇡`/`⇣` ahead/behind.
- Colours come from the terminal's 16-colour palette, so they follow its light or dark theme, as Claude
  Code's `auto` theme does. The context turns yellow from 50 % and red from 80 %.
- It works with or without [Orca](https://github.com/stablyai/orca): when
  `~/.orca/agent-hooks/claude-statusline.sh` exists, the script forwards its input to it, so Orca keeps its
  usage feed. Orca rewrites any `statusLine` whose command names that path, so keep the path inside the
  script, never in the command.
- Orca only writes its script while it owns the slot. On a machine where this status line was applied
  before Orca's first run, Orca polls usage instead. To restore the feed, delete `statusLine` from
  `~/.claude/settings.json`, start Orca once, then run `chezmoi apply`.

### Project template

`~/.claude/templates/CLAUDE.md` is a skeleton for a project's own `CLAUDE.md`: copy it into the project and
fill in the placeholders.

## zsh

- `NO_CLOBBER` is on: `>` refuses to overwrite an existing file, use `>|`. It is off when `$CLAUDECODE` is
  set, because Claude Code's shell would otherwise keep the old contents.
- `mv`, `cp` and `ln` ask before overwriting.
- Every `*.zsh` file in `~/.config/zsh/aliases/` is sourced: add a file there for new aliases.
- Every `*.plugin.zsh` under `~/.config/zsh/plugins/` is sourced, except fast-syntax-highlighting, which
  must come last and is loaded on its own at the end.
- When `ssh` exits, it turns off the terminal modes a remote program may have left on (mouse reporting,
  focus events, bracketed paste) and shows the cursor again.
- A command typed with a leading space is not saved in the history. Up and Down search the history for
  the text already typed.
- `~/.zshrc.local`, if it exists, is sourced last and is not managed by chezmoi: put settings that
  belong to one machine there, such as the Android SDK, Android Studio's Java or VS Code's `code`.

## tmux

- The prefix is `Ctrl+Space`, not `Ctrl+B`.
- `prefix r` reloads the configuration, `prefix Enter` enters copy mode, where `v`, `V`, `Ctrl+V` and `y`
  select and copy as in Vim.
- Splits open in the current pane's directory.
- True colour reaches the terminal whatever its `TERM`. Panes get `COLORTERM=truecolor`, which ssh does not
  forward, and `CLAUDE_CODE_TMUX_TRUECOLOR=1`: without both, Claude Code drops to 256 colours inside tmux and
  its theme comes out slightly off. Shells opened before a reload keep the old environment: open a new pane
  or window.
- The CPU and RAM modules of the status bar come from [`~/.tmux/scripts/usage.sh`](dot_tmux/scripts/executable_usage.sh):
  two processes per refresh, so a Raspberry Pi can afford them. On Linux it reads `/proc` with shell
  builtins; the CPU is the busy share since the previous refresh, every 15 seconds. The icon turns yellow
  from 30 % CPU or 50 % RAM, and the module red from 80 %.
- Extended keys reach applications that ask for them, so Shift+Enter makes a new line in Claude Code. tmux
  enables them only for an outer terminal whose `TERM` starts with `xterm` (Ghostty's `xterm-ghostty`
  included), and sends them in CSI u format from tmux 3.5.

### Command state in the window list

```text
0 zsh ✗    1 zsh ✓ 󰂞    2 zsh ✗ 󰂞    3 sleep ●
```

- `●` running, `✓` succeeded, `✗` failed or interrupted. Like the command name, the symbol follows the
  window's active pane. zsh reports each command to tmux with OSC 133 sequences; a tmux too old to have
  `#{pane_command_status}` shows no symbol.
- `󰂞` marks a window whose bell rang while it was out of sight, whichever pane rang, until you visit it. zsh
  rings when a command ends in such a window, never in the one on screen.
- tmux passes every bell on to the terminal, which decides what to do with it: Ghostty makes no sound by
  default. Silence other terminals in their own settings. Vim and zsh do not beep on typing errors.
- tmux keeps escape sequences it does not know, desktop notifications included, from the terminal. The
  commands in `_tmux_passthrough_commands`, in [`dot_zshrc`](dot_zshrc), may bypass it while they run,
  including when `fg` resumes them. Whatever they display can then reach the terminal, and replace the
  clipboard for instance: keep out `ssh`, `cat` and others that show content you do not control. Only the
  first word of the command line counts, so `VAR=x claude` gets no bypass.

## Prod and staging servers

A server says it is prod or staging in `~/.config/deploy-env`, a file chezmoi does not manage, holding `prod`
or `staging`:

```sh
echo prod > ~/.config/deploy-env
```

- tmux: the session module, at the right of the status bar, takes vermilion for prod or amber for staging:
  its icon on the solid colour, the session name in that colour on a tint of it, then a `PROD` or `STAGING`
  tag. While the prefix is down, the whole module turns that colour on black. Windows and the rest of the bar
  keep their colours. tmux reads the file itself, so a tmux started by ssh's `RemoteCommand` follows it too;
  after a change, reload with `prefix r`.
- Starship: zsh exports the file's content as `DEPLOY_ENV`, which the Edgeweave theme reads. The hostname
  takes the same colour, and outside tmux a `PROD` or `STAGING` badge opens the prompt; inside tmux the status
  bar carries the signal. Shells already open keep the value they started with.
- Without the file, or with any other content, nothing changes: delete it to go back.

## Externals

The Starship binary, the zsh, Vim and tmux plugins and the Edgeweave theme are chezmoi externals,
declared in [`.chezmoiexternal.toml.tmpl`](.chezmoiexternal.toml.tmpl) and downloaded again every 7 days.

- Directories declared with `exact = true` are reset to the archive content: local edits there are lost.
- `catppuccin/tmux` is pinned to the release the Edgeweave tmux colours are written for. Renovate
  opens a pull request for each new release ([`.github/renovate.json`](.github/renovate.json)): merge it
  once the brand repository supports that release, that is, once its `palette.toml` names it. The brand
  repository runs the check, so this one has no CI for it.
- Starship lands in `~/.local/bin`, which comes first in `$PATH`.

## CI

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on every pull request and every push to `main`:

- On Ubuntu and macOS, `chezmoi apply` with the externals, over a Claude Code `settings.json` that has a
  local key and a local permission. A second apply must change nothing (`chezmoi verify`), the merge must
  keep the key and drop the permission, and zsh, Vim, tmux and the status line must start without an
  error or a warning.
- shellcheck on every `sh` and `bash` script. It does not read zsh: starting zsh covers those files.
- actionlint and zizmor on the workflows, gitleaks on the whole history.

Dependabot updates the actions. Renovate only handles the Catppuccin pin (`enabledManagers`), since
Dependabot cannot read a version inside a chezmoi URL. chezmoi and the Docker images are pinned in the workflow by hand: update a
version together with its checksums or digest.

Every Monday, the apply job runs again with the latest chezmoi instead of the pinned one, checked against
its release's checksums file. A new machine installs the latest, so a failure there means a release
breaks the dotfiles: fix them before bumping the pin. A pass means the pin can move to that release.
GitHub mails the failure to whoever last changed the schedule, and disables it after 60 days without
activity in the repository.

`.github/` needs no `.chezmoiignore` entry: chezmoi skips every source file starting with a dot.
