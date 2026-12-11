#!/bin/sh
# One-time Google Cloud setup for .github/workflows/chrome-web-store-publish.yml.
# Lets that workflow act as a service account, with no key: Google takes
# GitHub's OIDC token from this repository's main branch and v* tags only.
# The Chrome Web Store allows one service account per publisher, so this
# shares cws-publisher with devadula-nandan/cds-bookmarks, in that project.
# Run it where gcloud is signed in as a project owner, such as Cloud Shell.
# It's safe to run again.
set -eu

PROJECT=cds-bookmarks
REPO_ID=1437552620 # devadula-nandan/ruler; an ID survives renames
POOL=github
PROVIDER=ruler
SA="cws-publisher@$PROJECT.iam.gserviceaccount.com"

gcloud config set project "$PROJECT"
number=$(gcloud projects describe "$PROJECT" --format='value(projectNumber)')

gcloud services enable chromewebstore.googleapis.com iam.googleapis.com \
  iamcredentials.googleapis.com sts.googleapis.com

gcloud iam service-accounts describe "$SA" >/dev/null 2>&1 ||
  gcloud iam service-accounts create "${SA%%@*}" \
    --display-name="Chrome Web Store publisher (GitHub Actions)"

gcloud iam workload-identity-pools describe "$POOL" --location=global >/dev/null 2>&1 ||
  gcloud iam workload-identity-pools create "$POOL" --location=global \
    --display-name="GitHub Actions"

gcloud iam workload-identity-pools providers describe "$PROVIDER" --location=global \
  --workload-identity-pool="$POOL" >/dev/null 2>&1 ||
  gcloud iam workload-identity-pools providers create-oidc "$PROVIDER" --location=global \
    --workload-identity-pool="$POOL" \
    --display-name="devadula-nandan/ruler" \
    --issuer-uri="https://token.actions.githubusercontent.com" \
    --attribute-mapping="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id,attribute.ref=assertion.ref" \
    --attribute-condition="assertion.repository_id == '$REPO_ID' && (assertion.ref == 'refs/heads/main' || assertion.ref.startsWith('refs/tags/v'))"

gcloud iam service-accounts add-iam-policy-binding "$SA" \
  --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/projects/$number/locations/global/workloadIdentityPools/$POOL/attribute.repository_id/$REPO_ID" \
  >/dev/null

echo
echo "workload_identity_provider: projects/$number/locations/global/workloadIdentityPools/$POOL/providers/$PROVIDER"
echo "service_account: $SA"
echo "The Chrome Web Store Developer Dashboard must list $SA under Account."
