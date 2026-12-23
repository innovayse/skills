# Test accounts and test mail

## Before signing in

1. Find the test account in the project's docs or seed data. If there is none → ask; do not create one on a real server.
2. Confirm that the app is the dev variant (`apps <name>`) and that its server is the local or test one.
3. Check from the computer that the sign-in server and the app's API answer, for example `curl -sS -o /dev/null -w '%{http_code}\n' https://api.example.local/health`. A 502 or 503 means that a service behind it is down: start it before touching the phone. A mail app usually needs a mail server too, not only its API.
4. Run `net --host <sign-in host>`; `"points_here"` must be `true` for a local stack.

## Signing in

```bash
scripts/android-ui.py start com.example.app.dev
scripts/android-ui.py tap "Sign in"
scripts/android-ui.py wait "Email"
scripts/android-ui.py type "user@example.test" --into "Email"
printf '%s' "$TEST_PASSWORD" | scripts/android-ui.py type - --into "Password" --test-account
scripts/android-ui.py key enter
scripts/android-ui.py wait "Inbox" --timeout 30
```

- Use the texts of the phone's language, as `tree` shows them.
- The password goes in on stdin from a variable, so it is not in the command line. Do not print it.
- The sign-in page may open in a browser. Chrome's first-run or "save password" question may cover it: `tree` shows it; decline it.
- A page that never returns to the app → the redirect address of this variant is probably not registered at the sign-in server. Look at `log <package>` and the server's log.

## A test mail with an attachment

Send it to the test address through the local mail server, never through a real one:

```bash
curl -sS smtp://localhost:1025 --mail-from sender@example.test --mail-rcpt user@example.test \
  -H "From: sender@example.test" -H "To: user@example.test" -H "Subject: Attachment test 1" \
  -F '=Body text;type=text/plain' -F 'file=@./sample.pdf;encoder=base64'
```

- Use the host and port of the project's mail server. If it asks for a login → add `--ssl-reqd` and `--netrc-file <file>`, so that the password stays out of the command line.
- Exit 0 means that the server took the mail. Then `wait "Attachment test 1" --timeout 60` on the phone, open it and check the file name with `tree`.
- Give each mail its own subject, so that an old one is not taken for the new one.
