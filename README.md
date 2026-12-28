# CICD-Lab-LeeChaeMin

멋쟁이사자처럼 클라우드 9기 **이채민** 교육생의 GitHub Actions CI / GHCR / Argo CD 실습 저장소입니다.

## 디렉터리 구조

```text
DevOps-Lab-LeeChaeMin/
├── app/       # 기존 Spring Boot 프로젝트(Proj-Part2-LeeChaeMin) 이식 영역
├── deploy/    # Nginx 설정, 배포 자동화 스크립트, Kubernetes / Argo Rollouts YAML
├── .gitignore
└── README.md
```

## 시작 가이드

1. 이 저장소를 로컬로 `git clone` 합니다.
2. 기존 Spring Boot 프로젝트(`Proj-Part2-LeeChaeMin`)의 소스 코드를 `.git` 폴더를 제외하고 `app/` 폴더 안에 복사합니다.
3. Nginx 설정, Docker Compose, 배포 스크립트, Kubernetes 매니페스트는 `deploy/` 폴더에서 관리합니다.
