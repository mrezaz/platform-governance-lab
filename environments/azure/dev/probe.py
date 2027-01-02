"""One-shot ACI probe. Never print response bodies or exception text."""

import http.client
import json
import os
import secrets
import signal
import sys
import time
from urllib.parse import urlencode


def request(connection, method, path, headers, body=None):
    try:
        connection.request(method, path, body, headers)
        response = connection.getresponse()
        return response.status, json.loads(response.read())
    finally:
        connection.close()


def run():
    query = urlencode({
        "api-version": "2018-02-01",
        "resource": "https://vault.azure.net",
        "client_id": os.environ["CLIENT_ID"],
    })
    for attempt in range(6):
        try:
            status, result = request(
                http.client.HTTPConnection("169.254.169.254", timeout=5),
                "GET", "/metadata/identity/oauth2/token?" + query, {"Metadata": "true"},
            )
            if status == 200 and result.get("access_token"):
                break
        except (OSError, ValueError, http.client.HTTPException):
            pass
        time.sleep(3)
    else:
        sys.exit("FAIL identity unavailable")

    headers = {"Authorization": "Bearer " + result["access_token"], "Content-Type": "application/json"}
    host = os.environ["VAULT_NAME"] + ".vault.azure.net"
    path = "/secrets/" + os.environ["SECRET_NAME"] + "?api-version=7.4"
    status, result = request(http.client.HTTPSConnection(host, timeout=10), "GET", path, headers)
    if status != 200 or not result.get("value"):
        sys.exit("FAIL secret read")
    print("PASS managed identity GET 200")

    # Same token and same disposable secret. Only an explicit RBAC denial passes.
    status, result = request(
        http.client.HTTPSConnection(host, timeout=10), "PUT", path, headers,
        json.dumps({"value": secrets.token_urlsafe(32)}),
    )
    reason = result.get("error", {}).get("innererror", {}).get("code")
    if status != 403 or reason != "ForbiddenByRbac":
        sys.exit("FAIL expected RBAC denial")
    print("PASS managed identity PUT 403 ForbiddenByRbac")


if __name__ == "__main__":
    signal.alarm(120)
    try:
        run()
    except Exception:
        sys.exit("FAIL probe request")
