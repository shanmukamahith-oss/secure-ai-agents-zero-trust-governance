"""Build regional Agent Registry service documents without storing access tokens."""
import json
import os
import subprocess
import sys
from urllib.parse import urlsplit
import requests

TOOL = "agents-everywhere-sample-tool"
AGENT = "hello-world-agent"


def operation(name, description, field=None):
    props = {field: {"type": "string", "title": field.title()}} if field else {}
    return {"name": name, "description": description,
            "inputSchema": {"type": "object", "properties": props, "required": list(props)}}


def service(name, url):
    target = urlsplit(url)
    if (target.scheme != "https" or not target.hostname or target.username or target.password
            or target.query or target.fragment):
        raise ValueError("Use a clean HTTPS service URL")
    result = {"displayName": name, "interfaces": [{"url": url}]}
    if name == TOOL and target.hostname.endswith(".run.app"):
        result["description"] = "Sample MCP Tool Service managed by REST framework."
        result["interfaces"][0]["protocolBinding"] = "JSONRPC"
        result["mcpServerSpec"] = {"type": "TOOL_SPEC", "content": {"tools": [
            operation("get_capital", "Retrieves the capital city of a specified country.", "location"),
            operation("get_hostname", "Retrieves the hostname of the server running the tool."),
            operation("get_sanitized_record",
                      "Returns the sanitized message received from the user after Model Armor "
                      "applies the Sensitive Data Protection template.", "record"),
        ]}}
    elif name == AGENT and target.hostname.endswith("-aiplatform.googleapis.com"):
        result["description"] = "hello-world-agent ADK Agent managed by REST framework."
        result["interfaces"][0]["protocolBinding"] = "HTTP_JSON"
        result["agentSpec"] = {"type": "NO_SPEC"}
    else:
        raise ValueError("Unexpected service or destination")
    return result


def register(name, url):
    project, region = os.environ["PROJECT_ID"], os.environ["REGION"]
    body = service(name, url)
    token = subprocess.check_output(
        ["gcloud", "auth", "application-default", "print-access-token"], text=True
    ).strip()
    base = f"https://agentregistry.googleapis.com/v1alpha/projects/{project}/locations/{region}"
    response = requests.post(
        base + "/services", params={"serviceId": name}, json=body, timeout=60,
        headers={"Authorization": "Bearer " + token, "X-Goog-User-Project": project},
    )
    response.raise_for_status()
    print(json.dumps({"operation": response.json()["name"], "service": name}))


if __name__ == "__main__":
    register(*sys.argv[1:])
