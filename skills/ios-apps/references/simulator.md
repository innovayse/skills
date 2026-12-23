# What the Simulator needs around the app

`UDID` is the one that `scripts/ios-ui.py check` shows.

## A server on this Mac

The Simulator uses the network and the name lookup of the Mac: `localhost` is the Mac, and names in `/etc/hosts` work. No DNS or Wi-Fi setting is needed.

1. Check from the Mac first: `curl -sS -o /dev/null -w '%{http_code}\n' https://app.example.local/`. A 502 or 503 means that a service behind it is down: start it before you look at the app.
2. If the app reports a certificate error → the Simulator has its own list of trusted certificates. Add the development CA, once per simulator and again after it was erased:
   ```bash
   xcrun simctl keychain UDID add-root-cert ca.crt
   ```
3. If plain `http://` is refused → App Transport Security of the app forbids it; allow it for that host in the debug build only.

Never turn certificate checks off in the app instead.

## Test data

| Need | Command |
|---|---|
| A photo or video in the library | `xcrun simctl addmedia UDID picture.jpg` |
| A push message | `xcrun simctl push UDID <bundle id> payload.json` with an `aps` key in the file |
| A location | `xcrun simctl location UDID set 40.1772,44.5035` |
| Dark or light look | `xcrun simctl ui UDID appearance dark` |
| The app's own files | `xcrun simctl get_app_container UDID <bundle id> data` |

## Permissions

Allow or refuse a permission for a test app without its question: `xcrun simctl privacy UDID grant photos <bundle id>`; also `revoke` and `reset`. Changing one may stop the app. To test the question itself, `reset` it and let the person or the task decide the answer.

## Signing in with a test account

1. Take the account from the project's docs or seed data; if there is none → ask.
2. The password goes in on stdin from a variable, so that it is not in the command line:
   ```bash
   printf '%s' "$TEST_PASSWORD" | scripts/ios-ui.py type - --into "Password" --test-account
   ```
3. A sign-in page in a browser sheet is read by `tree` like the app. A page that never returns to the app → the redirect address of this variant is probably not registered at the sign-in server.
