# vanta-scrapyard

The scrapyard for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-scrapyard.

- **The wanted list:** Turner's Auto Wrecking in Sandy Shores wants 40 different car models at a time, picked by
  the server and renewed every hour. Check it at the board (a Vanta UI panel with search); it's also texted to your
  phone (vanta-phone).
- **Scrapping:** drive a wanted car into the yard and press `[E]` from the driver's seat. After about half a
  minute the car is gone and you get materials (metal scrap, plastic, copper, iron, aluminium, steel, glass, and
  sometimes rubber). Each model can be scrapped once per list; one car a minute per player.
- Players' own cars (`player_vehicles`) can't be scrapped unless `Config.AllowOwned` is on.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core) and [oxmysql](https://github.com/overextended/oxmysql)
- [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory)
- Optional: [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target) for the board (the default; `[E]`
  without it), vanta-phone (the list by text)

## Installation

Put this folder in your `resources` directory and add, after `vanta-core` and `vanta-inventory`:

```cfg
ensure vanta-scrapyard
```

It also answers to the `qb-scrapyard` name. Settings are in `config.lua` (yards, list size and refresh, time,
cooldown, rewards, the model pool).

## Security

The server owns the wanted list and every payout. A client only asks to scrap the car it is driving, and the
server checks that car itself:

- the player is its driver, its model is on the current list, and it is inside the yard's drop-off box;
- it isn't in `player_vehicles` (plate looked up on the server), unless `Config.AllowOwned`;
- the time (picked by the server; a finish that comes early is refused), one car per player per minute, and one
  player per car;
- at the finish: the same car (net id, plate and model), still in the yard and still wanted, with the player
  beside it. Then the server deletes the car, takes the model off the list and pays from `Config.Rewards`.

The list board only answers players standing at it.

### Changes from qb-scrapyard

- **Cars could be scrapped anywhere:** `qb-scrapyard:server:ScrapVehicle` paid materials for any wanted model the
  player was driving, wherever they were on the map, as soon as the event was sent (no yard, no time).
- **Players' cars could be scrapped for materials:** the owner check was only asked by the client; the payout event
  itself never looked at `player_vehicles`.
- **The car was deleted by the client**, so a cheat could take the materials and keep driving the car.
- **Any client could ask whether any plate belongs to a player** (`qb-scrapyard:checkOwnerVehicle`).
- `Config.Vehicles` had gaps (47, 49-57), so `#Config.Vehicles` was unreliable and the list could hold `nil`
  entries; 'stanier' was listed twice. The pool is now a plain list and the wanted list has no repeats.
- Every drop-off box got its own ComboZone (so prompts fired several times) and each `[E]` press could start
  another key-listener thread. Replaced PolyZone, progressbar and the qb-phone mail with Vanta prompts, a timer, a
  Vanta UI list and a vanta-phone text. Non-English locales were dropped (the texts changed).

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (49 checks: the old holes (anywhere, owned cars, client-side delete),
the list, the yard box, the driver seat, wanted models, timing, a swapped or moved car, the server-side delete and
payout, the cooldown, one player per car, `Config.AllowOwned`, the list board and every text key).

## Credits

Based on qb-scrapyard by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-scrapyard (see LICENSE).
