# Island kits

Run `tools/client assets` and serve the resulting directory with
`PAWMATE_WORLD=/absolute/path/to/build/clay`. Restart the Go server after
changes. It hashes files at start. Paired clients verify the catalog and
each part before activation. Release starts at the mailbox until a kit or
legacy standalone GLB has loaded. Debug exports embed the same files.

Replace named GLBs in metres with embedded buffers, no external URIs,
up +Y, face +Z. Inviter and Invitee have foot origins and optional Head,
ArmL, ArmR, LegL, LegR pivots. Oak (oak), maple, pine and bare share trunk
origins. Use linear vertex colors with the Matte clay material for seasonal
tint. Other slots are listed in client/world/assets.gd. Total limit 32 MiB.

Edit landscape() in clay.py or provide world.pwi. The four ASCII bytes PWI1
precede 512 radial records in increasing angle from +X toward +Z about
(0,-361) in XZ. Each record holds little-endian float32 lake radius,
coast radius, then 97 evenly spaced heights from lake to sea. Radius
bounds are 60 to 500 metres with at least 40 metres of land. Heights are
0 to 180 metres. Keep the starter yard flat around (0,0) and southern shore
at z=15. Placement uses two-metre cells with level footings, with natural obstacles
reserved separately. Both devices should use the same world revision.
