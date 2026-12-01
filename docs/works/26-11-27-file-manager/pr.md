# feat: FileBrowser Quantum을 시험용 폴더로 설치하고 설정한다

> 작성일: 26-11-28\
> 최종 수정일: 26-12-02

GitHub PR #1(https://github.com/spiaminto/remote-file-manager/pull/1)의 본문과 같다.

## Why

파일매니저를 직접 만들지 않고 FileBrowser Quantum(FBQ)을 설정해 쓰기로 했다. Cloudflare에 연결하기 전에, FBQ가 요구사항대로 동작하는지 시험용 폴더로 먼저 확인한다.

## What changed

- FBQ v2.1.0-stable을 고정한 버전과 해시로 설치하는 스크립트와 설정 원본을 더했다(`deploy/fbq/`).
- 설치와 시험 기록, 이 PC로 들어오는 열린 접속 경로 목록을 더했다.
- 작업 문서를 `docs/works/26-11-27-file-manager/`로 옮기고, CLAUDE.md의 경로와 PR 본문 규칙을 그에 맞췄다.

## Scope

- 루트는 시험용 폴더다. `C:\_workspace`로 바꾸는 것은 사용자가 정한다.
- Cloudflare 연결과 Windows 서비스 등록은 다음 PR에서 한다.

## Tradeoffs

- 직접 구현 대신 FBQ를 쓴다. Filestash는 Docker가 필요하고 OIDC가 유료이며, copyparty는 Windows에서 경고가 있어 뺐다. FBQ에 휴지통이 없어 불편하면 직접 구현을 다시 검토한다.
- FBQ 자체 로그인 대신 Access가 넣는 헤더를 믿는 프록시 인증을 쓴다. 같은 PC의 다른 프로그램이 헤더를 꾸밀 수 있는 위험은 받아들였다.

## Blast Radius

FBQ는 `127.0.0.1:8090`에서만 연결을 받고, 서비스로 등록하지 않았으며, 시험 뒤에 멈췄다. 이 PC 밖에서 FBQ에 닿는 길은 없다.

## Verification

- curl로 헤더를 넣어 확인했다. 헤더가 없으면 401, 삭제는 403이고, 숨김 규칙은 목록과 검색에서 동작한다. 명령은 `docs/operations.md`에 있다.
- 150MB 파일을 10MB 조각으로 올렸고, 올라간 파일의 SHA-256이 원본과 같다.
- LAN 주소, Tailscale 주소, `[::1]`로는 8090에 닿지 않는다.

## 요구사항 해석

요구사항은 `docs/works/26-11-27-file-manager/discussion.md`의 "요구사항" 절이다.

- **루트:** 앱이 보여 주는 최상위 폴더로 해석했다. 요구사항은 `C:\_workspace`이지만, CLAUDE.md "경계"와 Q20 이후의 합의대로 이 PR에서는 시험용 폴더를 루트로 둔다.
- **삭제는 끈다:** 파일과 폴더 삭제를 API에서 거부하는 것으로 해석했다. 이름 바꾸기, 이동, 덮어쓰기, 편집 저장은 삭제가 아니므로 허용한다.
- **숨긴다:** 목록, 검색, 색인에서 빠지는 것으로 해석했다(Q13). 숨긴 파일을 정확한 경로로 받을 수 있고 폴더 zip에도 들어가는 것은 사용자가 받아들였다.
- **앱 로그인 한 번:** Access를 통과한 요청의 `Cf-Access-Authenticated-User-Email` 헤더로 FBQ가 사용자를 정하고, FBQ 자체 로그인은 두지 않는 것으로 해석했다(Q12).

## 묻지 않고 정한 것

- 포트는 8090이다. 8188, 5001, 8095는 이미 쓰고 있다.
- WebDAV와 관리자 계정을 두지 않았다. 설정은 `deploy/fbq/config.yaml`을 수정해 바꾼다.
- `.git` 폴더뿐 아니라 `.git` 파일(워크트리, 서브모듈)도 숨겼다.
- 설치, 설정, 시험은 서브에이전트가 했고, 메인 세션은 결과를 요구사항과 대조했다. 요구사항 문서의 Q13 덧붙임과 캐시 우회 항목은 메인 세션이 직접 작성했다.
- 이 세션에는 pstack 플러그인이 올라오지 않아 CLAUDE.md "pstack 운용"의 원칙만 따랐다. `no-comments` 점검과 `comment-sicko`는 CLAUDE.md대로 건너뛰었고, `/deslop`은 설치되어 있지 않아 건너뛰었다.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
