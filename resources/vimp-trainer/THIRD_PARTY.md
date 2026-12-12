# Third-party notices

## ViceHook (ViceMenu)

https://github.com/0x000NULL/vicehook, `menu/menu.cpp`. Used for: which natives do each thing and with what
values (fast run, stamina, super jump, wanted level, engine power, boost, doors, locks, lights, rain, wind, the
weather and loadout names), rewritten in Lua in `client.lua` and `config.lua`.

```
MIT License

Copyright (c) 2026 Ethan Aldrich

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

The MIT License covers ViceHook's own code. data/ and the generated
sdk/inc/natives.h are under CC BY 4.0: see NOTICE.md.
```

Also `data/vehicles.lua` and `data/looks.lua`, and `data/weapons.lua` from `menu/weaponlist.h`: generated from `menu/spawnlist.h` (commit f08ca1f) by
`tools/gen_data.py`; changed: written as Lua tables, only the vehicles and the looks kept.

## Kerosene

https://github.com/ACDevkit/Kerosene, `data/locations.txt` (commit e185d44). Used for: `data/locations.lua`, the
named places with their regions and categories; changed: sorted by name and written as a Lua table.

```
MIT License

Copyright (c) 2026 ACDevkit and the Kerosene contributors (https://github.com/ACDevkit/Kerosene, https://kerosene.gg)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## GTA VI Landmarks Data

The positions in `data/locations.lua` are "GTA VI Landmarks Data" by gtadb.org and contributors,
https://map.gtadb.org, licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Changes: Kerosene
reformatted them, added regions and categories and kept only places with a position; here they are sorted by name.
