"""Manual KAN-18 probe. Run from the dev directory with a disposable reader app."""

import datetime as dt
import http.client
import json
import re
import secrets
import shutil
import subprocess
import time
from pathlib import Path
from urllib.parse import urlencode
from uuid import UUID


def azure(*args):
    result = subprocess.run(
        [shutil.which("az") or "az", *args, "--only-show-errors", "-o", "json"],
        capture_output=True, check=True,
    )
    return json.loads(result.stdout)


def request(host, method, path, token=None, body=None):
    # No redirects, response logging, command-line credentials or value files.
    headers = {}
    if token:
        headers["Authorization"] = "Bearer " + token
    if isinstance(body, dict):
        headers["Content-Type"] = "application/json"
        body = json.dumps(body)
    elif body:
        headers["Content-Type"] = "application/x-www-form-urlencoded"
    connection = http.client.HTTPSConnection(host, timeout=30)
    try:
        connection.request(method, path, body, headers)
        response = connection.getresponse()
        return response.status, json.loads(response.read() or b"{}")
    finally:
        connection.close()


def reader_token(app, tenant):
    graph = azure("account", "get-access-token", "--resource", "https://graph.microsoft.com/")["accessToken"]
    path = "/v1.0/applications/" + str(UUID(app["id"]))
    expires = dt.datetime.now(dt.timezone.utc) + dt.timedelta(minutes=10)
    status, credential = request("graph.microsoft.com", "POST", path + "/addPassword", graph, {
        "passwordCredential": {"displayName": "kan18-probe", "endDateTime": expires.isoformat()}
    })
    if status != 200:
        raise SystemExit(f"Temporary reader credential failed (HTTP {status})")
    try:
        form = urlencode({
            "grant_type": "client_credentials", "scope": "https://vault.azure.net/.default",
            "client_id": app["appId"], "client_secret": credential["secretText"],
        })
        for _ in range(8):
            status, result = request("login.microsoftonline.com", "POST",
                                     f"/{tenant}/oauth2/v2.0/token", body=form)
            if status == 200:
                return result["access_token"]
            time.sleep(5)
        raise SystemExit(f"Reader authentication failed (HTTP {status})")
    finally:
        status, _ = request("graph.microsoft.com", "POST", path + "/removePassword",
                            graph, {"keyId": credential["keyId"]})
        if status != 204:
            raise SystemExit("Credential removal failed. Remove the disposable app immediately.")
        print("Temporary app credential removed.")


def main():
    settings = json.loads(Path("kan18.auto.tfvars.json").read_text(encoding="utf-8-sig"))
    vault = settings["key_vault_name"]
    if not re.fullmatch(r"kv-ai-dev-[0-9a-f]{12}", vault):
        raise SystemExit("Expected a disposable KAN-18 vault.")
    tenant = UUID(azure("account", "show")["tenantId"])
    sp = azure("ad", "sp", "show", "--id", str(UUID(settings["reader_object_id"])))
    app = azure("ad", "app", "show", "--id", str(UUID(sp["appId"])))
    if app["displayName"] != "kan18-reader-" + vault[-12:] or app["passwordCredentials"] or app["keyCredentials"]:
        raise SystemExit("Expected a dedicated credential-free lab app.")
    reader = reader_token(app, tenant)
    operator = azure("account", "get-access-token", "--resource", "https://vault.azure.net")["accessToken"]
    host = vault + ".vault.azure.net"
    path = "/secrets/probe-" + secrets.token_hex(12) + "?api-version=7.4"
    value = secrets.token_urlsafe(32)
    status, _ = request(host, "PUT", path, operator, {
        "value": value, "attributes": {"exp": int(time.time()) + 900}
    })
    if status != 200:
        raise SystemExit(f"Operator write failed (HTTP {status})")
    print("Operator write HTTP 200.")
    try:
        status, result = request(host, "GET", path, reader)
        if status != 200 or not secrets.compare_digest(value, result["value"]):
            raise SystemExit(f"Reader comparison failed (HTTP {status})")
        print("Reader GET HTTP 200, value matched.")
        status, result = request(host, "PUT", path, reader, {"value": secrets.token_urlsafe(32)})
        code = result.get("error", {}).get("innererror", {}).get("code")
        if status != 403 or code != "ForbiddenByRbac":
            raise SystemExit(f"Expected an RBAC denial, received HTTP {status}")
        print("Reader PUT HTTP 403 ForbiddenByRbac.")
    finally:
        status, _ = request(host, "DELETE", path, operator)
        if status != 200:
            raise SystemExit(f"Probe deletion failed (HTTP {status})")
        print("Operator soft-deleted the probe.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        raise SystemExit(f"Probe stopped ({type(error).__name__}). Response details suppressed.") from None
