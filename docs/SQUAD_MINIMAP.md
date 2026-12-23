# Squad minimap indicators

The Veyra minimap now shows connected, living teammates using the server-assigned team index.

## Behavior

- The local player's team index is read from the authoritative match welcome/player updates.
- Remote player updates include the server-owned team index and position.
- Only connected, non-eliminated players with the same team index are shown as squad markers.
- Teammates use a mint marker with an "S" label; the local player remains a gold marker with facing direction.
- The minimap shows a small TEAM +N count for visible teammates.
- Disconnected, eliminated, or other-team players are removed from the teammate marker set.
- No enemy markers are exposed by this feature.

## Privacy and authority

The client filters teammate markers using team membership supplied by the server. This is a presentation feature, not a source of authoritative gameplay information. It does not grant extra enemy visibility or reveal positions of players outside the local team.

## Limitations

- Markers are schematic, not distance-limited and not edge-clamped for off-map players.
- There are no voice indicators, teammate health bars, pings, revive markers or squad leader icon yet.
- Team marker updates depend on the current server player-update stream.
- Needs Godot headless validation and Android touch/layout testing.


## Typed pings and direction indicator

- Players cycle between LOCATION, DANGER and LOOT before tapping the minimap.
- The server accepts only these three ping categories and includes the category in the squad-only broadcast.
- The minimap renders each category with a distinct symbol and color.
- A short-lived HUD compass label points toward the latest squad ping and shows approximate distance.
- Ping expiry remains server-timestamp based; the compass clears when the ping expires.
- This is source-level functionality. Verify Godot import, UI layout on phone aspect ratios, and live squad delivery before release.
