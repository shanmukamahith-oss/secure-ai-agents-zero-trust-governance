from registry import AGENT, TOOL, service
from tool_contract import get_capital, get_sanitized_record
from validate import check_intervention, check_redaction
import pytest


def test_registry():
    tool = service(TOOL, "https://sample.run.app")
    tools = tool["mcpServerSpec"]["content"]["tools"]
    assert [(item["name"], item["inputSchema"]["required"]) for item in tools] == [
        ("get_capital", ["location"]), ("get_hostname", []), ("get_sanitized_record", ["record"])
    ]
    assert tool["interfaces"][0]["protocolBinding"] == "JSONRPC"
    agent = service(AGENT, "https://example-aiplatform.googleapis.com/v1beta1/example")
    assert agent["agentSpec"]["type"] == "NO_SPEC"
    assert agent["interfaces"][0]["protocolBinding"] == "HTTP_JSON"


def test_destinations():
    with pytest.raises(ValueError):
        service(TOOL, "https://example.org")
    with pytest.raises(ValueError):
        service(AGENT, "http://example-aiplatform.googleapis.com")


def test_results():
    assert get_capital(" France ") == {"capital": "Paris"}
    assert check_intervention("Content Safety Intervention (HTTP 403)")
    assert not check_intervention("IAM permission denied (HTTP 403)")
    safe = "Record [US_SOCIAL_SECURITY_NUMBER]"
    assert check_redaction(get_sanitized_record(safe)["sanitized_record"])
    assert not check_redaction("No record found")
    dummy = "-".join(["000", "00", "0000"])
    assert not check_redaction(safe + " " + dummy)
    with pytest.raises(ValueError):
        get_sanitized_record(dummy)
