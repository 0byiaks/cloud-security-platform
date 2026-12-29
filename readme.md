# Credential Rotation Autopilot

**When a password leaks, it gets changed automatically, and the apps keep running.**

## The problem

When a secret leaks, someone should change it straight away. In practice nobody does: it's manual, it can break things, and no one owns it. So leaked passwords often stay valid for years.

## What this project does

It changes leaked passwords automatically, on AWS EKS, with no downtime.

## Results

| | |
|---|---|
| Leak pushed → password changed in AWS | **~30 seconds** |
| Leak pushed → new password live in the apps | **~1–1.5 minutes** |
| Failed requests during the change | **0 of 17,838** |
| Human steps needed | **0** |

Measured in a lab under constant load. Details in [`docs/results.md`](docs/results.md).

## How it works

```mermaid
flowchart LR
  ci[CI finds a leak] -->|rotate-secret| sm[(Secrets Manager)]
  timer[Every 4 hours] --> sm
  sm --> lambda[Rotator Lambda<br/>makes a new password]
  sm -->|checked every minute| eso[External Secrets Operator]
  eso --> rl[Reloader]
  rl -->|rolling restart| pods[App pods]
```

1. **The app.** An EKS cluster runs a ready-made demo app (podinfo) as three services: `frontend`, `orders` and `payments`. Orders and payments each use a password.
2. **The passwords** live in **AWS Secrets Manager**, not in the cluster.
3. **The rotator** is a **Lambda function**. It makes a new random password, tests it, then makes it the live one. Secrets Manager runs it **every 4 hours**.
4. **External Secrets Operator (ESO)** checks AWS **every minute**. If the password changed, it copies the new one into the cluster.
5. **Reloader** sees the change and **restarts the app pods** so they use the new password.
6. **No downtime:** Kubernetes does a **rolling restart**. New pods start before old ones stop, so there's always one serving traffic.

## When a leak happens

A GitHub Actions pipeline runs on every push:

1. **Scan:** Gitleaks looks for passwords in the code
2. **Rotate:** if it finds one, the pipeline logs in to AWS (no stored keys) and calls `rotate-secret`. Secrets Manager then runs the rotator Lambda.
3. **Alert:** the pipeline goes red, so a person knows to remove the leaked password from the code

## Security in short

- **No stored keys anywhere:** CI, the cluster and the Lambda all use temporary AWS credentials
- **CI can change passwords but can't read them**
- **Only the `main` branch** can trigger a change
- **Passwords never appear in logs**
- **Each app has its own password**, so a leak only affects one app

## Tools

Terraform · AWS (EKS, Secrets Manager, Lambda, IAM) · External Secrets Operator · Reloader · Helm · GitHub Actions · Gitleaks · Prometheus · Grafana · k6 · Python

## Run it

```bash
./scripts/rebuild.sh     # build everything
./scripts/teardown.sh    # remove everything
```

Costs about $0.35/hour while running, so it's torn down after each session.

## More detail

- Decisions and trade-offs: [`docs/decisions.md`](docs/decisions.md)
- Setup and conventions: [`docs/setup.md`](docs/setup.md)
- Results and method: [`docs/results.md`](docs/results.md)

## What I'd add next

- Change only the password that leaked, not all of them
- Connect it to a real database
- Send alerts to Slack, not just the pipeline
