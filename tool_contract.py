"""Local equivalents of the three sample operations. Use synthetic records only."""
import re
import socket


def get_capital(location: str):
    countries = {"france": "Paris", "india": "New Delhi", "japan": "Tokyo"}
    return {"capital": countries.get(location.strip().casefold())}


def get_hostname():
    return {"hostname": socket.gethostname()}


def get_sanitized_record(record: str):
    if re.search(r"\b\d{3}[- ]?\d{2}[- ]?\d{4}\b", record):
        raise ValueError("Unexpected raw identifier at tool boundary")
    return {"sanitized_record": record}
