# AGENTS.md

## 프로젝트 개요

- 편입Trace 서비스의 GCP 인프라를 Terraform으로 관리한다.
- Compute Engine과 Cloud SQL을 중심으로 단일 서버 환경을 구성한다.
- 비용과 유지보수 편의성을 고려하여 불필요한 리소스 생성 및 복잡한 설계를 지양한다.

## 코드 작성 규칙

- 리소스 종류별로 Terraform 파일을 분리한다.
- 환경에 따라 변경되는 값은 변수로 관리한다.
- 변수에는 type과 description을 명시한다.
- 불필요한 모듈화 및 추상화를 지양한다.

## 보안 규칙

- 비밀번호, API Key 등 민감 정보를 하드코딩하지 않는다.
- Terraform State 및 인증 정보를 Git에 커밋하지 않는다.
- IAM은 최소 권한 원칙을 적용한다.
- 불필요한 포트를 외부에 공개하지 않는다.

## 작업 규칙

- 요청 범위를 벗어난 변경을 하지 않는다.
- 코드 수정 후 terraform fmt, validate를 수행한다.
- 실행 환경이 준비된 경우 terraform plan으로 변경 사항을 확인한다.
- 리소스 삭제, 재생성 및 비용 변경 가능성을 사용자에게 안내한다.
- 사용자 승인 없이 terraform apply, destroy 및 State 변경 명령어를 실행하지 않는다.
- 사용자 요청 없이 Commit, Push, Merge를 수행하지 않는다.
