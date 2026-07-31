# Phase 6b — Monitoring & Observability
## ElectroGo Platform — Complete Runbook (Portal + PowerShell Edition, no Azure CLI)

**Goal:** Full visibility into application health, performance, and failures on Azure —
Log Analytics + Container Insights for cluster/pod health, Prometheus + Grafana for
container-level metrics dashboards, Application Insights for APM, and Azure Monitor
Alerts wired to an Action Group (email / SMS / Teams) — with alerting proven by
deliberately breaking things.

Consistent with prior phases: provisioning via Terraform, verification via the **Azure
Portal** and the **Az PowerShell module** — no `az` CLI. Helm and `kubectl` are used
where they normally would be (they're Kubernetes-native, not Azure CLI).

---

## Table of Contents

1. What's new in this phase
2. Prerequisites
3. Filling in your configuration values
4. Provisioning with Terraform
5. Verifying Log Analytics + Container Insights (Portal)
6. Deploying Prometheus + Grafana via Helm
7. Verifying Application Insights / APM
8. Setting up the Action Group (email / SMS / Teams)
9. Alerts that were created
10. KQL queries for Log Analytics
11. Testing alerts — deliberately breaking things
12. Troubleshooting
13. Summary checklist

---

## 1. What's new in this phase

| Component | File(s) | Purpose |
|---|---|---|
| Log Analytics Workspace | `monitoring.tf` | Central store for logs + metrics |
| Container Insights | `aks.tf` (`oms_agent` block), `monitoring.tf` (diagnostic setting) | Node/pod health in Portal |
| Application Insights | `monitoring.tf` | APM — tracing, dependency maps, exceptions |
| App Insights SDK | `ElectroGo-main/ElectroGO.csproj`, `Program.cs` | Wires the app into App Insights |
| App Insights secret delivery | `k8s/helm/electrogo-chart/templates/secretproviderclass.yaml`, `deployment.yaml` | Connection string via Key Vault CSI, same pattern as the DB secret |
| Prometheus + Grafana | `k8s/monitoring/prometheus-grafana-values.yaml` | Pod/container-level metrics dashboards |
| Action Group | `monitoring.tf` | Routes alerts to email / SMS / Teams |
| Metric + Log Alerts | `monitoring.tf` | CPU > 80%, memory > 80%, pod restarts > 3, DB connection failures |
| KQL reference queries | `k8s/monitoring/kusto-queries.kql` | Error/anomaly detection queries |
| CD pipeline update | `pipelines/azure-pipelines-cd.yml` | Idempotent Prometheus/Grafana install step |

None of this touches Phase 5's networking, ingress, or HPA setup — it's additive.

---

## 2. Prerequisites

| Tool | Check with | Notes |
|---|---|---|
| Terraform ≥ 1.6 | `terraform -version` | Same as prior phases |
| Az PowerShell module | `Get-Module -ListAvailable Az` | `Install-Module -Name Az -Scope CurrentUser -Repository PSGallery -Force` if missing |
| kubectl | `kubectl version --client` | |
| Helm | `helm version` | Needed for Prometheus/Grafana |

Connect once per session:

```powershell
Connect-AzAccount
Import-AzAksCredential -ResourceGroupName "rg-electrogo-platform" -Name "aks-electrogo" -Force
```

---

## 3. Filling in your configuration values

Open `terraform.tfvars` (create it from `terraform.tfvars.example` if you haven't) and set
the new Phase 6b block:

```hcl
log_analytics_workspace_name = "log-electrogo-prod"
log_analytics_retention_days = 30
app_insights_name             = "appi-electrogo-prod"
action_group_name             = "ag-electrogo-oncall"
action_group_short_name       = "electrogoops"
alert_email_address           = "sivashankar9929@gmail.com"
alert_sms_number               = "9392485310"
alert_sms_country_code         = "91"
teams_webhook_url              = ""                           # Teams Incoming Webhook URL, or "" to skip
```

You need at least one receiver (email, SMS, or Teams) for the Action Group to actually
notify anyone — leaving all three blank still creates the Action Group but it will fire
into the void.

**Teams webhook:** in the target Teams channel → **⋯** → **Connectors** → **Incoming
Webhook** → configure → copy the URL → paste into `teams_webhook_url`.

---

## 4. Provisioning with Terraform

```powershell
$env:ARM_CLIENT_ID       = "<service-principal-app-id>"
$env:ARM_CLIENT_SECRET   = "<service-principal-secret>"
$env:ARM_TENANT_ID       = "<tenant-id>"
$env:ARM_SUBSCRIPTION_ID = "<subscription-id>"

terraform init -upgrade
terraform plan -out phase6b.tfplan
terraform apply phase6b.tfplan
```

This will:
- Create the Log Analytics Workspace and a diagnostic setting shipping AKS
  control-plane logs to it
- Enable the `oms_agent` add-on on the existing AKS cluster (Container Insights) — this
  updates the cluster in place, no downtime
- Create the Application Insights resource, linked to the same workspace
- Push the App Insights connection string into Key Vault as
  `app-insights-connection-string`
- Create the Action Group and four alert rules (CPU, memory, pod restarts, DB
  connection failures)

Capture the new outputs:

```powershell
terraform output log_analytics_workspace_name
terraform output -raw app_insights_connection_string
terraform output action_group_id
```

---

## 5. Verifying Log Analytics + Container Insights (Portal)

1. Portal → search **Log Analytics workspaces** → open `log-electrogo-prod` → confirm
   status is **Active**.
2. Portal → **Kubernetes services** → `aks-electrogo` → left nav **Monitoring →
   Insights** → you should see cluster CPU/memory charts, node list, and controller/pod
   health within a few minutes of the `oms_agent` add-on being enabled.
3. Same blade → **Containers** tab → confirm the `electrogo` pods show up with
   live CPU/memory usage.
4. Left nav **Monitoring → Logs** on the workspace → run:
   ```kusto
   KubePodInventory | take 10
   ```
   Rows appearing confirms ingestion is working.

---

## 6. Deploying Prometheus + Grafana via Helm

```powershell
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Set your own Grafana admin password rather than the placeholder in the values file
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack `
  --namespace monitoring --create-namespace `
  -f k8s/monitoring/prometheus-grafana-values.yaml `
  --set grafana.adminPassword="<your-own-password>" `
  --wait --timeout 10m
```

Verify:

```powershell
kubectl get pods -n monitoring
```

You should see `kube-prometheus-stack-grafana`, `-operator`, `prometheus-` and
`alertmanager-` pods, plus `node-exporter` (one per node) and `kube-state-metrics`.

**Access Grafana** (kept ClusterIP for the free trial, so port-forward rather than
exposing another public IP):

```powershell
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
```

Browse to `http://localhost:3000`, log in with `admin` / the password you set. Three
dashboards are auto-provisioned: **Kubernetes / Cluster**, **Kubernetes / Pod &
Container Resources**, and **Node Exporter / Full** — these give the pod/container-level
metrics dashboards the objective calls for.

**Access Prometheus** directly (for ad-hoc PromQL, e.g. troubleshooting a specific
metric):

```powershell
kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090
```

---

## 7. Verifying Application Insights / APM

After the next Helm deploy of the `electrogo` chart (which now mounts the App Insights
connection string alongside the DB one via the CSI driver), generate some traffic —
click around the app for a minute — then:

1. Portal → **Application Insights** → `appi-electrogo-prod`.
2. **Application map** — should show the `electrogo` app node and a `MySQL` dependency
   node with call counts and latency.
3. **Performance** blade — request duration by page (Razor Pages route).
4. **Failures** blade — any exceptions get grouped and stack-traced here automatically;
   this is what the DB-connection-failure alert queries against (`AppExceptions` table).
5. **Live Metrics** — real-time request/exception stream, useful while running the
   failure tests in Section 11.

If the Application map / Failures blades are empty after a few minutes of traffic, jump
to Troubleshooting (Section 12).

---

## 8. Setting up the Action Group (email / SMS / Teams)

Already created by Terraform (Section 4) from whatever you set in `terraform.tfvars`. To
verify or adjust without re-running `terraform apply`:

1. Portal → **Monitor** → **Alerts** → **Action groups** → `ag-electrogo-oncall`.
2. Confirm the receivers you configured (email/SMS/Teams webhook) are listed.
3. Use **Test action group** (top toolbar) → pick a sample alert type → **Test** — you
   should get the email/SMS/Teams message within a minute or two. This confirms delivery
   *before* relying on a real alert to prove it.

---

## 9. Alerts that were created

| Alert | Type | Threshold | Table/Metric |
|---|---|---|---|
| `alert-electrogo-cpu-high` | Metric alert | Avg node CPU > 80% over 5 min | `node_cpu_usage_percentage` |
| `alert-electrogo-memory-high` | Metric alert | Avg node memory > 80% over 5 min | `node_memory_working_set_percentage` |
| `alert-electrogo-pod-restarts` | Log alert (KQL) | Any pod restarts > 3 times in 15 min | `KubePodInventory` |
| `alert-electrogo-db-connection-failures` | Log alert (KQL) | 3+ DB exceptions in 15 min | `AppExceptions` |

All four route to the same Action Group. Severities: CPU/memory = 2 (warning), pod
restarts and DB failures = 1 (error) — restart loops and DB outages are the more
user-facing failure modes.

---

## 10. KQL queries for Log Analytics

The full set lives in `k8s/monitoring/kusto-queries.kql` — copy-paste any of these into
the workspace's **Logs** blade:

- Pods restarting > 3 times in 15 minutes
- Node CPU / memory over 80%
- OOM kills and crash loops (`KubeEvents`)
- App Insights exceptions grouped by type
- DB connection failures (feeds the alert directly)
- p50/p95 request latency by route
- Failed request trend
- MySQL dependency call failures/latency
- Error-rate spike check (this hour vs. last)

Use these as a starting point for a Log Analytics **Workbook** if you want a single
consolidated dashboard rather than jumping between queries.

---

## 11. Testing alerts — deliberately breaking things

Do these one at a time so you can tie each alert firing back to its trigger. Watch **Live
Metrics** in App Insights and **Alerts** in Azure Monitor (Portal → Monitor → Alerts) in
parallel while you run each test.

### 11.1 Kill a pod → expect the restart alert

```powershell
kubectl get pods -n prod
kubectl delete pod <electrogo-pod-name> -n prod
```

The Deployment immediately schedules a replacement. To actually trip the
*restart-count* alert (not just a one-off delete, which Kubernetes doesn't count as a
"restart" the same way a crash loop does), force repeated failures instead:

```powershell
# Temporarily point the container at a bad command to force CrashLoopBackOff
kubectl set image deployment/electrogo electrogo=electrogoacr20250630.azurecr.io/electrogo-app:doesnotexist -n prod
```

Watch it crash-loop:

```powershell
kubectl get pods -n prod -w
```

Expect `alert-electrogo-pod-restarts` to fire within 15–20 minutes (5 min evaluation
frequency + 15 min window). Revert immediately after confirming:

```powershell
kubectl rollout undo deployment/electrogo -n prod
```

### 11.2 Spike CPU → expect the CPU alert

Run a throwaway load-generation pod against the app to push node CPU over 80%:

```powershell
kubectl run cpu-load --image=busybox -n prod --restart=Never -- /bin/sh -c "while true; do :; done"
```

For a small free-trial node pool, 2–3 of these pods is usually enough to push a node
past 80% CPU. Monitor via `kubectl top nodes` (requires metrics-server, already present
via AKS) or the Grafana **Node Exporter / Full** dashboard. Expect
`alert-electrogo-cpu-high` to fire within ~6 minutes (1 min frequency + 5 min window).
Clean up:

```powershell
kubectl delete pod cpu-load -n prod
```

### 11.3 Stop the DB → expect the DB-connection-failures alert

From the Portal: **MySQL flexible servers** → `mysql-electrogo-prod` → **Stop**. Then
generate a few requests against the app that touch the database (any page hitting
`ApplicationDbContext`). Expect:
- App Insights **Failures** blade to show `MySqlException` entries within a minute or
  two
- `alert-electrogo-db-connection-failures` to fire once 3+ exceptions land within a
  15-minute window

Restart the server as soon as you've confirmed the alert:

**Portal → MySQL flexible servers → `mysql-electrogo-prod` → Start**

or via PowerShell:

```powershell
Start-AzMySqlFlexibleServer -ResourceGroupName "rg-electrogo-platform" -Name "mysql-electrogo-prod"
```

### 11.4 Document what you saw

For each test, note: time triggered → time alert fired → which receiver (email/SMS/
Teams) got it → screenshot of the fired alert in Portal → Monitor → Alerts. This
evidence is what turns "alerts exist" into "alerts are proven to work."

---

## 12. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Container Insights blade empty after 10+ min | `oms_agent` add-on didn't attach, or RBAC propagation delay | `terraform apply` again; check `az`-free equivalent: Portal → AKS → Insights → "Configure monitoring" banner |
| App Insights Application map empty | Connection string not reaching the pod | `kubectl exec` into the pod, `echo $APPLICATIONINSIGHTS_CONNECTION_STRING` — if blank, check `secretproviderclass.yaml` synced (`kubectl get secretproviderclass -n prod`) |
| Grafana dashboards show "No data" | ServiceMonitor/PodMonitor selector mismatch | Confirm `serviceMonitorSelectorNilUsesHelmValues: false` is set (already in the provided values file) |
| Pod-restart alert never fires during test | Evaluation window hasn't elapsed yet | Wait the full 15-min window; `KubePodInventory` also has some minutes of natural ingestion lag |
| Action Group test succeeds but real alert doesn't notify | Alert rule scope/severity mismatch, or Action Group edited after alert created | Re-run `terraform apply` to reconcile, or re-link the Action Group manually in Portal → the alert rule → Actions |
| Teams webhook fails silently | Webhook URL expired/regenerated | Re-create the Incoming Webhook connector, update `teams_webhook_url`, re-apply |

---

## 13. Summary checklist

- [ ] Log Analytics Workspace created, receiving AKS diagnostic logs
- [ ] Container Insights showing live node/pod health in Portal
- [ ] Prometheus + Grafana running in `monitoring` namespace, dashboards loading
- [ ] Application Insights wired into the app, Application map populated
- [ ] Action Group configured with at least one working receiver
- [ ] All four alerts (CPU, memory, pod restarts, DB failures) created and visible under
      Monitor → Alerts → Alert rules
- [ ] Each alert manually triggered at least once and confirmed to fire
- [ ] KQL queries saved/bookmarked in the Log Analytics workspace for ongoing use
