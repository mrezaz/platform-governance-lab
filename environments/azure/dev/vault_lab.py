"""Manual operator actions. The sole Terraform input written is the probe name."""

import argparse
import http.client
import json
import re
import secrets
import shutil
import subprocess
import sys
import time
from pathlib import Path


SETTINGS = Path("kan19-probe.auto.tfvars.json")


def command(tool, *args):
    return subprocess.run(
        [shutil.which(tool) or tool, *args], check=True, capture_output=True
    ).stdout


def azure(*args):
    return json.loads(command("az", *args, "--only-show-errors", "-o", "json"))


def vault_request(method, name):
    vault = json.loads(Path("kan19.auto.tfvars.json").read_bytes())["key_vault_name"]
    if not re.fullmatch(r"kv-ai-dev-[0-9a-f]{12}", vault) or not re.fullmatch(r"probe-[0-9a-f]{24}", name):
        sys.exit("Unexpected lab settings")
    resource = azure("keyvault", "show", "-g", "rg-ai-dev", "-n", vault)
    if resource["properties"]["vaultUri"].rstrip("/") != f"https://{vault}.vault.azure.net":
        sys.exit("Unexpected vault endpoint")
    token = azure("account", "get-access-token", "--resource", "https://vault.azure.net")["accessToken"]
    conn = http.client.HTTPSConnection(vault + ".vault.azure.net", timeout=20)
    body = None
    if method == "PUT":
        body = json.dumps({"value": secrets.token_urlsafe(32), "attributes": {"exp": int(time.time()) + 7200}})
    try:
        conn.request(method, f"/secrets/{name}?api-version=7.4", body,
                     {"Authorization": "Bearer " + token, "Content-Type": "application/json"})
        response = conn.getresponse()
        if response.status != 200:
            sys.exit(f"Operator {method} failed (HTTP {response.status})")
        return json.loads(response.read())
    finally:
        conn.close()


def verify(name):
    group = ["-g", "rg-ai-dev", "-n", "aci-ai-dev-vault-probe"]
    aci = azure("container", "show", *group)
    container = aci["containers"][0]
    current = container["instanceView"]["currentState"]
    print("Container state:", current["state"], "exit:", current.get("exitCode"))
    if current["state"] != "Terminated" or current.get("exitCode") != 0:
        sys.exit("Expected successful termination")
    identity = azure("identity", "show", "-g", "rg-ai-dev", "-n", "id-ai-dev-vault-reader")
    assigned = aci["identity"]["userAssignedIdentities"]
    if (aci["identity"]["type"] != "UserAssigned" or len(assigned) != 1
            or next(iter(assigned)).casefold() != identity["id"].casefold()
            or next(iter(assigned.values()))["clientId"] != identity["clientId"]
            or next(iter(assigned.values()))["principalId"] != identity["principalId"]
            or aci.get("ipAddress") or container.get("ports") or aci["restartPolicy"] != "Never"):
        sys.exit("Unexpected identity, networking or restart policy")
    logs = command("az", "container", "logs", *group, "--container-name", "probe", "--only-show-errors")
    state = command("terraform", "state", "pull")
    value = vault_request("GET", name)["value"].encode()
    if value in logs or value in state or re.search(rb"eyJ[\w-]+\.eyJ[\w-]+\.[\w-]+", state):
        sys.exit("Sensitive material detected")
    expected = ["PASS managed identity GET 200", "PASS managed identity PUT 403 ForbiddenByRbac"]
    if logs.decode().strip().splitlines() != expected:
        sys.exit("Unexpected output. Logs suppressed.")
    resources = json.loads(state)["resources"]
    if any(r["type"] == "azurerm_key_vault_secret" for r in resources):
        sys.exit("Unexpected secret resource")
    group_state = next(r for r in resources if r["type"] == "azurerm_container_group")
    attrs = group_state["instances"][0]["attributes"]
    spec = attrs["container"][0]
    if (attrs.get("image_registry_credential") or spec.get("secure_environment_variables")
            or spec["environment_variables"] != {"CLIENT_ID": identity["clientId"],
                                                 "VAULT_NAME": json.loads(Path("kan19.auto.tfvars.json").read_bytes())["key_vault_name"],
                                                 "SECRET_NAME": name}):
        sys.exit("Unexpected credential or environment settings")
    print(*expected, sep="\n")
    print("PASS log allowlist, state secret and token checks, identity and container settings")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["seed", "verify", "delete"])
    action = parser.parse_args().action
    if action == "seed":
        if SETTINGS.exists():
            sys.exit("Existing probe settings. Refusing to reseed.")
        name = "probe-" + secrets.token_hex(12)
        vault_request("PUT", name)
        with SETTINGS.open("x", encoding="ascii") as output:
            json.dump({"probe_secret_name": name}, output)
        print("Disposable secret seeded. Only its name was saved.")
    else:
        name = json.loads(SETTINGS.read_bytes())["probe_secret_name"]
        if action == "verify":
            verify(name)
        else:
            vault_request("DELETE", name)
            print("Disposable secret soft-deleted.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        sys.exit(f"Operator stopped ({type(error).__name__}). Details suppressed.")
