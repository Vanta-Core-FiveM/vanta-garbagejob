# vanta-garbagejob

The garbage job for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-garbagejob.

- **Routes:** talk to the garbage man at the depot to take a truck (a deposit comes off your bank account) and
  get a route of random stops around the city, each with a few bags.
- **Bags:** park the truck at the bin, grab a bag (a short progress bar) and throw it in the back of the truck.
  Every bag pays a random amount from the config.
- **Paycheck:** bring the truck back and collect your pay from the garbage man. The deposit is refunded when you
  finished the route and the truck is back at the depot. After a route you can start another in the same truck.
- **Cryptosticks:** a chance to find one at each finished stop (optional).
- Uses vanta-target by default, with `[E]` prompts when `UseTarget` is off, and a Vanta UI menu.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core) (the `garbage` job is in its shared jobs)
- Optional: [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target),
  [vanta-vehiclekeys](https://github.com/Vanta-Core-FiveM/vanta-vehiclekeys) (truck keys),
  [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory) (cryptosticks), a fuel resource
  (LegacyFuel, cdn-fuel, ps-fuel or qb-fuel)

## Installation

Put this folder in your `resources` directory and add, after `vanta-core`:

```cfg
ensure vanta-garbagejob
```

It also answers to the `qb-garbagejob` name. Settings are in `config.lua` (deposit, stops, bags, pay per bag,
the anti-cheat distances and times, routes per hour). `/cleargarbroutes [id]` (admin) clears a stuck route.

### For other resources

Nothing to call: the job is self-contained. The server gives the truck keys through vanta-vehiclekeys's
`GiveKeys` export.

## Security

The server owns every route. A client can only ask to start a route, grab a bag, throw it in and get paid:

- **Job and duty:** checked on the server for starting a route and every bag.
- **Where you are:** the server reads your position and the truck's: you must be at the bin to grab a bag, next
  to the truck to throw it in, the truck must be parked at the stop, and you must be at the garbage man to start
  or get paid.
- **Timing:** picking a bag up takes a server-chosen time that is checked when it's thrown in, one bag at a time,
  and the drive between stops can't take less than `Config.MinSecondsBetweenStops`.
- **Counts and pay:** the stops, the bags per stop, the bags done and the pay per bag are all on the server.
  The deposit is taken and refunded by the server, and only for a truck that is really back at the depot.
- **The truck:** spawned by the server (one per route, in a free spot), keys given from the server, deleted when
  you're paid, leave the server or the resource stops.
- **Limits:** `Config.MaxRoutesPerHour` per character, and rate limits on every request.

### Changes from qb-garbagejob

- **Free money by spamming "next stop":** `qb-garbagejob:server:NextStop` took the player's position from the
  client and added a random pay for the stop's bags every time it was called, with no bag count or timing check.
  A cheater could finish any route instantly from anywhere.
- **Unlimited cryptosticks:** the cryptostick was rolled on every `NextStop` call, before any check, even
  without a route.
- **No job check at all:** anyone could start routes and be paid.
- **Free deposit:** the deposit was taken by a separate client event (`payDeposit`) a cheater could skip, and
  starting a route with `continue = true` skipped the money check, but the "deposit" was still refunded
  at the end. The truck never had to come back either.
- The truck model came from the client (`QBCore:Server:SpawnVehicle`) and the keys from the client
  (`vehiclekeys:client:SetOwner`); the server never tracked the truck.
- Bug: the bags of the last stop were never paid. `/cleargarbroutes` errored without an id. Stops could repeat
  within a route and `MaxStops` was random up to every bin in the city. `math.randomseed(os.time())` on every
  route.
- Replaced PolyZone, qb-menu, qb-target and the progressbar with lib/zones.lua, the Vanta UI menu, vanta-target
  and a built-in progress bar. LegacyFuel is no longer required.

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (85 checks: the old holes, starting a route and the deposit, the
server-spawned truck and its keys, bag timing and positions, stops and pay, the paycheck and deposit refund,
routes per hour, failed spawns, full parking, leaving the server, the admin command and every text key).

## Credits

Based on qb-garbagejob by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-garbagejob (see LICENSE).
