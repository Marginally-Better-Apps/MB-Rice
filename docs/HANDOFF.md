# Rice signing handoff

Checked October 4, 2026, America/Chicago.

## Current result

Rice has both required provisioning profiles. They were received through the existing D-Zero handoff server and validated again locally. No further signing files are needed from the account owner for Rice.

Files are outside this repository:

- `/Users/shlok/Projects/d-zero-wallet/certs/rice/Rice.mobileprovision`
- `/Users/shlok/Projects/d-zero-wallet/certs/rice/RiceWidgets.mobileprovision`

Both have trusted Apple signatures, team `KPAFTUKTFY`, the exact app or widget bundle ID, and App Group `group.app.marginallybetter.rice`. Both authorize the local signing identity, SHA-1 `C5289232F9D8048D36E0FA7FEC0346E75CBFAA7F`, and include devices `00008140-001E4D663468801C` and `00008103-0001351426F1001E`.

| Profile | UUID | Expiry, UTC | Devices |
| --- | --- | --- | --- |
| Rice | `c080d878-dcf4-4b42-a8cb-c835ee6cd67e` | 2027-10-04 04:26:33 | 6 |
| Rice Widgets | `a7fd85c9-e631-4eec-817b-1b66cf0bd6aa` | 2027-10-04 04:26:54 | 9 |

## Work completed

- Diagnosed the original profiles selecting certificate `B185E601CAD00B2D6A09227FF6306736D6360264`. Its matching private key was not found in the checked Keychains, including a lookup for a key without an installed certificate.
- Updated the handoff instructions and Rice validator to require the existing local identity. Certificates with identical display names can have different fingerprints.
- Refreshed the server, preserved its secret URL, verified the public page and instructions return HTTP 200, and tied sleep prevention to the server process.
- Revalidated the replacement Rice profiles with the trusted Apple signature checker and the repository checker for both known devices.

## Shared handoff server

D-Zero Wallet is received. Rice is received. Gala's replacement `Gala.mobileprovision` is still missing. Its previously supplied APNs certificate can be reused. Keep the shared server running for Gala.

Current server PID is `90398`, listening on `127.0.0.1:8937`; Tailscale Funnel exposes port `8443`. The private URL and PID are in `/Users/shlok/Projects/d-zero-wallet/certs/handoff.json`. The server closes its own Funnel route after all requests complete or seven days. Other Tailscale routes are preserved.

## Next steps

Done October 4, 2026: `tools/build_signed.sh` archived and signed Rice and Rice Widgets with their separate profiles and the existing Keychain identity. The output is `artifacts/Rice-0.1.0-4-signed.ipa`. Each bundle embeds its own profile UUID. Both signed entitlements carry the team, exact application identifier, `get-task-allow`, and `group.app.marginallybetter.rice`. `codesign --verify --deep --strict` passes. See [BUILD.md](BUILD.md).

Also done October 4: Gala Engine built Rice from `ios-build.sh` and signed and published build 5 at the private Gala install page (`gala publish` prints the URL). The served IPA embeds the Rice and Rice Widgets profiles in their own bundles, carries the App Group in both signed entitlements, and passes strict verification. The delivery expires after 48 hours; rerun `gala build` and `gala publish` to refresh it.

User confirmation October 4: Rice is installed, widget creation and styling work, and a styled Rice widget is visible on their Home Screen. This is user-reported device evidence. Shared-storage diagnostics, update timing, and Lock Screen placement have not been separately checked.

The next requested work is richer widget customization, especially photos. Keep clocks as optional elements. The editor now adds direct photo selection, replacement, crop and zoom, fit mode, rounded/circular frames, borders, full-widget photo backgrounds, rotation, duplication, layer selection, font weights, and two-color gradients with direction controls. Photo and new styling behavior still need a physical-device check after the updated build is installed.

Customization delivery October 4: all 22 unit tests passed on an isolated iOS 26.5 simulator. The project target was restored to iOS 27 and the source build number advanced to 6. The signed archive is packaged as `artifacts/Rice-0.1.0-6-signed.ipa`; Gala published it as build 7. Its current private install URL is in the ignored `.gala/current-publish.json`. The delivery lasts 48 hours. The immediate next device check is Create → Widgets → Add photo, then crop/frame the photo, save, and update the placed widget.

Maestro verified the system photo picker, adding a photo, selecting a circular frame, saving it to the Library, and reopening the saved photo theme. The served build 7 IPA was downloaded as `artifacts/Rice-0.1.0-7-gala.ipa` and its hash, strict signatures, separate embedded profile UUIDs, bundle identifiers, build numbers, and App Group entitlements were verified again. See [EVIDENCE.md](EVIDENCE.md) for simulator captures and remaining device checks.

Do not install with Autoloader. Its signer applies one profile to the whole IPA and would re-sign away these entitlements. Install through Gala, or install the signed app as built with `devicectl` or Xcode. Avoid uninstalling before backing up saved themes.

No private keys, passwords, certificates, provisioning files, or secret handoff URL were copied into this repository.
