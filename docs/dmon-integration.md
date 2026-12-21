# Connect to Dmon Linux

[Dmon](https://github.com/ravindran-dev/Dmon) and Dmon Plus are maintained in separate repositories. Build the packages from this repo and stage them with Dmon’s existing signing pipeline. Set Dmon’s signing environment as for any other Dmon release, then run `integrations/stage-dmon-repo.sh /path/to/Dmon /path/to/Dmon/linux/out`. This stages the package pair and calls Dmon’s existing `repo.sh build` for package and database signatures. Promotion is performed by Dmon’s release pipeline after its VM and ISO checks pass.

The desktop `.desktop` entry makes Dmon Plus searchable through the app launcher. Dmon Plus watches Dmon’s rendered theme tokens at `$XDG_CONFIG_HOME/dmon/theme/tokens.json`, including atomic replacements, and applies the active palette in the open window. If there are no tokens, the desktop uses the current Qt palette. The optional design reference palette applies to the Dmon Plus window. File transfer progress uses the existing Dmon Core `task.begin`, `task.update`, and `task.end` IPC. Session alerts use the existing desktop notification service.

For **Dmon Panel**, merge `/usr/share/dmon-plus/waybar.jsonc` and add `custom/dmon-plus` to the desired group. The tray also offers Open and Discover actions. Build a Dmon SDK widget using `dmon sdk build /usr/share/dmon-plus/sdk/widget` from a writable copy of that folder. The widget uses the local D-Bus backend via the CLI and shows connected device counts and actual reported battery levels.

For **Dmon Files** using Thunar, create a custom action named **Send to Device** with command `dmon-plus %F`, configured for regular files. The equivalent action stanza is installed as `/usr/share/dmon-plus/dmon-plus-thunar.xml`. Choose a recipient in the Dmon Plus window. Android folders that a paired phone explicitly shares open as a local SSHFS mount when SSHFS is installed.

The command works directly as `dmon-plus-cli`. The Bash integration at `/usr/share/dmon-plus/dmon-plus.bash` also enables `dmon plus` in Bash sessions that source it. `integrations/dmon-cli.patch` adds the native `dmon plus` alias to the system CLI for the next Dmon integration release.
