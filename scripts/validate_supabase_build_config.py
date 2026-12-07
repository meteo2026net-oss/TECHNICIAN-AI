#!/usr/bin/env python3
"""Validate public Flutter build-time Supabase configuration without logging secrets."""

import os
import re
import sys
from urllib.parse import urlsplit

_HOST = re.compile(r"[a-z0-9-]+\.supabase\.co\Z")
_PREFIX = "sb_publishable_"


def validate(url: str, key: str) -> tuple[bool, str]:
    if not url or url.strip() != url:
        return False, "SUPABASE_URL must be a non-empty URL without surrounding whitespace."
    try:
        parsed = urlsplit(url)
        port = parsed.port
    except ValueError:
        return False, "SUPABASE_URL contains an invalid port or URL authority."
    hostname = parsed.hostname or ""
    if (
        parsed.scheme != "https"
        or not _HOST.fullmatch(hostname)
        or parsed.username is not None
        or parsed.password is not None
        or port not in (None, 443)
        or parsed.path not in ("", "/")
        or parsed.query
        or parsed.fragment
    ):
        return False, "SUPABASE_URL must be an HTTPS Supabase project URL without credentials, custom ports, paths, query, or fragment."
    if (
        not key
        or key.strip() != key
        or any(character.isspace() for character in key)
        or not key.startswith(_PREFIX)
        or len(key) <= len(_PREFIX)
    ):
        return False, "SUPABASE_PUBLISHABLE_KEY must be a non-empty sb_publishable_ key without whitespace."
    return True, "Hosted Supabase build configuration validated; key value is not logged."


def main() -> int:
    url = os.environ.get("SUPABASE_URL", "")
    key = os.environ.get("SUPABASE_PUBLISHABLE_KEY", "")
    if not url and not key:
        print("No hosted Supabase configuration supplied; artifacts will open the setup-required screen.")
        return 0
    valid, message = validate(url, key)
    if not valid:
        print(message, file=sys.stderr)
        return 1
    print(message)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
