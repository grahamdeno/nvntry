#!/usr/bin/env python3
"""NVNTRY privacy guard. Run in CI on every PR.

Promise: no account, no server. The app talks only to the user's own iCloud (CloudKit through
SwiftData) and, when the user turns it on, Apple's weather service. No other network calls,
no analytics, no third-party SDKs.

  python3 -I scripts/privacy_guard.py check     # scan App/ and project.yml
  python3 -I scripts/privacy_guard.py selftest  # prove the rules catch what they should
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

# Each rule: (name, pattern). A match anywhere in app source fails the check.
RULES = [
    ("network session", re.compile(r"\bURLSession\b|\bNSURLConnection\b|\bURLRequest\b")),
    ("low-level networking", re.compile(r"^\s*import\s+(Network|CFNetwork)\b", re.M)),
    ("web view", re.compile(r"\bWKWebView\b|\bSFSafariViewController\b|^\s*import\s+WebKit\b", re.M)),
    ("web address", re.compile(r"https?://", re.I)),
    ("analytics or tracking", re.compile(r"\b(Firebase|Crashlytics|Amplitude|Mixpanel|Segment|AppsFlyer|Adjust|Sentry|TelemetryDeck)\b")),
    ("advertising identifier", re.compile(r"\bASIdentifierManager\b|\bATTrackingManager\b|\badvertisingIdentifier\b")),
    ("package dependency", re.compile(r"^\s*packages\s*:", re.M)),
]

SCANNED = ["App/**/*.swift", "project.yml"]


def violations(text: str):
    found = []
    for name, pattern in RULES:
        for match in pattern.finditer(text):
            line = text.count("\n", 0, match.start()) + 1
            found.append((name, line, match.group(0).strip()))
    return found


def check() -> int:
    problems = []
    for glob in SCANNED:
        for path in sorted(ROOT.glob(glob)):
            text = path.read_text(encoding="utf-8")
            for name, line, snippet in violations(text):
                problems.append(f"{path.relative_to(ROOT)}:{line}: {name}: {snippet}")
    if problems:
        for p in problems:
            print(f"::error::{p}")
        print(f"Privacy guard: {len(problems)} problem(s).")
        return 1
    print("Privacy guard: clean.")
    return 0


def selftest() -> int:
    must_fail = [
        "let s = URLSession.shared",
        "import Network",
        "let u = \"https://example.com\"",
        "import WebKit",
        "Firebase.configure()",
        "ASIdentifierManager.shared()",
        "packages:\n  Foo:",
    ]
    must_pass = [
        "let config = ModelConfiguration(schema: schema, cloudKitDatabase: .private(\"iCloud.com.grahamdeno.nvntry\"))",
        "import SwiftData",
        "Text(\"Network of rooms\")",
    ]
    ok = True
    for sample in must_fail:
        if not violations(sample):
            print(f"::error::selftest: not caught: {sample!r}")
            ok = False
    for sample in must_pass:
        if violations(sample):
            print(f"::error::selftest: false alarm: {sample!r}")
            ok = False
    print("Privacy guard selftest: " + ("passed." if ok else "FAILED."))
    return 0 if ok else 1


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else "check"
    sys.exit({"check": check, "selftest": selftest}.get(command, check)())
