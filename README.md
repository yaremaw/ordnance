# Ordnance

A 3D factory game with an orbital camera. You run a modern weapons plant: crates of rifles at first, tanks by the trainload at the end.

Engine: Godot 4.7, GL Compatibility renderer. No plugins.

## Run it

Open the folder in Godot and press F5, or:

```powershell
& "D:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe" --path D:\ordnance
```

The game starts full screen. Turn that off under Settings > Graphics.

Vertical sync is off by default and the frame rate is capped at the monitor's refresh rate. On the Intel HD 620 used for development, sync held the game at 24 fps; without it the game runs normally.

### Graphics settings

On integrated graphics the game starts with Medium quality and the 3D world at 65% of a 1920x1080 screen. The interface is always drawn at full resolution. Medium is the quality the look is tuned for.

Measured on the HD 620 in a 1600x900 window, with other programs running:

| View on Medium | Frame rate |
|---|---|
| Field test, soldier or vehicle | about 30 to 45 fps |
| New factory | about 36 fps |
| Complete late-game factory from far away, the heaviest case | 30 fps, measured before vehicles replaced the conveyors |

If it feels slow, lower Settings > Graphics > 3D resolution first.

## Controls

| Action | Keys |
| --- | --- |
| Turn the view | Right mouse drag, Alt and left drag, Q and E |
| Move | W A S D, arrows, middle mouse drag, or left drag on empty ground |
| Zoom towards the pointer | Mouse wheel |
| Tools and screens | 1 to 0, in dock order |
| Production: flow sheet of every product | P |
| Logistics: sections, connections, vehicles | L |
| Heating pipe | H |
| Flow of goods over the plant, next overlay | G, O |
| Turn a building | R, or keep the left button down while placing and drag |
| Open all roofs | V |
| Pause, slower, faster | Space, comma, period |
| Cancel, then menu | Esc |
| Hide the interface | Tab |
| Help, save | F1, F5 |
| Full screen or window | F11 |

In the field test:

| Action | Soldier | Vehicle |
| --- | --- | --- |
| Move | W A S D, Shift to run | W and S drive, A and D steer, Space brakes |
| Fire | Left mouse | Left mouse |
| Aim, the view reaches towards the sight | Hold the right mouse button | Hold the right mouse button |
| Stance | C crouch, Z lie down, X stand | T sets it upright |
| Weapon | R reload, B fire mode, G grenade | |
| Get in or out | F | F |
| Turn the view | Hold middle mouse or Alt, Q and E | Hold middle mouse or Alt, Q and E |
| Zoom | Mouse wheel | Mouse wheel |
| Back to the factory | Esc | Esc |

## What is in the prototype

**Sandbox.** On the home screen. Everything is unlocked and money never runs out. Start on an empty field or with a finished factory. It has its own save, so it never replaces your company.

**Field test.** Walk the proving ground, or the factory itself, as a rifleman, or drive the truck, the carrier, the self-propelled gun and the tank. The vehicles have an engine with a torque curve, a gearbox, and suspension at every wheel, so obstacles slow them down and make them shift. The live tests of vehicles use the same model.

**Tank proving ground.** On the home screen. A bare grey map with the obstacle course of the factory, steps, a hill, a wall and crates, only for trying out how the tank drives. The T-72 drives there. H takes its body off: first a see-through hull, then none, with the engine, clutch, seven-speed gearbox, steering drums, final drives, torsion bars, wheels and tracks in the open. The gears turn with the true ratio of their teeth. The gun rests straight ahead and does not fire, and there are no effects. W A S D drive, Space brakes, a mouse button or Q and E turn the view, R starts again, V shows the collision shapes, Esc goes back. The tank follows the T-72: 41 t, 780 hp, about 60 km/h. Its tracks lie on the ground between the wheels and carry there too. `ProvingGround.full = true` in `scripts/play/proving_ground.gd` lets the turret turn and the gun fire at targets.

**The land.** Level ground in an endless boreal forest, 1600 x 880 m, with one big lake in the east of it and woods to the horizon on all sides. One gravel road comes out of the west, passes the gate of the works and ends at a clearing with the headquarters: that is all there is at the start. Trees fall for whatever is built, and step aside around the pointer while a tool is in hand. The bed of an old railway lies in the north; its rails appear with the first Railway Station, with a loading road, a stabling road and signals (`scripts/data/rails.gd`, `scripts/world/rail_view.gd`). Trains come out of the haze and go back into it; how they pull, brake and knock together is in `scripts/sim/trains.gd`. The shape of all this is in `scripts/data/geo.gd`.

**Story.** Spring 1992. You buy a run-down works in the woods: an office, a supply shed, a hangar where rifles are made by hand, and a cracked road. From there the company grows in five sizes: workshop, local company, national supplier, continental power, world leader. Each size needs sales, reputation and workers, and opens new buildings, products and customers. There are no missions.

**Buildings.** More than forty, from a 6 m transformer kiosk to the large assembly hall. They may stand anywhere on free land and line up with a street when one is near (Ctrl keeps them free). They only work once a road passes them. Goods find their way by themselves between buildings on the same roads, and a small workshop can be rebuilt as a bigger one. Some have a rule of their own:

| Building | Its mechanic |
| --- | --- |
| Raw Materials Yard | Choose what to import. Prices change daily |
| Machine Shop, Engine Works | Three paces. Rushing wears the machines out |
| Chemical Plant | Can explode. Needs distance or careful running |
| Munitions Plant, Vehicle Assembly, Shipyard | Several products on one line, with changeover time |
| Foundry | The furnace has to stay hot |
| Warehouse | Hub that feeds every connection leaving it |
| Truck Depot | Needs a road to the forest road. Upgrades add lorries |
| Railway Station | Stands at the track. Upgrades allow heavier loads |
| Transit Store | At the track near the station: it holds 50% more and loads crates 40% faster |
| Crane Yard | At the track near the station: guns and vehicles are loaded twice as fast, one more flat wagon |
| Engine Shed | At the track near the station: the next train follows sooner |
| Power Plant | Can be boosted for double fuel |

**Connections.** There is no grid. Buildings stand at any angle, and you place every pylon of a power line yourself. Goods move on wheels: pick Connect, click the building that sends and the one that receives. The preview shows the way, the loading bays, any road that is missing and the price. A vehicle comes with it, and clicking the same pair again adds one more.

**Sections.** Every facility belongs to a section such as Materials, Munitions, Small Arms, Artillery, Armour or Logistics. A new building joins the nearest section of its kind or opens a new one. Signs at the buildings show the names. Under Logistics you rename them, and a building can be moved to another section in its own panel.

**Vehicles.** They are bought for a connection and cost money every day:

| Vehicle | Carries | Good for |
| --- | --- | --- |
| Electric forklift | 1 pallet of light goods | Short runs |
| Diesel forklift | 2 pallets, also castings and engines | The usual choice for materials |
| Telehandler | 3 pallets on a long boom | Heavy goods over longer ways |
| Heavy forklift | 4 pallets of castings or engines | Big flows of heavy goods |
| Tugger train | 4 pallets of light goods on two trailers | Steady supply over long ways |
| Flatbed truck | 8 pallets, or a howitzer | Any distance. A mobile crane at each end loads it |

Finished vehicles drive to the Railway Station by themselves. Lorries of the Truck Depot back into their own stalls.

**Loading bays.** Forklifts take pallets from a roller table in front of a hatch, tuggers stop beside low rollers, trucks back in next to two roller lanes and a mobile crane. Bays find their own place at the walls that face a road. Click one to see its connection. Vehicles keep to the right, turn only as tight as the real machine can, and wait for each other at junctions and bays.

**Roads.** Three shapes: straight (two clicks), curve (start, bend, end) and flowing (every piece goes on smoothly from the last). `C` changes the shape. Guides catch round angles, the ends of other roads and lines that go on from them; `Shift` switches them off while held, and `Ctrl+Z` takes the last piece back. Roads join by themselves: a road that meets or crosses another one, or the highway, makes a junction. A 90 degree turn stays a square corner. Buildings put down near a road line up beside it.

Bends have a radius of at least 12 m and corners are rounded by themselves. Roads meet at 40° or more, and junctions lie at least 12 m apart. Flowing pieces turn as tightly as allowed and then run straight to the mouse. The hint at the mouse says why a road is refused.

There are three surfaces. Repairs are paid for every metre that is driven, and heavier vehicles wear a road more:

| Surface | Price per metre | Good for |
| --- | --- | --- |
| Gravel | $40 | First and quiet roads. Forklifts lose up to half their speed, a telehandler only a tenth. Traffic makes it expensive |
| Asphalt | $140, with the Truck Depot | Busy roads. Full speed on wheels, few repairs, but tracks tear it up |
| Concrete slabs | $300, with Vehicle Assembly | The way of the tanks to the station. No harm from tracks, wheels are 12% slower |

`Replace` lays another surface on a road and takes off half the price of the old one. It shows what the repairs cost a day now and afterwards. Roads that come with a connection are gravel. Vehicles choose the way that is quickest for them, and tanks avoid asphalt.

**Improvements.** Every product has three stats with five levels. An upgrade stays on paper until that model passes a live test. Clients may ask for a minimum stat, or an arctic or desert finish.

**Proving ground.** You draw the area yourself. The permit limits its size and the number of structures, and distance improves the test data. Tests run live in the world.

**Workers.** One headcount, three wage levels, overtime, and a morale list that shows every cause.

**Events.** Fourteen, each with two choices.

**Delivery.** Crates go by lorry or train, guns and vehicles by train.

## Project layout

```
scripts/data/defs.gd      all balance numbers, campaign and event text
scripts/data/fleet.gd     the vehicles of the plant: size, load, price
scripts/sim/              the rules; runs without any scene. transport.gd, lanes.gd, traffic.gd: vehicles inside the plant
scripts/play/             field test: soldier, vehicles, weapon effects
scripts/world/            3D view of the simulation, camera, mouse tools
scripts/ui/               theme, HUD, panels, dialogs, home screen
scripts/autoload/         settings, sound, saves and time
shaders/                  ground, roads, water, sky, building surfaces, windows, foliage
tools/blender/            generates every model and thumbnail
tools/textures/           generates the textures
tools/audio/              generates every sound
tests/                    campaign bot and screenshot scenarios
```

The simulation never touches the 3D view. The view listens to its signals. To change the balance, edit `defs.gd` and run the bot.

## Tests

`style` shows the illustrated look (a factory, a tank, a lorry, forest and road, close and from the usual distance; `OLD=1` without it, `PAINT=`, `INK=`, `COLOUR=` … try other values of `shaders/screen.gdshader`), `waters` takes pictures of the small lakes, rivers and bogs (`Geo.PONDS`, `RIVERS`, `BOGS`) and says how long the land takes to build, `handover` opens every panel for every company size, `village` takes pictures of the small works, and `tests/make_demo.gd` builds the ready-made plant again. The campaign bot below still plays the old missions and does not work until it is rewritten:

```powershell
& "D:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --headless --path D:\ordnance -s tests/campaign_bot.gd
```

The surfaces of the roads are put together by `python tools/textures/make_roads.py` from nine photographed grounds of
[Poly Haven](https://polyhaven.com/textures) (CC0, 2K JPG: colour, normal and displacement). The originals are not in the
repository: the head of the script names them and the variable `ORDNANCE_PHOTOS` says where they are.

Screenshot scenarios play the real game with mouse events. Names are the files in `tests/scenarios`. `play` goes through the first directive and a field test, `build` checks every tool and the camera, `roads` the road tool and hundreds of random junctions, `range` runs the live tests, `logistics` runs a whole plant for 20 days and checks that goods arrive, that no vehicle gets stuck, slides or touches anything, that loads never jump, and that saves work in the middle of a drive, `drive` sends the vehicles over the obstacle course. `proving` tries the tank on the grey map and checks speed, brakes, climbing, parking, collisions, that tracks stay above the ground and that gears mesh (`FULL=1` takes the whole tank and adds the gun). `gfx` and `parade` show the scenery and the vehicles, `fps` measures the frame rate, `cpu` the script time per picture and per tick in a full factory (works with `--headless`), and the environment variable `BEST=1` selects the highest settings:

```powershell
& "D:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --path D:\ordnance -s tests/shots.gd -- --windowed-test D:\Temp play
```

Games from before the small start are not opened any more. Their files stay on disk.

## Rebuild the models

```powershell
& "D:\blender.exe" -b --factory-startup -P D:\ordnance\tools\blender\build_models.py -- tank --no-thumbs
```

Leave the name out to rebuild all of them, which takes about ten minutes. Add `--no-thumbs` to skip the menu pictures.

The Site Office is not built there: it comes from a model made with Tripo, `source/tripo/office_cartoon.glb` (not in the
repository), a plaster and brick office of about 19,000 triangles. `tools/blender/tripo_office.py` sets it straight,
straightens the cornice on the back and both ends, takes Tripo's ragged main roof away and builds it again clean (straight
slopes, evenly spaced standing seams, hip and ridge caps, a dark board along the eave, its own strip of the picture),
keeping Tripo's gable over the door, the chimney and the vent, takes out faces that lie on other faces
(they flicker), draws dark lines along its edges and hollows into its picture like those of the log house, gives the back
and both ends windows like those on the front, closes the holes in the walls and puts its textures into
`assets/textures/baked/` (shaders/baked.gdshader), in about a minute and a half. A model of millions of triangles, like the log house
`main_office.glb` before it, is cut to 20,000 and baked, in about five minutes. That log house is the Log House now, a
home for 24 (`assets/models/log_house.glb` and `assets/textures/baked/log_house_*`, kept as they were made):

```powershell
& "D:\blender.exe" -b --factory-startup -P D:\ordnance\tools\blender\tripo_office.py
```

With `-- --again` at the end it starts from the `.blend` it saved last time and only exports again, in seconds, without
baking. After either, run Godot once with `--headless --import`, or the game keeps showing the old model.

The textures come from a few scripts. The roads (see above), the bark of the trees and the surfaces of buildings and vehicles need
photographs. The latter are 18 materials of [ambientCG](https://ambientcg.com) (CC0), put together by `tools/textures/scan_surfaces.py`,
which names them. They are not in the repository either.

```powershell
python D:\ordnance\tools\textures\make_textures.py
```

`make_flora.py`, `make_smoke.py` and `make_flash.py` in the same folder make the foliage, the particles and the muzzle flash.

The branches and the bark are made of scanned trees of [Poly Haven](https://polyhaven.com/models) (CC0). `tools/blender/twig_scans.py`
turns them into pictures of whole branches, and its head and that of `make_flora.py` name the files. The scans are not in the repository.

## Not done yet

- No controller support and no key rebinding.
- One map and one proving ground at a time.
- Exported builds need `*.dat` added to the export filter, or the home screen shows an empty field instead of the demo factory.
