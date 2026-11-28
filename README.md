# Mount Leeway

Extends the mount cast bar slightly so your muscle memory can begin moving before the bar completes without canceling your mount.

## How it works

In older versions of WoW (and with spell batching), players had a natural leeway window to begin moving right before a mount cast finished (~90–95% through the bar). On servers without this leeway, starting to move at 95% cancels the cast.

Mount Leeway artificially stretches the visual cast bar by a fraction of a second (default: +0.35s). 
- When your cast bar is at ~90%, the real cast has **already completed** on the server.
- You can move based on your muscle memory, and your character will mount up smoothly without canceling.
- When the mount completes on the server, the cast bar immediately flashes and clears.

## Commands

- `/mountleeway` or `/mlw`: Show current settings and help
- `/mlw <seconds>`: Change leeway offset (e.g. `/mlw 0.35`, `/mlw 0.5`)
- `/mlw toggle`: Enable or disable the addon
- `/mlw test`: Simulate a 3.0s mount cast on screen to test the visual timing
- `/mlw add <id or name>`: Manually whitelist a custom mount spell
- `/mlw list`: List custom added mount spells
