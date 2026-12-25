# EKS 기반 MSA 인프라 (Terraform)

2022년 11월부터 12월까지 클라우드 교육 과정에서 4인 팀으로 진행한 프로젝트의 Terraform 코드입니다.
팀장으로 인프라 설계와 구축을 맡았습니다. 팀에서 Terraform은 2명이 담당했고, 원본 저장소의 커밋은 모두 제가 올렸습니다.

## 구성

번호 순서대로 적용합니다. 뒤 단계는 `101`의 출력값(VPC, 서브넷 ID)을 S3의 상태 파일에서 읽습니다.

| 폴더 | 만드는 것 |
|---|---|
| `100` | 상태 파일용 S3 버킷과 DynamoDB 잠금 테이블, ECR, CodeBuild(web, was) |
| `101` | VPC, 서브넷 8개(가용 영역 2a, 2c), NAT 게이트웨이, 라우팅 |
| `102` | Bastion, `kubectl` 작업 서버, Grafana 서버 |
| `103` | EKS 클러스터, 노드 그룹(2~5대), RDS MySQL(Multi-AZ), ElastiCache Redis |

```mermaid
flowchart LR
  GH["GitHub push"] --> CB["CodeBuild"] --> ECR["ECR"]
  Argo["Argo CD"] -->|"매니페스트 적용"| EKS["EKS 노드 그룹<br/>2a, 2c"]
  ECR --> EKS
  EKS --> RDS["RDS MySQL<br/>Multi-AZ"]
  EKS --> Redis["ElastiCache Redis<br/>노드 1대"]
```

Argo CD와 Kubernetes 매니페스트는 이 저장소에 없습니다.

## 선택과 이유

| 선택 | 이유 | 감수한 점 |
|---|---|---|
| 네트워크 상태 파일을 S3에 저장, DynamoDB로 잠금 | 팀원과 상태를 공유하고 동시 실행을 막음 | `100`, `102`, `103`의 상태는 원격 저장소로 옮기지 않음 |
| 노드 그룹과 RDS를 두 가용 영역에 배치 | 한 영역의 장애에 대비 | 아래 한계 참고 |

## 알려진 한계

운영 환경에 쓰려면 먼저 고쳐야 하는 부분입니다.

- NAT 게이트웨이가 2a에 하나뿐입니다. 2a에 장애가 나면 2c 노드도 외부로 나가지 못합니다.
- Redis가 노드 1대라 장애가 나면 대신할 노드가 없습니다.
- RDS와 Redis 보안 그룹이 모든 주소를 허용합니다. 노드 보안 그룹에서 오는 요청만 받도록 좁혀야 합니다.
- RDS에 `publicly_accessible = true`가 켜져 있습니다. 라우팅은 사설 서브넷이지만 꺼야 하는 설정입니다.
- Bastion의 SSH 허용 주소 기본값이 `0.0.0.0/0`입니다. `my_ip` 변수로 관리자 주소만 넣어야 합니다.

## 실행

AWS 자격 증명은 `mfa`라는 이름의 프로필을 사용합니다.

```bash
export TF_VAR_db_password='<비밀번호>'
cd 100 && terraform init && terraform apply   # 이후 101, 102, 103 순서
```

## 공개하면서 바꾼 것 (2026년 12월)

- RDS 비밀번호를 코드에서 빼고 `db_password` 변수로 바꿨습니다.
- S3 모듈 버전을 `~> 3.0`으로 고정했습니다.
- 도메인 인증서 설정과 외부에서 가져온 MFA 스크립트는 제외했습니다.
- 네 폴더 모두 `terraform validate`를 통과했습니다. AWS에 다시 배포해 보지는 않았습니다.
