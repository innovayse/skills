#!/usr/bin/env python3
"""Verify an HMAC-SHA256 webhook signature against a raw body file (offline check)."""
import argparse, hashlib, hmac, os, sys, time


def main():
    p = argparse.ArgumentParser(
        description="Compute HMAC-SHA256 over the RAW request body and compare to a received signature. "
        "Secret is read from an env var, never from argv."
    )
    p.add_argument("body_file", help="file with the exact raw bytes received")
    p.add_argument("--signature", required=True, help="received signature value (hex or base64; 'sha256=' prefix allowed)")
    p.add_argument("--secret-env", default="WEBHOOK_SECRET", help="env var holding the secret (default WEBHOOK_SECRET)")
    p.add_argument("--timestamp", help="timestamp header value (unix seconds); signed payload becomes '<ts>.<body>'")
    p.add_argument("--tolerance", type=int, default=300, help="max allowed clock skew seconds when --timestamp is given")
    a = p.parse_args()

    secret = os.environ.get(a.secret_env)
    if not secret:
        print("error: env var %s is empty" % a.secret_env, file=sys.stderr)
        return 2
    body = open(a.body_file, "rb").read()
    payload = body
    if a.timestamp:
        try:
            skew = abs(time.time() - int(a.timestamp))
        except ValueError:
            print("error: timestamp must be integer seconds", file=sys.stderr)
            return 2
        if skew > a.tolerance:
            print("FAIL: timestamp outside tolerance (%ds > %ds)" % (skew, a.tolerance))
            return 1
        payload = a.timestamp.encode() + b"." + body
    mac = hmac.new(secret.encode(), payload, hashlib.sha256)
    sig = a.signature.split("=", 1)[1] if a.signature.startswith("sha256=") else a.signature
    import base64
    ok = hmac.compare_digest(mac.hexdigest(), sig) or hmac.compare_digest(base64.b64encode(mac.digest()).decode(), sig)
    print("OK: signature matches" if ok else "FAIL: signature mismatch (check raw body bytes, secret, header format)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
