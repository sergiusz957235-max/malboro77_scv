# my_housing

Import `migrations/001_house_keys.sql` once after the core schema to enable
persistent MLO key sharing. MLO properties are configured in `config.lua` with
`isMLO = true`, an exterior `doorCoords`, and interior `stashCoords` and
`wardrobeCoords`; replace the White Mansion example coordinates with the
coordinates from your map.
