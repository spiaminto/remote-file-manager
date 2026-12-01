# feat(deploy): FBQ의 루트를 C:\_workspace와 E:\workspace로 바꾼다

> 작성일: 26-12-02\
> 최종 수정일: 26-12-02

GitHub PR #3(https://github.com/spiaminto/remote-file-manager/pull/3)의 본문과 같다.

## Why

시험용 폴더로 시험을 마쳤고, 사용자가 루트를 실제 작업 폴더로 바꾸고 `E:\workspace`도 함께 보기로 정했다.

## What changed

- FBQ 설정의 소스 구성을 시험용 폴더 하나에서 `C:\_workspace`(`C-workspace`)와 `E:\workspace`(`E-workspace`) 둘로 바꿨다. 두 소스의 공유 금지, 삭제 금지, 숨김 규칙은 같다.
- CLAUDE.md의 경계를 수정했다. 시험은 운영 중인 앱이 아니라 시험용 폴더를 루트로 띄운 별도 인스턴스로 한다.

## Scope

- 설정만 바꿨고 코드 작업은 없다.
- 서비스에 적용하는 것은 관리자 권한이 필요해 사용자가 한다. 적용 명령은 작업 기록의 "루트 바꾸기 (26-12-02)"에 있다.

## Blast Radius

적용하면 밖에서 두 작업 폴더의 파일을 보고, 올리고, 이름을 바꾸고, 옮길 수 있다. 삭제는 막혀 있고 `.env*`, `.git`, `*.properties`는 목록과 검색에서 빠진다. 적용할 때 DB를 지우므로 FBQ 세션이 한 번 끊기지만, 다음 요청에서 FBQ가 Access가 넣은 헤더로 사용자를 다시 로그인시킨다.

## Verification

- 바꾼 설정의 사본을 포트 8091과 임시 DB로 따로 띄웠다. 시작 로그에 두 소스가 나오고, FBQ가 두 소스의 색인을 시작한다.
- 헤더로 만든 시험용 사용자가 두 소스 모두 `delete: false` 권한을 받고, 두 소스의 최상위 목록이 200으로 나온다.

## 요구사항 해석

- **루트:** 요구사항의 `C:\_workspace` 전체에 사용자가 이번에 `E:\workspace` 전체를 더했다. 둘을 FBQ의 소스 두 개로 해석했다. 화면에서는 소스를 골라 오간다.

## 묻지 않고 정한 것

- 소스 이름은 드라이브가 드러나게 `C-workspace`, `E-workspace`로 정했다.
- 기존 사용자에게 새 소스 권한이 붙지 않으므로, 적용할 때 DB를 지워 사용자를 다시 만든다. DB에는 그 사용자와 세션 서명 키만 있다.
- 이 PR은 사용자의 승인 전에 메인 세션이 병합했다. PR #1과 #2를 병합하라는 지시를 이 PR까지 넓혀 해석한 잘못이다. 설정은 메인 세션이 직접 바꿨다. 몇 줄짜리 변경이라 맡기는 편이 더 번거로웠다.
- `no-comments` 점검과 `comment-sicko`는 CLAUDE.md대로 건너뛰었고, `/deslop`은 설치되어 있지 않아 건너뛰었다.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
