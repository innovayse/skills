# Reaching a local server from the phone

Start with `scripts/android-ui.py net --host app.example.local` and go by its answer:

| Answer | Meaning | Do |
|---|---|---|
| `"same_network": false` | The computer and the phone are on different networks | Join the same Wi-Fi, or use USB (below). No DNS setting helps until then |
| `"phone_dns"` holds an old address of the computer | The computer moved to another network or got a new address. The phone now has no working DNS at all | Set the new address, or put DHCP back (below) |
| `"private_dns"` is `hostname` or `opportunistic` | The phone may ask an encrypted DNS server and skip yours | The person turns Private DNS off for the test |
| `"resolves_to": null` | The name is unknown to the phone | Set up a name (below) |
| `"points_here": true` | The name works | If the app still fails, look at the port, the firewall and the certificate |

`computer_address_for_phone` is the address to use below as `IP`.

## USB, when the app can use localhost

```bash
adb reverse tcp:8080 tcp:8080     # localhost:8080 on the phone is this computer
adb reverse --list
adb reverse --remove tcp:8080     # undo
```

No Wi-Fi or DNS is touched, so prefer it. It does not make names resolve. In an emulator, `10.0.2.2` is this computer.

## A name through DNS

1. Run a DNS server on the computer. Port 53 needs administrator rights, so the person starts it:
   ```bash
   sudo dnsmasq --keep-in-foreground --no-resolv --server=1.1.1.1 --no-hosts \
     --listen-address=IP --bind-interfaces --address=/example.local/IP --log-queries
   ```
2. Check it from the computer: `dig +short @IP app.example.local` prints `IP`.
3. Note the phone's current Wi-Fi settings. Open them with `adb shell am start -a android.settings.WIFI_SETTINGS`, then the network's details: IP settings > Static, DNS 1 = `IP`, the other fields unchanged. Work with `tree`, `tap` and `type`.
4. Run `net --host app.example.local` again; it must say `"points_here": true`.

## A name ending in .local

Newer Android versions ask for `.local` names over multicast DNS instead of the Wi-Fi's DNS server. If `dnsmasq` logs no query for the name → announce it from the computer. On a Mac, one command per name, running as long as the test:

```bash
dns-sd -P app-dev _https._tcp local 443 app.example.local IP
dns-sd -G v4 app.example.local     # check; stop with Ctrl-C
```

On Linux: `avahi-publish -a -R app.example.local IP`. A Wi-Fi with client isolation (guest, hotel, office) blocks this and the direct connection too.

## Certificates

A development CA is made anew when its storage is deleted. The phone then holds an old one, and the app reports a certificate error although the name works.

1. Compare the fingerprints of the CA the server uses now and of the copy in the app or on the phone:
   `openssl x509 -in ca.crt -noout -fingerprint -sha256 -enddate`
2. If they differ → export the CA again and replace the copy, the project's way.
3. Who trusts what:
   - Chrome and sign-in tabs trust a CA the person installs in the phone's security settings.
   - Native app code trusts user CAs only when a debug `network_security_config` allows it.
   - Flutter's own HTTP client has its own rules: give the CA to a `SecurityContext` in the dev build.
4. NEVER turn certificate checks off in the app instead, and never put a dev CA in a release build.

## Putting the Wi-Fi back

Do this at the end, and before the computer leaves the network: a phone whose DNS points to an absent computer looks as if it had no internet.

1. In the same Wi-Fi details set IP settings back to DHCP and save.
2. Run `net --host google.com`: `phone_dns` no longer holds `IP`, and `resolves_to` has an address.
3. Turn Private DNS back to what it was, stop `dnsmasq` and `dns-sd`, and run `adb reverse --remove-all` if you added all the entries.
