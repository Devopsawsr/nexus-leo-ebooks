#!/usr/bin/env bash
# Nexus Leo read-only infrastructure verification.
# Replaces separate infra/terraform/alb-controller-existing Terraform root.
# Does not mutate AWS or Terraform state.
set -euo pipefail

AWS_REGION="${AWS_REGION:-us-east-1}"
CLUSTER_NAME="${CLUSTER_NAME:-nexus-leo-ebooks}"
ROLE_NAME="${CLUSTER_NAME}-aws-load-balancer-controller"
POLICY_NAME="$ROLE_NAME"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
EXPECTED_POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/${POLICY_NAME}"

echo "Verifying Nexus Leo EKS $CLUSTER_NAME in $AWS_REGION (account $ACCOUNT_ID)..."
CLUSTER_JSON="$(aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" --output json)"
STATUS="$(jq -r '.cluster.status' <<<"$CLUSTER_JSON")"
VPC_ID="$(jq -r '.cluster.resourcesVpcConfig.vpcId' <<<"$CLUSTER_JSON")"
ISSUER="$(jq -r '.cluster.identity.oidc.issuer' <<<"$CLUSTER_JSON")"
SUBNETS_JSON="$(jq -c '.cluster.resourcesVpcConfig.subnetIds' <<<"$CLUSTER_JSON")"
[[ "$STATUS" == ACTIVE ]] || { echo "::error::EKS is not ACTIVE: $STATUS"; exit 1; }
[[ "$VPC_ID" != null && -n "$VPC_ID" ]] || { echo "::error::EKS VPC ID missing"; exit 1; }
[[ "$ISSUER" == https://* ]] || { echo "::error::EKS OIDC issuer missing"; exit 1; }

DEFAULT_VPC="$(aws ec2 describe-vpcs --region "$AWS_REGION" \
  --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text)"
[[ "$VPC_ID" == "$DEFAULT_VPC" ]] || {
  echo "::error::Nexus Leo lab EKS VPC $VPC_ID != default VPC $DEFAULT_VPC"; exit 1;
}

mapfile -t SUBNET_IDS < <(jq -r '.[]' <<<"$SUBNETS_JSON")
(( ${#SUBNET_IDS[@]} >= 2 )) || { echo "::error::EKS requires at least two subnets"; exit 1; }
SUBNET_JSON="$(aws ec2 describe-subnets --region "$AWS_REGION" --subnet-ids "${SUBNET_IDS[@]}" --output json)"
jq -e --arg vpc "$VPC_ID" '
  (.Subnets | length >= 2) and
  (all(.Subnets[]; .VpcId == $vpc)) and
  (([.Subnets[].AvailabilityZone] | unique | length) >= 2)
' <<<"$SUBNET_JSON" >/dev/null || {
  echo "::error::EKS subnets must be in the expected VPC and span >= 2 AZs"; exit 1;
}

ROLE_JSON="$(aws iam get-role --role-name "$ROLE_NAME" --output json)"
ROLE_ARN="$(jq -r '.Role.Arn' <<<"$ROLE_JSON")"
OIDC_HOSTPATH="${ISSUER#https://}"
OIDC_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/${OIDC_HOSTPATH}"
aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$OIDC_ARN" >/dev/null

jq -e --arg oidc "$OIDC_ARN" \
  --arg aud "${OIDC_HOSTPATH}:aud" \
  --arg sub "${OIDC_HOSTPATH}:sub" '
  [.Role.AssumeRolePolicyDocument.Statement[] |
    select(.Effect=="Allow" and .Principal.Federated==$oidc) |
    select(.Action | if type == "array" then
      index("sts:AssumeRoleWithWebIdentity") != null
    else . == "sts:AssumeRoleWithWebIdentity" end) |
    select(.Condition.StringEquals[$aud]=="sts.amazonaws.com") |
    select(.Condition.StringEquals[$sub]=="system:serviceaccount:kube-system:aws-load-balancer-controller")
  ] | length > 0
' <<<"$ROLE_JSON" >/dev/null || {
  echo "::error::IAM role trust does not match EKS OIDC/ServiceAccount"; exit 1;
}

ATTACHED="$(aws iam list-attached-role-policies --role-name "$ROLE_NAME" --output json)"
jq -e --arg policy "$EXPECTED_POLICY_ARN" '
  any(.AttachedPolicies[]; .PolicyArn == $policy)
' <<<"$ATTACHED" >/dev/null || {
  echo "::error::Controller IAM policy $EXPECTED_POLICY_ARN not attached to $ROLE_NAME"; exit 1;
}

echo "PASS: $CLUSTER_NAME ACTIVE; VPC $VPC_ID; subnets in >=2 AZs."
echo "PASS: OIDC $OIDC_HOSTPATH; role $ROLE_ARN; policy attached; ServiceAccount trust correct."
echo "This verification did not change AWS resources or Terraform state."
