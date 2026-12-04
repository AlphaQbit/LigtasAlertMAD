# Optional incident location

The picker is optional. GPS/geofence observations do not become alert coordinates
until **Confirm Location** is pressed. Cancel/back keeps the old confirmation.
Manual pins are not verified GPS; their accuracy is always null. Campus center
is camera context only, never an automatically selected incident location.

## Current renderer: OpenStreetMap, Phases B–D

The picker now uses `flutter_map` 8.3.2 with `latlong2` 0.10.1. For controlled
development it displays street-map raster tiles from
`https://tile.openstreetmap.org/{z}/{x}/{y}.png`, not satellite imagery.
The current renderer does not need a Google Maps key or load the Google SDK.
Launch Chrome with `flutter run -d chrome --web-port=7357`.

Tap to select a draft pin, or drag the selected marker using a mouse or touch.
Marker dragging updates the draft during movement, without panning the map or
emitting a second selection on release. The pointer keeps its original grab
offset; screen-space conversion accounts for map zoom, rotation and world wrap.
The marker's pan recognizer takes precedence only for marker-started drags;
ordinary background map panning stays available. The first finger that grabs the
marker keeps the drag, so an extra finger cannot jump the pin or pan the map.

The retained selection, or otherwise the existing provisional campus center,
sets the initial camera. GPS lookup/cache and selection-revision behavior remain
unchanged. An accepted GPS draft recenters once the map controller is ready;
manual taps/drags update the pin without recentering the camera. Late GPS cannot
replace a manually changed draft. Moving a GPS pin changes its source to manual
and clears accuracy. Neither interaction confirms or sends an alert: Confirm
Location is still required, and picker Cancel/Back keep the previous confirmation.

Controller readiness is distinct from tile-image completion. The existing
15-second initialization deadline now reports missing controller readiness or
slow tiles separately. Failed/slow tiles show a non-blocking warning and leave
the map, taps, current draft, GPS, Confirm and Cancel usable. A tile warning
remains until picker re-entry; one successful tile is not proof that the full
viewport recovered. A synchronous application view-factory failure still shows
the full unavailable fallback; descendant build errors are not globally hidden.

App diagnostics contain fixed categories only. `flutter_map` itself also prints
raw tile exceptions before its callback; that upstream output is not suppressed.
Keep this development tile URL keyless; credentialed providers or URLs containing
private data require a separate logging-boundary review.

Visible linked attribution is provided as **© OpenStreetMap contributors**.
Native tile identification uses the current application ID; browsers supply
their own User-Agent. Follow the [OSM tile policy](https://operations.osmfoundation.org/policies/tiles/):
use HTTPS, preserve browser referrers and caching, and do not bulk-download or
prefetch areas for offline use. Public tiles are best-effort with no SLA and
are not an approved production emergency-service dependency. Approve a suitable
provider before deployment. Automated tests use controlled image providers and
mocked HTTP, never live tiles or emergency alerts.

The Google dependency, loaders, native key configuration and generated
registrations remain in place for the separately approved Phase G. Do not
hand-edit generated registrations. The following Google configuration sections
are historical and do not configure the current picker.

## Legacy Google Chrome configuration (retained for Phase G)

Enable Maps JavaScript API and billing in an approved Google Cloud project.
Use a separate development key restricted to that API and your approved localhost
HTTP referrers on port 7357. Production needs its own HTTPS referrer restrictions
and HTTPS Laravel API/CORS configuration.

In PowerShell, set a restricted key in your process environment without adding it
to source control, then:

```powershell
flutter run -d chrome --web-port=7357 --dart-define="GOOGLE_MAPS_WEB_KEY=$env:GOOGLE_MAPS_WEB_KEY"
```

`GOOGLE_MAPS_WEB_KEY` is explicitly read by the Dart Web SDK loader. This is
**not** automatic substitution into static HTML. Do not add a second Maps script
to `web/index.html`. The picker loads the documented Maps JavaScript SDK lazily,
before constructing GoogleMap. The loader has missing-key, script-error,
authorization-failure and timeout paths; these do not cover every plugin
initialization failure. App startup is independent.
After a failed load, fix configuration/connectivity and reload the app.

Without a key, run `flutter run -d chrome --web-port=7357`: opening the picker
shows the unavailable state. GPS remains optional; Cancel returns to text-only
alert sending. No reverse geocoding, tracking, or automatic POST retries.

Keys passed as build defines are embedded in the application and are **publicly
recoverable**. API/referrer restrictions, billing controls and separate dev/prod
keys are mandatory. Do not put actual keys in documentation, launch configs,
committed scripts, `.env`, or `.vscode`; those paths are not generally ignored.

## Android (configuration prepared, native verification still required)

Enable Maps SDK for Android. In the process that will eventually build/run
Android, supply `GOOGLE_MAPS_ANDROID_KEY` as an environment variable.
`android/app/build.gradle.kts` injects it through the `googleMapsApiKey` manifest
placeholder; no value is committed. A native configuration check prevents map
construction when the key is absent. Do not pass this key through the Web define.

Restrict the Android key to Maps SDK for Android plus the actual application ID
and signing-certificate SHA-1. Use separate dev/prod keys. Current example
application ID and debug release signing are **not production-ready**.
Compiled Android keys are also publicly recoverable.

No Android build/Gradle verification is part of this phase. A later authorized
device build must verify manifest merging, Gradle compatibility, restricted-key
rendering, approximate/precise permissions, disabled services and real GPS.
Review existing Gradle memory limits before attempting that on an 8 GB laptop.

## Other platforms and remaining limits

Native Windows/Linux/macOS show a safe unavailable-map state; use Chrome.
iOS Maps key/SDK configuration is not included; iOS also shows this fallback
until separately configured. The endorsed dependency registration alone does not
verify iOS Maps functionality.

GPS positions are estimates; Maps rendering does not establish physical
presence. Provider terms, emergency/high-risk-use suitability, billing, campus
imagery quality, backend deployment and responder authorization still need
production review. Laravel remains the only API; no direct Supabase connection.

## Local automated verification

```powershell
flutter analyze
flutter test --concurrency=1
```

Unit/widget tests fake the GPS/platform-map boundaries and HTTP transport,
without live Google Maps requests or real emergency alerts.

### Phase 2E.1 failure boundaries

Application-owned failures use the existing unavailable-map message. Diagnostics
contain only a fixed category: `view-factory`, `sdk-prepare`, `sdk-auth`,
`camera-move`, or `readiness-timeout`. Exception values, URLs, keys, coordinates,
user details and alert contents are not included. A terminal failure is reported
once per map instance. The readiness deadline remains 15 seconds.

Tests inject a synchronous application view-factory throw, preparation rejection
and auth callback, and synchronous/rejected camera operations on an already
initialized fake controller. Fake time covers readiness before, at and after
the deadline, late callbacks, and pending work after disposal. A separate
characterization verifies that Flutter still reports descendant build errors;
the factory catch does not contain them.

Real IncidentMap-backed picker/Home tests verify that failure never confirms a
draft, sends an alert, restores cleared coordinates, or replaces a previous
confirmation. Cancel/Back preserve the previous confirmation (or its cleared
state). GPS during fallback and replacement drafts require explicit Confirm.
A disposed picker ignores delayed application selection callbacks.

These tests do **not** reproduce plugin-owned platform-view creation or controller
initialization failures. The installed plugin exposes no complete initialization
error callback; its internal Futures, descendant builds, browser/native runtime
failures and unawaited plugin updates remain outside this local catch.
`maps_sdk_web.dart` has no injectable script/DOM seam and is unchanged: actual
script success/error/auth/timeout event wiring and late script completion are
not verified by the VM tests. Injected preparation errors are not script-error
or plugin-initialization reproductions. Controlled Chrome testing and separately
authorized native verification remain necessary; no complete plugin containment
is claimed.
