#!/usr/bin/env python3
"""Validate Nexus Leo frontend selectors/labels before applying Kubernetes YAML.

Unlike kubectl client dry-run, this checks the cross-resource contracts between
Deployment Pod template, Deployment selector and ClusterIP Service selector.
A failure exits nonzero and blocks the GitHub Actions deployment.
"""
from pathlib import Path
import sys
import yaml

ROOT = Path("infra/gateway/nexus-dev")
DEPLOYMENT = ROOT / "02-nexus-web-deployment.yaml"
SERVICE = ROOT / "03-nexus-web-service.yaml"


def fail(message):
    print(f"::error::{message}", file=sys.stderr)
    raise SystemExit(1)


def mapping(value, description):
    if not isinstance(value, dict) or not value:
        fail(f"{description} must exist and contain at least one key/value")
    return value


def read_resource(path, expected_kind):
    try:
        obj = yaml.safe_load(path.read_text(encoding="utf-8"))
    except (OSError, yaml.YAMLError) as error:
        fail(f"Cannot load {path}: {error}")
    if not isinstance(obj, dict) or obj.get("kind") != expected_kind:
        fail(f"{path} must define a {expected_kind}")
    if obj.get("metadata", {}).get("namespace") != "nexus-dev":
        fail(f"{path}: metadata.namespace must be nexus-dev")
    return obj


def validate():
    deployment = read_resource(DEPLOYMENT, "Deployment")
    service = read_resource(SERVICE, "Service")

    if deployment["metadata"].get("name") != "nexus-web-deploy":
        fail(f"{DEPLOYMENT}: metadata.name must be nexus-web-deploy")
    if service["metadata"].get("name") != "nexus-web":
        fail(f"{SERVICE}: metadata.name must be nexus-web")
    if service.get("spec", {}).get("type", "ClusterIP") != "ClusterIP":
        fail(f"{SERVICE}: Service type must be ClusterIP for IP target mode")

    spec = mapping(deployment.get("spec"), "Deployment.spec")
    pod_template = mapping(spec.get("template"), "Deployment.spec.template")
    pod_metadata = mapping(pod_template.get("metadata"), "Deployment.spec.template.metadata")
    pod_labels = mapping(pod_metadata.get("labels"), "Deployment Pod template labels")
    selector = mapping(spec.get("selector"), "Deployment.spec.selector")
    match_labels = mapping(selector.get("matchLabels"), "Deployment.spec.selector.matchLabels")
    service_selector = mapping(service.get("spec", {}).get("selector"), "Service.spec.selector")

    for description, labels in [
        ("Deployment selector", match_labels),
        ("Pod template labels", pod_labels),
        ("Service selector", service_selector),
    ]:
        if labels.get("app") != "nexus-web":
            fail(f"{description}: app: nexus-web must be present")

    for key, value in match_labels.items():
        if pod_labels.get(key) != value:
            fail(f"Deployment selector mismatch: {key}={value!r} not found in Pod template labels")

    for key, value in service_selector.items():
        if pod_labels.get(key) != value:
            fail(f"Service selector mismatch: {key}={value!r} not found in Pod template labels")

    containers = mapping(pod_template.get("spec"), "Pod spec").get("containers")
    if not isinstance(containers, list) or not containers:
        fail("Deployment must contain at least one container")
    web = next((x for x in containers if isinstance(x, dict) and x.get("name") == "nexus-web"), None)
    if web is None:
        fail("Deployment must define a container called nexus-web")
    ports = web.get("ports", [])
    if not any(isinstance(p, dict) and p.get("containerPort") == 80 for p in ports):
        fail("Nexus Leo web container must expose port 80")

    svc_ports = service["spec"].get("ports", [])
    if not any(
        isinstance(p, dict) and p.get("port") == 80 and
        (p.get("targetPort", 80) == 80 or
         any(x.get("name") == p.get("targetPort") and x.get("containerPort") == 80
             for x in ports if isinstance(x, dict)))
        for p in svc_ports
    ):
        fail("Service port 80 must target the web container's port 80")

    print("PASS: Nexus Leo Deployment name, Pod labels, Deployment matchLabels,")
    print("      ClusterIP Service selector and port mapping are all valid.")
    print("      Deployment selector:", match_labels)
    print("      Service selector:", service_selector)


if __name__ == "__main__":
    validate()
