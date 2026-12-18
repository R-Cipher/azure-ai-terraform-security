# Azure AI Terraform Security Lab

[![Azure](https://img.shields.io/badge/Microsoft_Azure-0078D4?style=flat&logo=microsoftazure&logoColor=white)](https://azure.microsoft.com/)
[![Terraform](https://img.shields.io/badge/Terraform-7B42BC?style=flat&logo=terraform&logoColor=white)](https://www.terraform.io/)
[![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-2088FF?style=flat&logo=githubactions&logoColor=white)](https://github.com/features/actions)
[![Checkov](https://img.shields.io/badge/Checkov-Report--Only-00A98F?style=flat)](https://www.checkov.io/)
[![Azure OpenAI](https://img.shields.io/badge/Azure_OpenAI-0078D4?style=flat&logo=microsoftazure&logoColor=white)](https://azure.microsoft.com/products/ai-services/openai-service)

**Author:** Romy Francis

**Loom walkthrough:** [Watch me!](https://www.loom.com/share/55ec06324728411c8aa1c57065ca1f00)

An end-to-end, report-only Azure infrastructure security lab that combines Terraform, an Entra ID-authenticated Azure Storage backend, GitHub Actions, Checkov, GitHub OIDC, and Azure OpenAI. The implementation provisions an Azure OpenAI account and model deployment, detects Terraform security findings, uploads the JSON report, and provides advisory pull-request recommendations without automatically changing infrastructure.

## At a Glance

| Area | Implementation |
|---|---|
| Infrastructure as code | Terraform with the `azurerm` provider (`~> 5.0.0`) |
| Azure resources | Resource group, Azure OpenAI account, and `gpt-5.1` deployment named `lab-chat` |
| Terraform state | Pre-existing Azure Storage backend with Entra ID authentication |
| Security scanning | Checkov on Terraform and workflow changes |
| Scan behavior | Report-only (`soft_fail: true`) with a JSON artifact |
| AI review | `workflow_run` workflow sanitizes findings and calls Azure OpenAI for advisory PR recommendations |
| Workflow identity | GitHub OIDC to Azure; AI review uses a separate reviewer identity |
| Review output | GitHub Actions summary, artifact, and pull-request comment |
| Automation boundary | No automated Terraform plan/apply workflow exists; recommendations are advisory and Terraform is never automatically modified or applied |

## Table of Contents

1. [Architecture](#1-architecture)
2. [What This Project Implements](#2-what-this-project-implements)
3. [Repository Structure](#3-repository-structure)
4. [Prerequisites](#4-prerequisites)
5. [Deploy and Validate Locally](#5-deploy-and-validate-locally)
6. [Security Review Workflow](#6-security-review-workflow)
7. [Implementation Details](#7-implementation-details)
8. [Troubleshooting](#8-troubleshooting)
9. [Cleanup](#9-cleanup)
10. [Security Notes](#10-security-notes)
11. [Current Limitations and Future Hardening](#11-current-limitations-and-future-hardening)
12. [Key Takeaways](#12-key-takeaways)

## 1. Architecture

```mermaid
flowchart LR
    Dev[Developer] --> PR[Pull request]
    PR --> Checkov[checkov.yml<br/>Checkov Terraform scan]
    Checkov --> Artifact[(checkov-results.json)]
    Artifact --> Review[ai-review.yml<br/>workflow_run]
    Review --> Sanitize[Sanitize findings]
    Review --> OIDC[GitHub OIDC]
    OIDC --> Reviewer[Separate AI reviewer identity]
    Reviewer --> AOAI[Azure OpenAI<br/>lab-chat / gpt-5.1]
    AOAI --> Summary[Workflow summary]
    AOAI --> Comment[Pull-request comment]

    Terraform[Terraform CLI] --> Backend[Pre-existing Azure Storage<br/>Entra ID auth]
    Terraform --> RG[Azure resource group]
    RG --> Account[Azure OpenAI account]
    Account --> Deployment[Azure OpenAI deployment]
```

## 2. What This Project Implements

### Infrastructure

Terraform creates:

1. A resource group named `azure-ai-terraform-security` by default in `eastus`.
2. An Azure OpenAI cognitive account named `azure-ai-terraform-security-openai` by default.
3. A `gpt-5.1` model deployment named `lab-chat`, using the configured model version and Standard capacity of 1.

The account disables local authentication and enables public network access for this lab. The `storage_account_name` variable is available for lab naming, but the current baseline does **not** create a storage account resource. The Terraform state storage account must already exist independently.

### Delivery and security workflow

| Stage | File or service | Result |
|---|---|---|
| Scan trigger | `.github/workflows/checkov.yml` | Runs on pull requests, pushes to `main`, or manual dispatch when Terraform/workflow paths change |
| Static analysis | Checkov | Scans the repository as Terraform and emits CLI plus JSON output |
| Evidence | GitHub artifact | Uploads `checkov-results.json` for seven days |
| Review trigger | `.github/workflows/ai-review.yml` | Runs after the named Checkov workflow completes |
| Input reduction | Python step | Keeps check ID, name, path, line range, resource, and guideline |
| Azure authentication | `azure/login@v2` | Uses GitHub OIDC and a separate AI reviewer identity |
| AI analysis | Azure OpenAI | Produces recommendations from sanitized Checkov findings |
| Developer feedback | Summary and PR comment | Publishes advisory recommendations and updates an existing review comment |
| Terraform CD | None | No GitHub Actions workflow runs `terraform plan` or `terraform apply`; deployment remains an explicit local/operator action |

The insecure storage-account scenario is a deliberate demonstration branch/PR used to show how Checkov findings flow through the review process. It is not the production baseline and has not been applied as production infrastructure.

## 3. Repository Structure

```text
azure-ai-terraform-security/
├── .github/
│   └── workflows/
│       ├── ai-review.yml          # Azure OpenAI advisory review
│       ├── azure-oidc-test.yml   # Temporary manual OIDC smoke test
│       ├── azure-openai-test.yml # Temporary manual Azure OpenAI smoke test
│       └── checkov.yml            # Checkov scan and JSON artifact
├── .gitignore
├── .terraform.lock.hcl            # Provider dependency lock file
├── backend.tf                     # Pre-existing Azure Storage backend
├── main.tf                        # Resource group and Azure OpenAI resources
├── outputs.tf                     # Endpoint and deployment outputs
├── providers.tf                   # azurerm provider configuration
└── variables.tf                   # Lab names, location, and model settings
```

## 4. Prerequisites

- An Azure subscription with access to create the resource group and Azure OpenAI resources.
- Terraform installed and available on `PATH`.
- Azure CLI installed and authenticated with an identity that can:
  - read and use the existing backend storage account;
  - manage the Terraform resources in the target subscription/resource group;
  - use the Azure OpenAI account as required for validation.
- The backend storage account already exists:
  - resource group: `rg-tfstate`
  - account: `storagetfstate317794`
  - container: `tfstate`
  - state key: `prod.terraform.tfstate`
- Azure OpenAI model availability and quota for `gpt-5.1` in the selected region.
- For GitHub Actions, an Azure federated credential and repository/environment variables matching the workflow files. Local and GitHub identities are separate concerns and each needs appropriate access.

No client secrets are required by the workflows shown here. GitHub Actions receives short-lived Azure tokens through OIDC.

## 5. Deploy and Validate Locally

Run these commands from the repository root. These are explicit local validation and deployment commands; the repository has no automated Terraform plan/apply workflow:

```bash
az login
az account set --subscription "<your-subscription-id>"

terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```

Review the plan before applying. The backend configuration in `backend.tf` points to the pre-existing storage account and uses Entra ID authentication; `terraform init` must therefore run under an identity with suitable data-plane access to the blob container.

After deployment:

```bash
terraform output
terraform output -raw openai_endpoint
terraform output -raw openai_deployment_name
```

The first output exposes the endpoint and deployment name only. Do not place access tokens, passwords, or other credentials in Terraform files, workflow variables, artifacts, or commits.

## 6. Security Review Workflow

1. Open a pull request that changes a Terraform file or workflow.
2. `checkov.yml` runs Checkov with `soft_fail: true`.
3. The workflow prints findings and uploads `checkov-results.json`.
4. After the scan completes, `ai-review.yml` downloads that artifact.
5. The workflow sanitizes the report before constructing the AI request.
6. GitHub OIDC authenticates Azure using `AZURE_AI_CLIENT_ID`, `AZURE_TENANT_ID`, and `AZURE_SUBSCRIPTION_ID` environment variables.
7. The separate AI reviewer identity obtains a bearer token for Azure Cognitive Services and calls the configured Azure OpenAI endpoint/deployment.
8. Recommendations are written to the Actions summary, uploaded as an artifact, and posted or updated on the pull request.

The AI prompt explicitly limits analysis to supplied Checkov findings and prohibits automatic Terraform modification or application. AI output is advisory and does not replace human review or deterministic policy enforcement.

## 7. Implementation Details

### Terraform, backend, and identity roles

| Component | Role |
|---|---|
| Terraform | Declares Azure resources, calculates changes, and records state |
| `azurerm` provider | Translates Terraform operations into Azure Resource Manager API calls |
| Azure Storage backend | Stores shared state remotely; it is not created by this configuration |
| Entra ID backend auth | Lets Terraform authenticate to the state container without a storage access key |
| GitHub OIDC | Exchanges a GitHub-issued identity token for a short-lived Azure token |
| Deployment identity | Performs only the Azure actions granted to the identity used for Terraform or validation |
| AI reviewer identity | Separately authenticates the review workflow to Azure OpenAI |
| Checkov | Detects policy and security issues in Terraform configuration |
| Azure OpenAI | Explains supplied findings and recommends remediation; it does not execute Terraform |

### Workflow behavior

`checkov.yml` is intentionally report-only at this stage. It scans both Terraform and workflow changes, emits console and JSON formats, and preserves the JSON report even when findings exist.

`ai-review.yml` is intentionally decoupled from the scan job through `workflow_run`. It requests `actions: read`, `contents: read`, `id-token: write`, and `pull-requests: write` only for the review job's stated responsibilities. Its environment variables come from the configured `ai-review` environment.

## 8. Troubleshooting

| Symptom | Checks |
|---|---|
| `terraform init` cannot access state | Confirm the backend account/container exist, Entra ID auth is usable, and the local identity has the required blob data-plane role |
| Azure resource creation is denied | Confirm the active subscription, provider registration, quota, region/model availability, and deployment identity permissions |
| `terraform plan` proposes unexpected changes | Run `terraform fmt`, inspect variables and provider versions, and review the complete plan before applying |
| Checkov artifact is missing | Inspect the Checkov job logs and confirm the workflow ran on a supported path; the upload step is configured with `if: always()` |
| AI review does not start | Confirm the Checkov workflow name exactly matches `Checkov Terraform Scan` and that the scan completed |
| Azure login fails in Actions | Verify environment variables, federated credentials, environment approvals, subscription access, and `id-token: write` permission |
| Azure OpenAI call fails | Verify the endpoint and deployment variables, model deployment availability, reviewer identity access, and the Cognitive Services token scope |
| PR comment is absent | Confirm the workflow run was triggered by a pull request and that the job has `pull-requests: write` permission |

## 9. Cleanup

When the lab is no longer needed, review the deletion plan and then run:

```bash
terraform plan -destroy
terraform destroy
```

This removes resources managed by the current Terraform configuration, including the resource group and Azure OpenAI resources. It does **not** remove the independently managed backend storage account or its state container.

## 10. Security Notes

- The backend storage account is a prerequisite and must exist independently of this Terraform stack.
- Entra ID authentication avoids embedding a storage access key in backend configuration.
- Local and GitHub identities are separate. Each must be granted only the access needed for its role.
- Local authentication is disabled on the Azure OpenAI account; callers should use Entra ID authentication.
- Public network access is enabled in the current lab configuration to keep the demonstration accessible. This is not a hardened production network posture.
- Checkov findings currently do not fail the workflow because `soft_fail: true`.
- AI recommendations are untrusted advisory output. They must be reviewed, tested, and applied through normal change control.
- Do not commit tokens, credentials, state files, generated plans, or environment files.

## 11. Current Limitations and Future Hardening

The current repository demonstrates the complete signal path, but it is not a production-ready landing zone. Future hardening should include:

- Change Checkov to `soft_fail: false` after findings are triaged.
- Publish a required Checkov status check for protected branches.
- Configure and verify branch protection rather than assuming it is complete.
- Add private networking and controlled egress for Azure OpenAI.
- Evaluate managed identities and least-privilege role assignments for all workload access.
- Add customer-managed keys (CMK) where required by the data and compliance boundary.
- Remove the temporary `azure-oidc-test.yml` and `azure-openai-test.yml` smoke-test workflows after validation.
- Future CD hardening is optional: if it is added later, use a reviewed plan/apply workflow with explicit approvals and tightly scoped deployment identity permissions.
- Add production-grade logging, alerting, retention, and operational ownership.

No branch-protection configuration is claimed by this repository until it is explicitly configured and verified in GitHub.

## 12. Key Takeaways

- Terraform provides repeatable Azure OpenAI infrastructure while remote Entra ID-authenticated state supports team workflows.
- GitHub OIDC removes the need for long-lived Azure credentials in Actions.
- Checkov supplies deterministic security evidence, while Azure OpenAI adds contextual, human-readable recommendations.
- Separating the AI reviewer identity from infrastructure identities limits the scope of the review workflow.
- The safest operating model is layered: policy checks gate changes, AI assists interpretation, and humans approve remediation.
