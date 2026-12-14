# CampusFlow

**UC11 · Static website CI/CD with Amazon S3, CloudFront and multiple environments**

[Production](https://d2pm9fqd2amfl8.cloudfront.net/) · [Staging](https://d1ldavvdi29fnj.cloudfront.net/) · [Architecture](docs/architecture.md) · [Website sources](website/README.md)

I built CampusFlow for my B.Tech DevOps end-semester project. I used a student-built version of the KIET Information Technology department website to answer a practical question. How can I review a change on a public URL before students see it on the production site?

I gave staging and production separate CloudFront URLs and private S3 buckets. When I push to `main`, CodeBuild prepares one release. I check it on staging, then approve that same release for production. I can identify the commit behind either page from its HTML.

## How I release a change

```mermaid
flowchart TD
    G["GitHub · main"] -->|AWS CodeConnections| P["CodePipeline · Mumbai"]
    P --> B["CodeBuild · check assets and minify CSS and JS"]
    B --> R[("Release artifact in S3")]
    R --> S["Deploy to staging"]
    S --> V["Invalidate staging cache and verify homepage"]
    V --> A{"My review"}
    A -->|Reject| X["Stop this release"]
    A -->|Approve| D["Deploy to production"]
    R -.->|Same artifact| D
    D --> C["Invalidate production cache and verify homepage"]
```

I use queued executions so that I can review releases in order. Each deployment uploads the assets first and `index.html` last. It then invalidates `/*`, waits for CloudFront to finish and compares the live homepage with the file in the release. A mismatch fails the deployment step.

## What I verified

On 14 December 2026, I approved [release e38cd44f](https://github.com/vikashkumar302004/AWS-ESE/commit/e38cd44f5bdb6af0c8367ade9a8bc23c96fe8724). All five stages succeeded. I checked both HTTPS endpoints after production completed.

| Check | Staging | Production |
| --- | --- | --- |
| Commit embedded in the homepage | `e38cd44f` | `e38cd44f` |
| Homepage | HTTP 200 | HTTP 200 |
| Minified CSS | 20,867 bytes | 20,867 bytes |
| Minified JavaScript | 1,565 bytes | 1,565 bytes |

The SHA-256 hashes matched across environments for all three files. I recorded these results for that release because the live URLs change as I deploy new commits.

### How I demonstrate the approval gate

I run this in Bash or AWS CloudShell before a push, while approval is pending and after the production stage succeeds.

```bash
for host in d1ldavvdi29fnj.cloudfront.net d2pm9fqd2amfl8.cloudfront.net; do
  echo "$host"
  curl -fsS "https://$host/" | grep -o 'name="revision" content="[^"]*"'
done
```

I check the Executions tab in CodePipeline for the new commit ID and the trigger that started the run. While approval is pending, I expect staging to show the new commit and production to show the previous one. Even a documentation change demonstrates this because the build inserts the source commit ID into the page. After approval, I expect both revisions to match.

## How I run the project

I use Node.js 20 or later and npm for the local build.

```bash
git clone https://github.com/vikashkumar302004/AWS-ESE.git
cd AWS-ESE
npm ci
npm run build
```

I open `dist/index.html` for a local preview. The [build script](build.cjs) checks local asset references, copies the images, minifies CSS and JavaScript with esbuild and writes the revision into the HTML. A local build uses `local` as its revision.

### Infrastructure setup

I use the following sequence for a fresh deployment with an authorized AWS session. I keep the Terraform state private and reuse the original state directory for subsequent changes.

1. I provision the hosting layer with [Terraform](infra/main.tf) from the repository root. I use Terraform 1.10 or later in the 1.x series and review the plan before applying it.

   ```bash
   terraform -chdir=infra init
   terraform -chdir=infra validate
   terraform -chdir=infra plan
   terraform -chdir=infra apply
   terraform -chdir=infra output sites
   ```

2. I install AWS Connector for GitHub with access to this repository. I connect the GitHub repository through AWS CodeConnections in Mumbai (`ap-south-1`) and wait for the connection to become available.
3. I create the `CampusFlow-CICD` stack with the [CloudFormation template](campusflow-pipeline.yaml) in the same region. I review the IAM roles and enter three parameters.

   | Parameter | Where I get the value |
   | --- | --- |
   | `ConnectionId` | The UUID after `connection/` in the connection ARN |
   | `StagingId` | The staging distribution ID from Terraform |
   | `ProductionId` | The production distribution ID from Terraform |

4. I open the `CampusFlow` pipeline, review staging and approve the release. When I change the pipeline template itself, I update the CloudFormation stack separately. The pipeline publishes the website files.

## HTTPS and the UC11 certificate requirement

I use the default CloudFront certificate for both `cloudfront.net` addresses. HTTP requests redirect to HTTPS. The custom ACM certificate requirement remains open because I currently have no domain under my control. With DNS access to a domain or delegated subdomain, I can validate both names, request the CloudFront viewer certificate in `us-east-1` and configure the aliases and certificate in Terraform. [AWS certificate requirements](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/cnames-and-https-requirements.html)

## Recovery

If staging fails, I inspect the failed CodeBuild action and its CloudWatch logs. If I need to restore a previous page after release, I revert the content change in Git and review the resulting build through the same approval process. I also enabled S3 versioning for individual file recovery.
