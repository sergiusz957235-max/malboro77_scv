# malboro77_scv

Standalone FiveM resources using `my_core`, `ox_lib`, `oxmysql`, and `ox_target`.

## Resources

- `resources/[core]/my_core` — character, money, job, and hunger/thirst state.
- `resources/[core]/my_loading` — the Malboro77 RP loading screen.
- `resources/[core]/my_bridge` — appearance and inventory integration hooks.
- `resources/[assets]/addon_cars` — the eight-car add-on pack.
- `resources/[assets]/addon_clothes` — the civilian clothing pack.
- `resources/[assets]/custom_clothes_template` — a starter clothing resource.
- `resources/[systems]/my_garages` — character-owned vehicles and dealership.
- `resources/[systems]/my_jobs` — employment and courier deliveries.
- `resources/[systems]/my_factions` — character faction membership.
- `resources/[systems]/my_crime` — crime records and police dispatch.
- `resources/[systems]/my_hud` — player status, account balances, and vehicle HUD.
- `resources/[standalone]` — the five third-party runtime dependencies installed
  by the txAdmin recipe.

Use [`recipe.yaml`](./recipe.yaml) in txAdmin to install the server, import the
SQL schema, and download third-party resources. The `addon_vehicles` and
`addon_eup` folders are downloaded during deployment instead of being stored in
this repository. txAdmin must be able to access the project repository through
GitHub for the recipe to download its core and systems resources. The upstream
`ox_inventory` and `illenium-appearance` resources need standalone-compatible
`my_core` adapters.

Admin command permissions are configured in `server.cfg`. Assign trusted
administrators to `group.admin` by adding their license identifier there.

The server license key is loaded from `server.local.cfg`, which is excluded
from Git. Copy `server.local.cfg.example` to `server.local.cfg` on the server
and set `sv_licenseKey` there. Keep the real key out of committed files.

New databases get hunger and thirst columns from `my_core/database.sql`; the
txAdmin recipe also applies the safe, repeatable migration for existing
databases. If setting up manually, run
`resources/[core]/my_core/migrations/001_character_needs.sql` before restarting.