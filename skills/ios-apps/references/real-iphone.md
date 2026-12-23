# A real iPhone

From here you can install, start and stop an app on a connected iPhone. Its screen can be neither read nor pressed: the person does that part and tells you, or sends a screenshot.

1. `xcrun devicectl list devices`. State `unavailable` → the person connects and unlocks the phone, and answers "Trust This Computer". Developer Mode must be on (Settings > Privacy & Security).
2. Build for a device with the project's signing: `flutter build ios`, or `xcodebuild -destination 'generic/platform=iOS'`. A signing error → the team, certificate or profile is missing on this Mac; the person decides which to use.
3. Install and start:
   ```bash
   xcrun devicectl device install app --device "<name>" path/Name.app
   xcrun devicectl device process launch --device "<name>" --terminate-existing --console <bundle id>
   ```
   `--console` prints what the app writes to standard output until it ends.
4. "Untrusted Developer" on the phone → the person allows it in Settings > General > VPN & Device Management.
5. To reach a server on this Mac, both must be in the same network, and the phone must know the name: the person sets the Wi-Fi's DNS by hand (Settings > Wi-Fi > the network > Configure DNS) and sets it back to Automatic afterwards. A development CA is installed as a profile and then turned on in Settings > General > About > Certificate Trust Settings.

NEVER uninstall an app from the phone without a yes: its data is lost.
