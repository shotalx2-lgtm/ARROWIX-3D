# ARROWIX 3D

Offline-first 3D arrow puzzle for Android. Arabic/English UI, procedurally generated solvable stages (up to 1000), local progress save, undo, restart, hints, daily coins and rewarded AdMob test integration.

## Build

Use Godot 4.5.2 or compatible. The Android workflow downloads Poing Studios AdMob plugin v5.1.0 and its Android template. The rewarded unit ID in `scripts/main.gd` is Google's official Android test ID. The configured App ID is also Google's test App ID.

Do not publish with test IDs. Before production release, register the app in AdMob and replace the test App ID and rewarded unit ID with your own. A release signing key is also required for a store-ready AAB.
