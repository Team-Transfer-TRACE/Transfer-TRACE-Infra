#!/usr/bin/env python3
"""Create or validate the existing GCS bucket used for Terraform state."""

import argparse
import json
import subprocess
import sys
import urllib.parse
import urllib.request


def gcloud(*args, check=True):
    result = subprocess.run(
        ["gcloud", *args], text=True, capture_output=True, check=False
    )
    if check and result.returncode:
        raise RuntimeError(result.stderr.strip() or result.stdout.strip())
    return result


def field(data, *names):
    for name in names:
        if name in data:
            return data[name]
    return None


def describe_bucket(bucket, *, check=True):
    return gcloud(
        "storage", "buckets", "describe", bucket, "--raw", "--format=json", check=check
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project_id", help="GCP project ID")
    parser.add_argument("bucket_name", help="Globally unique state bucket name")
    parser.add_argument("--location", default="ASIA-NORTHEAST3")
    args = parser.parse_args()
    bucket = f"gs://{args.bucket_name}"

    gcloud("services", "enable", "storage.googleapis.com", f"--project={args.project_id}")
    project = json.loads(
        gcloud("projects", "describe", args.project_id, "--format=json").stdout
    )
    project_number = str(field(project, "projectNumber", "project_number"))

    description = describe_bucket(bucket, check=False)
    if description.returncode:
        if "404" not in description.stderr and "not found" not in description.stderr.lower():
            raise RuntimeError(description.stderr.strip() or description.stdout.strip())
        gcloud(
            "storage", "buckets", "create", bucket,
            f"--project={args.project_id}", f"--location={args.location}",
            "--uniform-bucket-level-access", "--public-access-prevention",
        )
        gcloud("storage", "buckets", "update", bucket, "--versioning")
        description = describe_bucket(bucket)

    metadata = json.loads(description.stdout)
    iam_config = field(metadata, "iamConfiguration", "iam_configuration") or {}
    uniform = field(iam_config, "uniformBucketLevelAccess", "uniform_bucket_level_access") or {}
    versioning = field(metadata, "versioning") or {}

    if str(field(metadata, "projectNumber", "project_number")) != project_number:
        raise RuntimeError("State bucket belongs to a different GCP project")
    if field(uniform, "enabled") is not True:
        raise RuntimeError("State bucket must have uniform bucket-level access enabled")
    if field(iam_config, "publicAccessPrevention", "public_access_prevention") != "enforced":
        raise RuntimeError("State bucket must enforce public access prevention")
    if field(versioning, "enabled") is not True:
        raise RuntimeError("State bucket must have object versioning enabled")

    policy = json.loads(
        gcloud("storage", "buckets", "get-iam-policy", bucket, "--format=json").stdout
    )
    for binding in policy.get("bindings", []):
        if {"allUsers", "allAuthenticatedUsers"}.intersection(binding.get("members", [])):
            raise RuntimeError("State bucket IAM policy contains a public principal")

    required = {
        "storage.buckets.get",
        "storage.objects.create",
        "storage.objects.get",
        "storage.objects.list",
        "storage.objects.delete",
    }
    token = gcloud("auth", "print-access-token").stdout.strip()
    query = urllib.parse.urlencode({"permissions": sorted(required)}, doseq=True)
    url = f"https://storage.googleapis.com/storage/v1/b/{urllib.parse.quote(args.bucket_name, safe='')}/iam/testPermissions?{query}"
    request = urllib.request.Request(url, headers={"Authorization": f"Bearer {token}"})
    with urllib.request.urlopen(request, timeout=20) as response:
        granted = set(json.load(response).get("permissions", []))
    missing = required - granted
    if missing:
        raise RuntimeError(f"Current gcloud identity lacks bucket permissions: {', '.join(sorted(missing))}")

    print(f"State bucket {bucket} is ready for project {args.project_id}.")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, ValueError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        sys.exit(1)
