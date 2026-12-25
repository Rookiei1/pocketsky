# Reusable 3-second local helper to sync Apple CI Secrets to any new iOS repo under Rookiei1.
# Copy this file to a private folder OUTSIDE git (e.g. C:\Users\86195\apple-secrets\sync-secrets.ps1),
# fill in your local backup paths/values once, and run:
#   .\sync-secrets.ps1 -Repo "Rookiei1/pocketsky"
# NEVER commit your filled copy to any repository.

param(
    [Parameter(Mandatory = $true)]
    [string]$Repo
)

$ErrorActionPreference = "Stop"

# --- Fill these once in your private local copy ---
$AscKeyId           = "REPLACE_WITH_ASC_KEY_ID"
$AscIssuerId        = "REPLACE_WITH_ASC_ISSUER_ID"
$AscPrivateKeyPath  = "C:\path\to\AuthKey_XXXXXXXXXX.p8"
$MatchPasswordNext  = "REPLACE_WITH_MATCH_PASSWORD_NEXT"
$SigningCertId      = "WUS3HDT696"
$SigningStoreUrl    = "git@github.com:Rookiei1/YOUR_PRIVATE_SIGNING_REPO.git"
$SigningDeployKey   = "C:\path\to\signing_deploy_key"
# --------------------------------------------------

$env:GH_TOKEN = gh auth token --user Rookiei1
try {
    gh secret set ASC_KEY_ID             --repo $Repo --body $AscKeyId
    gh secret set ASC_ISSUER_ID          --repo $Repo --body $AscIssuerId
    gh secret set MATCH_PASSWORD_NEXT    --repo $Repo --body $MatchPasswordNext
    gh secret set SIGNING_CERTIFICATE_ID --repo $Repo --body $SigningCertId
    gh secret set SIGNING_STORE_URL      --repo $Repo --body $SigningStoreUrl
    Get-Content -Raw -Path $AscPrivateKeyPath | gh secret set ASC_PRIVATE_KEY    --repo $Repo
    Get-Content -Raw -Path $SigningDeployKey  | gh secret set SIGNING_DEPLOY_KEY --repo $Repo
    Write-Host "Synced all 7 Apple CI secrets to $Repo." -ForegroundColor Green
} finally {
    Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue
}
