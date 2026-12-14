# CampusFlow architecture

[Project overview](../README.md) · [Hosting configuration](../infra/main.tf) · [Pipeline configuration](../campusflow-pipeline.yaml)

I split the design into two paths. The delivery path publishes files. The request path serves those files to a visitor.

## How a visitor reaches my site

```mermaid
flowchart TB
    U["Visitor or reviewer"]
    subgraph Stage["Staging"]
      SC["CloudFront · staging"]
      SB[("Private staging bucket")]
      SC -->|Signed origin request| SB
    end
    subgraph Prod["Production"]
      PC["CloudFront · production"]
      PB[("Private production bucket")]
      PC -->|Signed origin request| PB
    end
    U -->|Staging HTTPS URL| SC
    U -->|Production HTTPS URL| PC
    O["Shared Origin Access Control · SigV4"] -.-> SC
    O -.-> PC
```

I use the regional S3 REST endpoint as each origin. CloudFront serves cached files at the edge. On a cache miss, it signs the request to S3 using Origin Access Control. Each bucket policy checks the source distribution ARN, so the shared signing configuration still lets me restrict reads to the matching distribution. I block public access and enable versioning on both buckets.

## How I promote one build

```mermaid
sequenceDiagram
    participant G as GitHub
    participant P as CodePipeline
    participant B as CodeBuild
    participant S as Staging
    actor R as Reviewer
    participant D as Production
    G->>P: Push to main via CodeConnections
    P->>B: SourceZip and commit ID
    B-->>P: Release artifact
    P->>S: Deploy release and invalidate cache
    S-->>P: Verify live HTML against release
    P->>R: Request approval
    alt Approved
        R->>P: Approve reviewed commit
        P->>D: Deploy same release and invalidate cache
        D-->>P: Verify live HTML against release
    else Rejected
        R->>P: Reject release
        Note over D: Previous release stays live
    end
```

I store the release in a separate encrypted S3 artifact bucket. The template expires artifacts after 30 days and keeps CodeBuild logs for 14 days. My production job uses the same artifact that passed staging, which avoids rebuilding dependencies between review and release.

## Where I assign permissions

| IAM role in my template | Responsibility |
| --- | --- |
| PipelineRole | Use the selected connection, exchange artifacts and start the three CodeBuild projects |
| BuildRole | Read the source artifact, write the release and log the build |
| StagingRole | Read the release, upload staging files and invalidate the staging distribution |
| ProductionRole | Read the release, upload production files and invalidate the production distribution |

I provision the two hosting environments with Terraform and the release pipeline with CloudFormation. I pass the distribution IDs from Terraform into CloudFormation and derive the bucket names from the AWS account and environment. This makes the connection between the two configurations explicit.
