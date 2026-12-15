"""Check two synthetic responses offline. Never log the original request or body."""
import re
import sys
from pathlib import Path


def check_intervention(body):
    return ("Content Safety Intervention" in body or "blocked by our content filter" in body) and (
        "403" in body or "isError" in body
    )


def check_redaction(body):
    return "[US_SOCIAL_SECURITY_NUMBER]" in body and not re.search(
        r"(?<!\d)\d{3}[- ]?\d{2}[- ]?\d{4}(?!\d)", body
    )


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Supply the content-filter response path and the redaction response path")
    checks = [check_intervention, check_redaction]
    passed = []
    for file, check in zip(sys.argv[1:], checks):
        ok = check(Path(file).read_text())
        print(check.__name__, "PASS" if ok else "FAIL")
        passed.append(ok)
    raise SystemExit(0 if all(passed) else 1)
